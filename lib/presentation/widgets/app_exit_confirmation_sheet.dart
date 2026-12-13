import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:volleylive/core/services/app_shutdown_service.dart';
import 'package:volleylive/core/services/temp_file_cleanup_service.dart';
import 'package:volleylive/core/theme/app_theme.dart';
import 'package:volleylive/presentation/providers/camera_provider.dart';
import 'package:volleylive/presentation/providers/match_provider.dart';
import 'package:volleylive/presentation/providers/p2p_connection_provider.dart';
import 'package:volleylive/presentation/providers/streamer_provider.dart';
import 'package:volleylive/presentation/providers/youtube_broadcast_provider.dart';

/// Fasada przepływu wyłączania aplikacji z poziomu dowolnego ekranu.
class AppExitFlow {
  AppExitFlow._();

  /// Otwiera kontekstowy modal potwierdzenia wyłączenia aplikacji i (po zatwierdzeniu)
  /// uruchamia uporządkowaną procedurę zamknięcia wraz ze sprzątaniem plików tymczasowych.
  static Future<void> requestExit(BuildContext context) async {
    if (AppShutdownService.isShuttingDown) return;

    final snapshot = AppShutdownService.inspectActiveSessions(
      camera: context.read<CameraProvider>(),
      streamer: context.read<StreamerProvider>(),
      p2p: context.read<P2PConnectionProvider>(),
      match: context.read<MatchProvider>(),
      youtube: context.read<YouTubeBroadcastProvider>(),
    );

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => AppExitConfirmationSheet(snapshot: snapshot),
    );

    if (confirmed == true && context.mounted) {
      await executeShutdown(context);
    }
  }

  /// Uruchamia nieprzerywalny modal postępu i wykonuje pełną procedurę wyłączenia aplikacji.
  static Future<ShutdownResult> executeShutdown(BuildContext context) async {
    final camera = context.read<CameraProvider>();
    final streamer = context.read<StreamerProvider>();
    final p2p = context.read<P2PConnectionProvider>();
    final match = context.read<MatchProvider>();
    final youtube = context.read<YouTubeBroadcastProvider>();

    final statusNotifier = ValueNotifier<String>(
      'Przygotowywanie do wyłączenia...',
    );
    final resultNotifier = ValueNotifier<ShutdownResult?>(null);

    final dialogFuture = showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (dialogCtx) => _AppShutdownProgressDialog(
        statusNotifier: statusNotifier,
        resultNotifier: resultNotifier,
        onDismissIos: () => Navigator.of(dialogCtx).pop(),
      ),
    );

    final result = await AppShutdownService.performGracefulShutdown(
      camera: camera,
      streamer: streamer,
      p2p: p2p,
      match: match,
      youtube: youtube,
      onProgress: (_, message) {
        statusNotifier.value = message;
      },
    );

    resultNotifier.value = result;

    if (!result.requiresManualCloseOnIos) {
      if (context.mounted) {
        final nav = Navigator.of(context, rootNavigator: true);
        if (nav.canPop()) {
          nav.pop();
        }
      }
    }

    await dialogFuture;
    statusNotifier.dispose();
    resultNotifier.dispose();
    return result;
  }
}

/// Kontekstowy bottom sheet potwierdzenia wyłączenia aplikacji.
///
/// - W stanie krytycznym (REC / LIVE) wymaga przytrzymania przycisku przez 1,5 s
///   ([HoldToConfirmButton]), aby wyeliminować przypadkowe dotknięcia.
/// - Wyświetla aktywne procesy i szacowany rozmiar plików tymczasowych do usunięcia.
class AppExitConfirmationSheet extends StatefulWidget {
  final ActiveSessionSnapshot snapshot;
  final Future<TempStorageEstimate>? tempEstimateFuture;

  const AppExitConfirmationSheet({
    super.key,
    required this.snapshot,
    this.tempEstimateFuture,
  });

  @override
  State<AppExitConfirmationSheet> createState() =>
      _AppExitConfirmationSheetState();
}

class _AppExitConfirmationSheetState extends State<AppExitConfirmationSheet> {
  late final Future<TempStorageEstimate> _tempEstimateFuture;

