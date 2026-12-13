import 'dart:async';
import 'dart:io';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:volleylive/core/services/power_guard_service.dart';
import 'package:volleylive/core/services/temp_file_cleanup_service.dart';
import 'package:volleylive/core/services/wakelock_service.dart';
import 'package:volleylive/domain/models/connection_state.dart';
import 'package:volleylive/presentation/providers/camera_provider.dart';
import 'package:volleylive/presentation/providers/match_provider.dart';
import 'package:volleylive/presentation/providers/p2p_connection_provider.dart';
import 'package:volleylive/presentation/providers/streamer_provider.dart';
import 'package:volleylive/presentation/providers/youtube_broadcast_provider.dart';

/// Etapy bezpiecznego wyłączania aplikacji.
enum ShutdownStep {
  stoppingStreams,
  finalizingRecordings,
  releasingHardwareAndNetwork,
  releasingSystemGuards,
  cleaningTemporaryFiles,
  closingApplication,
  completed,
}

/// Migawka wszystkich aktywnych procesów w aplikacji w momencie żądania wyjścia.
class ActiveSessionSnapshot {
  final bool isMasterRecording;
  final Duration masterRecDuration;
  final bool isProgramRecording;
  final bool isLiveStreaming;
  final bool isCameraLiveTransmitting;
  final bool hasOpenYouTubeBroadcast;
  final bool isDualP2PConnected;
  final String remoteDeviceName;
  final bool hasActiveMatchInProgress;
  final String matchScoreSummary;

  const ActiveSessionSnapshot({
    this.isMasterRecording = false,
    this.masterRecDuration = Duration.zero,
    this.isProgramRecording = false,
    this.isLiveStreaming = false,
    this.isCameraLiveTransmitting = false,
    this.hasOpenYouTubeBroadcast = false,
    this.isDualP2PConnected = false,
    this.remoteDeviceName = '',
    this.hasActiveMatchInProgress = false,
    this.matchScoreSummary = '',
  });

  /// Prawda, jeśli trwa nagrywanie lub transmisja LIVE — wymaga podwyższonego zabezpieczenia (Hold-to-Confirm).
  bool get hasCriticalActivity =>
      isMasterRecording ||
      isProgramRecording ||
      isLiveStreaming ||
      isCameraLiveTransmitting ||
      hasOpenYouTubeBroadcast;

  /// Prawda, jeśli istnieje jakakolwiek aktywna sesja wymagająca świadomego potwierdzenia przed wyjściem.
  bool get hasAnyActiveSession =>
      hasCriticalActivity || isDualP2PConnected || hasActiveMatchInProgress;
}

/// Wynik operacji zamykania aplikacji.
class ShutdownResult {
  final TempCleanupReport cleanupReport;
  final bool closedNatively;
  final bool requiresManualCloseOnIos;
  final List<String> warnings;

  const ShutdownResult({
    this.cleanupReport = const TempCleanupReport(),
    this.closedNatively = false,
    this.requiresManualCloseOnIos = false,
    this.warnings = const [],
  });
}

/// Centralny koordynator bezpiecznego wyłączania aplikacji CameraMobile4Sport.
///
/// Przeprowadza uporządkowane zamykanie transmisji, finalizację nagrań MP4,
/// rozłączenie P2P, zwolnienie kamery, latarki, blokad systemowych (Wakelock,
/// ForegroundService, przyciemnienie ekranu) oraz posprzątanie plików tymczasowych.
class AppShutdownService {
  static bool _isShuttingDown = false;

  static bool get isShuttingDown => _isShuttingDown;

