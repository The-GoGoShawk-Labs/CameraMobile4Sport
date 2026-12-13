import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volleylive/core/services/app_shutdown_service.dart';
import 'package:volleylive/core/services/power_guard_service.dart';
import 'package:volleylive/core/services/temp_file_cleanup_service.dart';
import 'package:volleylive/core/services/wakelock_service.dart';
import 'package:volleylive/domain/models/connection_state.dart';
import 'package:volleylive/presentation/providers/camera_provider.dart';
import 'package:volleylive/presentation/providers/match_provider.dart';
import 'package:volleylive/presentation/providers/p2p_connection_provider.dart';
import 'package:volleylive/presentation/providers/streamer_provider.dart';
import 'package:volleylive/presentation/providers/youtube_broadcast_provider.dart';
import 'package:volleylive/presentation/screens/mode_select_screen.dart';
import 'package:volleylive/presentation/widgets/app_exit_confirmation_sheet.dart';

Widget _wrapWithProviders({
  required Widget child,
  CameraProvider? camera,
  StreamerProvider? streamer,
  P2PConnectionProvider? p2p,
  MatchProvider? match,
  YouTubeBroadcastProvider? youtube,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<P2PConnectionProvider>.value(
        value: p2p ?? P2PConnectionProvider(),
      ),
      ChangeNotifierProvider<MatchProvider>.value(
        value: match ?? MatchProvider(),
      ),
      ChangeNotifierProvider<CameraProvider>.value(
        value: camera ?? CameraProvider(),
      ),
      ChangeNotifierProvider<StreamerProvider>.value(
        value: streamer ?? StreamerProvider(),
      ),
      ChangeNotifierProvider<YouTubeBroadcastProvider>.value(
        value: youtube ?? YouTubeBroadcastProvider(),
      ),
    ],
    child: MaterialApp(home: child),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PowerGuardService.resetMocksForTesting();
    WakelockService.setMockForTesting(false);
  });

  tearDown(() {
    PowerGuardService.resetMocksForTesting();
    WakelockService.setMockForTesting(null);
  });

  group('AppShutdownService', () {
    test('inspectActiveSessions reports idle when nothing is running', () {
      final camera = CameraProvider();
      final streamer = StreamerProvider();
      final p2p = P2PConnectionProvider();
      final match = MatchProvider();
      final youtube = YouTubeBroadcastProvider();

      final snapshot = AppShutdownService.inspectActiveSessions(
        camera: camera,
        streamer: streamer,
        p2p: p2p,
        match: match,
        youtube: youtube,
      );

      expect(snapshot.hasCriticalActivity, isFalse);
      expect(snapshot.hasAnyActiveSession, isFalse);

      camera.dispose();
      streamer.dispose();
      p2p.dispose();
      match.dispose();
      youtube.dispose();
    });

    test('inspectActiveSessions detects active match and dual P2P connection', () {
      final camera = CameraProvider();
      final streamer = StreamerProvider();
      final p2p = P2PConnectionProvider();
      final match = MatchProvider();
      final youtube = YouTubeBroadcastProvider();

      match.addPointA();
      p2p.selectRole(DeviceRole.scorerPhoneB);
      p2p.setConnectionStateForTesting(CameraConnectionState.connected);

      final snapshot = AppShutdownService.inspectActiveSessions(
        camera: camera,
        streamer: streamer,
        p2p: p2p,
        match: match,
        youtube: youtube,
      );

      expect(snapshot.hasActiveMatchInProgress, isTrue);
      expect(snapshot.isDualP2PConnected, isTrue);
      expect(snapshot.hasAnyActiveSession, isTrue);
      expect(snapshot.hasCriticalActivity, isFalse);

      camera.dispose();
      streamer.dispose();
      p2p.dispose();
      match.dispose();
      youtube.dispose();
    });

    test('performGracefulShutdown disables guards, cleans temp files, and closes app on Android', () async {
      final tempDir = Directory.systemTemp.createTempSync('vl_shutdown_test_');
      final tempPng = File('${tempDir.path}/scoreboard_overlay_shutdown.png')
        ..writeAsBytesSync(List<int>.filled(256, 1));

      final camera = CameraProvider();
      final streamer = StreamerProvider();
      final p2p = P2PConnectionProvider();
      final match = MatchProvider();
      final youtube = YouTubeBroadcastProvider();

      await WakelockService.enable();
      await PowerGuardService.startBroadcastGuard(withCameraMic: true);
      await PowerGuardService.setScreenDimmed(true);

      final steps = <ShutdownStep>[];
      final result = await AppShutdownService.performGracefulShutdown(
        camera: camera,
        streamer: streamer,
        p2p: p2p,
        match: match,
        youtube: youtube,
        isIosOverride: false,
        overrideTempDirs: [tempDir],
        overrideRecordingDirs: const [],
        onProgress: (step, _) => steps.add(step),
      );

      expect(await WakelockService.isEnabled(), isFalse);
      expect(PowerGuardService.mockKeepAliveActive, isFalse);
      expect(PowerGuardService.mockDimmed, isFalse);
      expect(PowerGuardService.mockCloseAppCalled, isTrue);
      expect(tempPng.existsSync(), isFalse);
      expect(result.cleanupReport.deletedFilesCount, 1);
      expect(result.closedNatively, isTrue);
      expect(result.requiresManualCloseOnIos, isFalse);
      expect(steps, contains(ShutdownStep.cleaningTemporaryFiles));
      expect(steps.last, ShutdownStep.completed);

      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
      camera.dispose();
      streamer.dispose();
      p2p.dispose();
      match.dispose();
      youtube.dispose();
    });

    test('performGracefulShutdown respects iOS HIG (does not force-close app)', () async {
      final camera = CameraProvider();
      final streamer = StreamerProvider();
      final p2p = P2PConnectionProvider();
      final match = MatchProvider();
      final youtube = YouTubeBroadcastProvider();

      final result = await AppShutdownService.performGracefulShutdown(
        camera: camera,
        streamer: streamer,
        p2p: p2p,
        match: match,
        youtube: youtube,
        isIosOverride: true,
        overrideTempDirs: const [],
        overrideRecordingDirs: const [],
      );

      expect(PowerGuardService.mockCloseAppCalled, isFalse);
      expect(result.requiresManualCloseOnIos, isTrue);
      expect(result.closedNatively, isFalse);

      camera.dispose();
      streamer.dispose();
      p2p.dispose();
      match.dispose();
      youtube.dispose();
    });
  });

  group('AppExitConfirmationSheet & HoldToConfirmButton', () {
    testWidgets('idle state shows standard confirm button and returns true on tap', (tester) async {
      bool? sheetResult;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  sheetResult = await showModalBottomSheet<bool>(
                    context: context,
                    builder: (_) => AppExitConfirmationSheet(
                      snapshot: const ActiveSessionSnapshot(),
                      tempEstimateFuture: Future.value(
                        const TempStorageEstimate(fileCount: 3, totalBytes: 2048),
                      ),
                    ),
                  );
                },
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('confirm_exit_button')), findsOneWidget);
      expect(find.byKey(const Key('hold_to_exit_button')), findsNothing);
      expect(find.textContaining('2.0 KB'), findsOneWidget);

      await tester.tap(find.byKey(const Key('confirm_exit_button')));
      await tester.pumpAndSettle();

      expect(sheetResult, isTrue);
    });

    testWidgets('critical state requires holding 1.5s; quick tap does not confirm', (tester) async {
      bool? sheetResult;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  sheetResult = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => AppExitConfirmationSheet(
                      snapshot: const ActiveSessionSnapshot(
                        isMasterRecording: true,
                        masterRecDuration: Duration(minutes: 3, seconds: 15),
                        isLiveStreaming: true,
                      ),
                      tempEstimateFuture: Future.value(const TempStorageEstimate()),
                    ),
                  );
                },
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('hold_to_exit_button')), findsOneWidget);
      expect(find.byKey(const Key('confirm_exit_button')), findsNothing);
      expect(find.textContaining('Master REC (03:15)'), findsOneWidget);
      expect(find.textContaining('Transmisja LIVE RTMP aktywna'), findsOneWidget);

      // Krótkie przypadkowe kliknięcie NIE może potwierdzić wyjścia
      await tester.tap(find.byKey(const Key('hold_to_exit_button')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(sheetResult, isNull);
      expect(find.byKey(const Key('hold_to_exit_button')), findsOneWidget);

      // Ciągłe przytrzymanie przez 1.6s potwierdza wyjście
      final center = tester.getCenter(find.byKey(const Key('hold_to_exit_button')));
      final gesture = await tester.startGesture(center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1600));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(sheetResult, isTrue);
    });
  });

  group('ModeSelectScreen exit integration', () {
    testWidgets('tapping power icon opens AppExitConfirmationSheet', (tester) async {
      await tester.pumpWidget(
        _wrapWithProviders(child: const ModeSelectScreen()),
      );
      await tester.pump(const Duration(milliseconds: 300));

      final exitBtn = find.byKey(const Key('mode_select_exit_button'));
      expect(exitBtn, findsOneWidget);

      await tester.tap(exitBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(AppExitConfirmationSheet), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('cancel_exit_button')));
      await tester.tap(find.byKey(const Key('cancel_exit_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(AppExitConfirmationSheet), findsNothing);
    });
  });
}