  @override
  void initState() {
    super.initState();
    _tempEstimateFuture =
        widget.tempEstimateFuture ??
        TempFileCleanupService.estimateReclaimableBytes();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    final isCritical = snapshot.hasCriticalActivity;
    final accentColor = isCritical
        ? AppTheme.redLive
        : (snapshot.hasAnyActiveSession
              ? AppTheme.amberAccent
              : AppTheme.cyanAccent);

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        decoration: BoxDecoration(
          color: const Color(0xFF101827),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.65),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.55),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Uchwyt bottom sheeta
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Nagłówek
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: accentColor.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Icon(
                      isCritical
                          ? Icons.warning_amber_rounded
                          : Icons.power_settings_new,
                      color: accentColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isCritical
                              ? 'Aktywna transmisja / nagrywanie'
                              : 'Wyłączyć aplikację?',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isCritical
                              ? 'Zamknięcie zatrzyma aktywne procesy i zapisze nagrania.'
                              : 'Wszystkie zasoby i pliki tymczasowe zostaną bezpiecznie zwolnione.',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // Lista aktywnych procesów (jeśli istnieją)
              if (snapshot.hasAnyActiveSession) ...[
                const SizedBox(height: 16),
                ..._buildActiveSessionItems(snapshot),
              ],

              const SizedBox(height: 14),

              // Informacja o sprzątaniu plików tymczasowych
              FutureBuilder<TempStorageEstimate>(
                future: _tempEstimateFuture,
                builder: (context, asyncSnap) {
                  final estimate = asyncSnap.data;
                  final tempText = estimate == null
                      ? 'Sprawdzanie plików tymczasowych...'
                      : (estimate.hasArtifacts
                            ? 'Zostaną usunięte pliki tymczasowe (${estimate.formattedSize}, ${estimate.fileCount} elem.). Zapisane nagrania meczów pozostaną bezpieczne.'
                            : 'Brak zalegających plików tymczasowych. Zapisane nagrania meczów pozostaną bezpieczne.');

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.cleaning_services_outlined,
                          size: 16,
                          color: AppTheme.cyanAccent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tempText,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white70,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 18),

              // Główny przycisk potwierdzenia (Hold-to-Confirm w stanie krytycznym)
              if (isCritical)
                HoldToConfirmButton(
                  key: const Key('hold_to_exit_button'),
                  label: 'PRZYTRZYMAJ (1.5s), ABY ZATRZYMAĆ I WYŁĄCZYĆ',
                  holdingLabel: 'PRZYTRZYMAJ DALEJ...',
                  color: AppTheme.redLive,
                  onConfirmed: () => Navigator.of(context).pop(true),
                )
              else
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    key: const Key('confirm_exit_button'),
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      Navigator.of(context).pop(true);
                    },
                    icon: const Icon(Icons.power_settings_new, size: 18),
                    label: const Text(
                      'WYŁĄCZ APLIKACJĘ I POSPRZĄTAJ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),

              const SizedBox(height: 10),

              // Domyślna bezpieczna akcja — pozostanie w aplikacji
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  key: const Key('cancel_exit_button'),
                  onPressed: () => Navigator.of(context).pop(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white24),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'ZOSTAŃ W APLIKACJI',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildActiveSessionItems(ActiveSessionSnapshot snapshot) {
    final items = <Widget>[];

    if (snapshot.isMasterRecording) {
      items.add(
        _ActiveProcessTile(
          icon: Icons.fiber_manual_record,
          color: AppTheme.redLive,
          title:
              'Nagrywanie Master REC (${_formatDuration(snapshot.masterRecDuration)})',
          subtitle: 'Nagranie zostanie bezpiecznie zatrzymane i zapisane w MP4.',
        ),
      );
    }
    if (snapshot.isProgramRecording) {
      items.add(
        const _ActiveProcessTile(
          icon: Icons.video_file_outlined,
          color: AppTheme.redLive,
          title: 'Nagrywanie Program REC',
          subtitle: 'Plik programu z tablicą zostanie sfinalizowany przed wyjściem.',
        ),
      );
    }
    if (snapshot.isLiveStreaming || snapshot.isCameraLiveTransmitting) {
      items.add(
        const _ActiveProcessTile(
          icon: Icons.sensors,
          color: AppTheme.redLive,
          title: 'Transmisja LIVE RTMP aktywna',
          subtitle: 'Strumień wideo na żywo zostanie natychmiast przerwany.',
        ),
      );
    }
    if (snapshot.hasOpenYouTubeBroadcast) {
      items.add(
        const _ActiveProcessTile(
          icon: Icons.ondemand_video,
          color: AppTheme.amberAccent,
          title: 'Otwarta transmisja YouTube Live',
          subtitle:
              'Zakończ ją ręcznie w ustawieniach YouTube lub w YouTube Studio, jeśli chcesz ją sfinalizować.',
        ),
      );
    }
    if (snapshot.isDualP2PConnected) {
      final peer = snapshot.remoteDeviceName.trim().isNotEmpty
          ? ' (${snapshot.remoteDeviceName})'
          : '';
      items.add(
        _ActiveProcessTile(
          icon: Icons.wifi_tethering,
          color: AppTheme.amberAccent,
          title: 'Połączenie P2P Dual aktywne$peer',
          subtitle: 'Połączenie między smartfonami zostanie rozłączone.',
        ),
      );
    }
    if (snapshot.hasActiveMatchInProgress) {
      items.add(
        _ActiveProcessTile(
          icon: Icons.sports_volleyball,
          color: AppTheme.amberAccent,
          title: 'Mecz w toku',
          subtitle: snapshot.matchScoreSummary,
        ),
      );
    }

    return items;
  }

  String _formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(d.inMinutes.remainder(60));
    final seconds = twoDigits(d.inSeconds.remainder(60));
    return '${d.inHours > 0 ? '${twoDigits(d.inHours)}:' : ''}$minutes:$seconds';
  }
}

class _ActiveProcessTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  const _ActiveProcessTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Colors.white70,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Przycisk wymagający ciągłego przytrzymania przez zadany czas ([holdDuration]),
/// aby potwierdzić krytyczną operację (np. wyłączenie aplikacji podczas nagrywania/transmisji).
class HoldToConfirmButton extends StatefulWidget {
  final String label;
  final String holdingLabel;
  final Color color;
  final Duration holdDuration;
  final VoidCallback onConfirmed;