  /// Tworzy aktualną migawkę aktywnych procesów na podstawie providerów aplikacji.
  static ActiveSessionSnapshot inspectActiveSessions({
    required CameraProvider camera,
    required StreamerProvider streamer,
    required P2PConnectionProvider p2p,
    required MatchProvider match,
    required YouTubeBroadcastProvider youtube,
  }) {
    final session = match.session;
    final hasMatchProgress =
        session.currentSetPointsA > 0 ||
        session.currentSetPointsB > 0 ||
        session.setsA > 0 ||
        session.setsB > 0 ||
        match.isMatchTimerRunning;

    final isLive =
        streamer.streamingState == StreamingState.live ||
        streamer.streamingState == StreamingState.connecting ||
        streamer.streamingState == StreamingState.reconnecting;

    final isDualConnected =
        !p2p.isSinglePhoneMode &&
        p2p.connectionState == CameraConnectionState.connected;

    return ActiveSessionSnapshot(
      isMasterRecording: camera.isRecording,
      masterRecDuration: camera.masterRecDuration,
      isProgramRecording: streamer.programRecState == RecordingState.recording,
      isLiveStreaming: isLive,
      isCameraLiveTransmitting: camera.isLiveTransmitting,
      hasOpenYouTubeBroadcast: youtube.hasOpenBroadcast,
      isDualP2PConnected: isDualConnected,
      remoteDeviceName: p2p.remoteDeviceName,
      hasActiveMatchInProgress: hasMatchProgress,
      matchScoreSummary:
          '${session.teamA} vs ${session.teamB} • Set ${session.currentSetNumber} (${session.currentSetPointsA}:${session.currentSetPointsB})',
    );
  }

  /// Wykonuje pełny, odporny na błędy i timeouty proces bezpiecznego zamykania aplikacji.
  static Future<ShutdownResult> performGracefulShutdown({
    required CameraProvider camera,
    required StreamerProvider streamer,
    required P2PConnectionProvider p2p,
    required MatchProvider match,
    required YouTubeBroadcastProvider youtube,
    void Function(ShutdownStep step, String statusMessage)? onProgress,
    bool closePlatformApp = true,
    bool? isIosOverride,
    List<Directory>? overrideTempDirs,
    List<Directory>? overrideRecordingDirs,
  }) async {
    if (_isShuttingDown) {
      return const ShutdownResult();
    }
    _isShuttingDown = true;
    final warnings = <String>[];
    var cleanupReport = const TempCleanupReport();

    try {
      // 1. Zatrzymanie transmisji LIVE RTMP / FFmpeg
      onProgress?.call(
        ShutdownStep.stoppingStreams,
        'Zatrzymywanie transmisji na żywo...',
      );
      await _runGuarded(
        'stopLiveStream',
        () async {
          if (streamer.streamingState == StreamingState.live ||
              streamer.streamingState == StreamingState.connecting ||
              streamer.streamingState == StreamingState.reconnecting) {
            await streamer.toggleLiveStream();
          }
        },
        timeout: const Duration(seconds: 5),
        warnings: warnings,
      );
      await _runGuarded(
        'stopCameraLiveTransmission',
        () async {
          if (camera.isLiveTransmitting) {
            await camera.stopLiveTransmission(p2pProvider: p2p);
          }
        },
        timeout: const Duration(seconds: 4),
        warnings: warnings,
      );
      if (!kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST')) {
        await _runGuarded(
          'cancelFfmpeg',
          () => FFmpegKit.cancel(),
          timeout: const Duration(seconds: 2),
          warnings: warnings,
        );
      }

      // 2. Bezpieczna finalizacja nagrań lokalnych (Master REC / Program REC)
      onProgress?.call(
        ShutdownStep.finalizingRecordings,
        'Bezpieczne zapisywanie nagrań wideo...',
      );
      await _runGuarded(
        'stopMasterRecording',
        () async {
          if (camera.isRecording) {
            await camera.toggleMasterRecording();
          }
        },
        timeout: const Duration(seconds: 8),
        warnings: warnings,
      );
      await _runGuarded(
        'stopProgramRecording',
        () async {
          if (streamer.programRecState == RecordingState.recording) {
            await streamer.toggleProgramRecording(matchSession: match.session);
          }
        },
        timeout: const Duration(seconds: 8),
        warnings: warnings,
      );

      // 3. Zwolnienie kamery, latarki, serwera P2P oraz zegarów meczu
      onProgress?.call(
        ShutdownStep.releasingHardwareAndNetwork,
        'Zwalnianie kamery, latarki i połączeń P2P...',
      );
      await _runGuarded(
        'disableTorch',
        () async {
          if (camera.isTorchOn) {
            await camera.toggleTorch();
          }
        },
        timeout: const Duration(seconds: 2),
        warnings: warnings,
      );
      await _runGuarded(
        'releaseCamera',
        () async {
          await camera.stopProgramPreviewFrameCapture();
          await camera.releaseCameraForExternalStreamer();
        },
        timeout: const Duration(seconds: 3),
        warnings: warnings,
      );
      await _runGuarded(
        'disconnectP2P',
        () => p2p.disconnect(),
        timeout: const Duration(seconds: 3),
        warnings: warnings,
      );

      // 4. Wyłączenie blokad systemowych (Wakelock, ForegroundService, przyciemnienie)
      onProgress?.call(
        ShutdownStep.releasingSystemGuards,
        'Wyłączanie blokad ekranu i usług w tle...',
      );
      await _runGuarded(
        'disableWakelock',
        () => WakelockService.disable(),
        timeout: const Duration(seconds: 2),
        warnings: warnings,
      );
      await _runGuarded(
        'restoreScreenBrightness',
        () => PowerGuardService.setScreenDimmed(false),
        timeout: const Duration(seconds: 2),
        warnings: warnings,
      );
      await _runGuarded(
        'forceStopNativeGuards',
        () => PowerGuardService.forceStopAllGuards(),
        timeout: const Duration(seconds: 3),
        warnings: warnings,
      );

      // 5. Sprzątanie plików tymczasowych na smartfonie
      onProgress?.call(
        ShutdownStep.cleaningTemporaryFiles,
        'Sprzątanie plików tymczasowych...',
      );
      await _runGuarded(
        'cleanupTemporaryFiles',
        () async {
          cleanupReport = await TempFileCleanupService.cleanupAllTemporaryFiles(
            clearInMemoryOverlayCache: true,
            overrideTempDirs: overrideTempDirs,
            overrideRecordingDirs: overrideRecordingDirs,
          );
        },
        timeout: const Duration(seconds: 5),
        warnings: warnings,
      );

      // 6. Zamknięcie aplikacji zgodnie z wytycznymi platformy
      final isIos = isIosOverride ?? (!kIsWeb && Platform.isIOS);
      if (isIos) {
        onProgress?.call(
          ShutdownStep.completed,
          'Zasoby zwolnione. Możesz bezpiecznie zamknąć aplikację.',
        );
        return ShutdownResult(
          cleanupReport: cleanupReport,
          closedNatively: false,
          requiresManualCloseOnIos: true,
          warnings: warnings,
        );
      }

      bool closedNatively = false;
      if (closePlatformApp) {
        onProgress?.call(
          ShutdownStep.closingApplication,
          'Zamykanie aplikacji...',
        );
        closedNatively = await PowerGuardService.closeApplication();
      }

      onProgress?.call(ShutdownStep.completed, 'Aplikacja zamknięta.');
      return ShutdownResult(
        cleanupReport: cleanupReport,
        closedNatively: closedNatively,
        requiresManualCloseOnIos: false,
        warnings: warnings,
      );
    } finally {
      _isShuttingDown = false;
    }
  }

  static Future<void> _runGuarded(
    String stepName,
    Future<void> Function() action, {
    required Duration timeout,
    required List<String> warnings,
  }) async {
    try {
      await action().timeout(timeout);
    } catch (e) {
      final msg = '$stepName: $e';
      warnings.add(msg);
      debugPrint('[AppShutdownService] $msg');
    }
  }
}