  const HoldToConfirmButton({
    super.key,
    required this.label,
    required this.holdingLabel,
    required this.color,
    required this.onConfirmed,
    this.holdDuration = const Duration(milliseconds: 1500),
  });

  @override
  State<HoldToConfirmButton> createState() => _HoldToConfirmButtonState();
}

class _HoldToConfirmButtonState extends State<HoldToConfirmButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _confirmed = false;
  bool _isHolding = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.holdDuration,
    )..addStatusListener((status) {
      if (status == AnimationStatus.completed && !_confirmed) {
        _confirmed = true;
        HapticFeedback.heavyImpact();
        widget.onConfirmed();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _startHold() {
    if (_confirmed) return;
    HapticFeedback.mediumImpact();
    setState(() => _isHolding = true);
    _controller.forward(from: 0.0);
  }

  void _cancelHold() {
    if (_confirmed) return;
    setState(() => _isHolding = false);
    _controller.stop();
    _controller.animateBack(
      0.0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: Listener(
        onPointerDown: (_) => _startHold(),
        onPointerUp: (_) => _cancelHold(),
        onPointerCancel: (_) => _cancelHold(),
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: widget.color.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: widget.color,
              width: 1.5,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: _controller.value,
                    child: Container(
                      color: widget.color.withValues(alpha: 0.85),
                    ),
                  );
                },
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.power_settings_new,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _isHolding ? widget.holdingLabel : widget.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppShutdownProgressDialog extends StatelessWidget {
  final ValueNotifier<String> statusNotifier;
  final ValueNotifier<ShutdownResult?> resultNotifier;
  final VoidCallback onDismissIos;

  const _AppShutdownProgressDialog({
    required this.statusNotifier,
    required this.resultNotifier,
    required this.onDismissIos,
  });

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: const Color(0xFF101827),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: AppTheme.cyanAccent.withValues(alpha: 0.5),
          ),
        ),
        content: ValueListenableBuilder<ShutdownResult?>(
          valueListenable: resultNotifier,
          builder: (context, result, _) {
            if (result != null && result.requiresManualCloseOnIos) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    color: AppTheme.greenLive,
                    size: 40,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Zasoby bezpiecznie zwolnione',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Zatrzymano procesy i wyczyszczono pliki tymczasowe (${result.cleanupReport.formattedFreedSize}). Możesz teraz bezpiecznie zamknąć aplikację gestem systemowym.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: onDismissIos,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.cyanAccent,
                        foregroundColor: Colors.black,
                      ),
                      child: const Text(
                        'OK',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              );
            }

            return ValueListenableBuilder<String>(
              valueListenable: statusNotifier,
              builder: (context, statusText, _) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 36,
                      height: 36,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: AppTheme.cyanAccent,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Bezpieczne wyłączanie...',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      statusText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
