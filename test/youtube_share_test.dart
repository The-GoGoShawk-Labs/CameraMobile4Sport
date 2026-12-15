import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:volleylive/core/services/broadcast_share_service.dart';
import 'package:volleylive/core/theme/app_theme.dart';
import 'package:volleylive/data/services/youtube_auth_service.dart';
import 'package:volleylive/data/services/youtube_live_api_service.dart';
import 'package:volleylive/domain/models/youtube_broadcast.dart';
import 'package:volleylive/presentation/providers/streamer_provider.dart';
import 'package:volleylive/presentation/providers/youtube_broadcast_provider.dart';
import 'package:volleylive/presentation/widgets/youtube_broadcast_creator_card.dart';
import 'package:volleylive/presentation/widgets/youtube_live_session_banner.dart';
import 'package:volleylive/presentation/widgets/youtube_share_bottom_sheet.dart';

class _FakeShareAdapter implements IBroadcastShareAdapter {
  final List<({String text, String? subject, Rect? origin})> calls = [];
  bool shouldThrow = false;

  @override
  Future<BroadcastShareOutcome> share({
    required String text,
    String? subject,
    Rect? sharePositionOrigin,
  }) async {
    if (shouldThrow) {
      throw Exception('Platform share unavailable');
    }
    calls.add((text: text, subject: subject, origin: sharePositionOrigin));
    return BroadcastShareOutcome.success;
  }
}

class _FakeYouTubeAuthService implements IYouTubeAuthService {
  @override
  bool isConfigured = true;

  @override
  YouTubeSignedInAccount? currentAccount = const YouTubeSignedInAccount(
    email: 'coach@example.com',
    displayName: 'Coach Volley',
    channelId: 'UC_KLUB_1',
    channelTitle: 'KS Volley TV',
  );

  @override
  Future<void> initialize() async {}

  @override
  Future<YouTubeSignedInAccount?> restoreSessionSilently() async =>
      currentAccount;

  @override
  Future<YouTubeSignedInAccount> signInAndAuthorize() async => currentAccount!;

  @override
  Future<String> getValidAccessToken({bool interactiveIfNeeded = false}) async =>
      'ya29.fake_token';

  @override
  Future<void> signOut() async {
    currentAccount = null;
  }

  @override
  Future<void> disconnect() async {
    currentAccount = null;
  }
}

YouTubeBroadcastInfo _sampleBroadcast({
  YouTubePrivacyStatus privacyStatus = YouTubePrivacyStatus.unlisted,
  String title = 'KS Volley vs Orzeł — LIVE',
}) {
  return YouTubeBroadcastInfo(
    broadcastId: 'abc123XYZ',
    streamId: 'stream_1',
    title: title,
    privacyStatus: privacyStatus,
    latencyPreference: YouTubeLatencyPreference.low,
    ingestionAddress: 'rtmps://a.rtmps.youtube.com/live2',
    usesEncryptedRtmps: true,
    createdAtUtc: DateTime.utc(2026, 12, 15, 16, 0),
  );
}

MockClient _buildCreateBroadcastMockClient() {
  const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
  return MockClient((request) async {
    if (request.method == 'GET' && request.url.path == '/youtube/v3/channels') {
      return http.Response(
        jsonEncode({
          'items': [
            {
              'id': 'UC_KLUB_1',
              'snippet': {'title': 'KS Volley TV'},
            },
          ],
        }),
        200,
        headers: jsonHeaders,
      );
    }
    if (request.method == 'POST' &&
        request.url.path == '/youtube/v3/liveBroadcasts') {
      return http.Response(
        jsonEncode({
          'id': 'bc_share_99',
          'snippet': {'title': 'KS Volley vs Orzeł'},
          'status': {'privacyStatus': 'unlisted'},
          'contentDetails': {'latencyPreference': 'low'},
        }),
        200,
        headers: jsonHeaders,
      );
    }
    if (request.method == 'POST' &&
        request.url.path == '/youtube/v3/liveStreams') {
      return http.Response(
        jsonEncode({
          'id': 'st_share_99',
          'cdn': {
            'ingestionInfo': {
              'rtmpsIngestionAddress': 'rtmps://a.rtmps.youtube.com/live2',
              'streamName': 'secret-stream-key',
            },
          },
        }),
        200,
        headers: jsonHeaders,
      );
    }
    if (request.method == 'POST' &&
        request.url.path == '/youtube/v3/liveBroadcasts/bind') {
      return http.Response(
        jsonEncode({'id': 'bc_share_99'}),
        200,
        headers: jsonHeaders,
      );
    }
    if (request.method == 'POST' &&
        request.url.path == '/youtube/v3/liveBroadcasts/transition') {
      return http.Response(
        jsonEncode({'id': 'bc_share_99'}),
        200,
        headers: jsonHeaders,
      );
    }
    return http.Response('{}', 200, headers: jsonHeaders);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BroadcastShareService', () {
    test('builds invitation payload for live/ready/paused stages', () {
      final info = _sampleBroadcast();

      for (final stage in [
        YouTubeBroadcastStage.ready,
        YouTubeBroadcastStage.streaming,
        YouTubeBroadcastStage.paused,
      ]) {
        final payload = BroadcastShareService.buildPayload(
          broadcast: info,
          stage: stage,
          includeInvitation: true,
        );
        expect(
          payload.text,
          '🔴 Oglądaj mecz na żywo: KS Volley vs Orzeł — LIVE\nhttps://youtu.be/abc123XYZ',
        );
        expect(payload.subject, 'Transmisja na żywo: KS Volley vs Orzeł — LIVE');
        expect(payload.url, 'https://youtu.be/abc123XYZ');
      }
    });

    test('builds VOD payload for completed stage', () {
      final info = _sampleBroadcast();
      final payload = BroadcastShareService.buildPayload(
        broadcast: info,
        stage: YouTubeBroadcastStage.completed,
        includeInvitation: true,
      );

      expect(
        payload.text,
        '🎬 Zobacz nagranie meczu: KS Volley vs Orzeł — LIVE\nhttps://youtu.be/abc123XYZ',
      );
      expect(payload.subject, 'Nagranie meczu: KS Volley vs Orzeł — LIVE');
    });

    test('builds link-only payload when includeInvitation is false', () {
      final info = _sampleBroadcast();
      final payload = BroadcastShareService.buildPayload(
        broadcast: info,
        stage: YouTubeBroadcastStage.streaming,
        includeInvitation: false,
      );

      expect(payload.text, 'https://youtu.be/abc123XYZ');
      expect(payload.url, 'https://youtu.be/abc123XYZ');
    });

    test('delegates share call to injected IBroadcastShareAdapter', () async {
      final adapter = _FakeShareAdapter();
      final info = _sampleBroadcast();

      final outcome = await BroadcastShareService.shareBroadcast(
        broadcast: info,
        stage: YouTubeBroadcastStage.streaming,
        sharePositionOrigin: const Rect.fromLTWH(10, 20, 100, 40),
        adapter: adapter,
      );

      expect(outcome, BroadcastShareOutcome.success);
      expect(adapter.calls, hasLength(1));
      expect(adapter.calls.first.text, contains('https://youtu.be/abc123XYZ'));
      expect(
        adapter.calls.first.origin,
        const Rect.fromLTWH(10, 20, 100, 40),
      );
    });

    test('uses dedicated Android MethodChannel to avoid task hijacking', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      const channel = MethodChannel('com.goshawk.volleylive/share');
      MethodCall? recordedCall;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            recordedCall = call;
            return true;
          });

      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final outcome = await BroadcastShareService.shareBroadcast(
        broadcast: _sampleBroadcast(),
        stage: YouTubeBroadcastStage.ready,
      );

      expect(outcome, BroadcastShareOutcome.success);
      expect(recordedCall, isNotNull);
      expect(recordedCall!.method, 'shareText');
      final args = recordedCall!.arguments as Map<dynamic, dynamic>;
      expect(args['text'], contains('https://youtu.be/abc123XYZ'));
      expect(args['subject'], 'Transmisja na żywo: KS Volley vs Orzeł — LIVE');
    });
  });

  group('YouTubeShareBottomSheet widget', () {
    String? copiedClipboardText;

    setUp(() {
      copiedClipboardText = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              copiedClipboardText = args['text'] as String?;
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    testWidgets('shows warning banner only for private broadcasts', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: YouTubeShareBottomSheet(
              broadcast: _sampleBroadcast(
                privacyStatus: YouTubePrivacyStatus.private,
              ),
              stage: YouTubeBroadcastStage.ready,
            ),
          ),
        ),
      );

      expect(
        find.byKey(const Key('youtube_share_private_warning')),
        findsOneWidget,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: YouTubeShareBottomSheet(
              broadcast: _sampleBroadcast(
                privacyStatus: YouTubePrivacyStatus.unlisted,
              ),
              stage: YouTubeBroadcastStage.ready,
            ),
          ),
        ),
      );

      expect(
        find.byKey(const Key('youtube_share_private_warning')),
        findsNothing,
      );
    });

    testWidgets('toggles invitation vs link-only and invokes native share', (
      tester,
    ) async {
      final adapter = _FakeShareAdapter();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: YouTubeShareBottomSheet(
              broadcast: _sampleBroadcast(),
              stage: YouTubeBroadcastStage.streaming,
              channelTitle: 'KS Volley TV',
              shareAdapter: adapter,
            ),
          ),
        ),
      );

      // Default mode: invitation + link
      expect(find.textContaining('Oglądaj mecz na żywo'), findsOneWidget);

      await tester.tap(find.byKey(const Key('youtube_share_native_button')));
      await tester.pump();
      expect(adapter.calls, hasLength(1));
      expect(adapter.calls.first.text, contains('Oglądaj mecz na żywo'));

      // Switch to link-only
      await tester.tap(find.byKey(const Key('youtube_share_mode_link_only')));
      await tester.pump();

      await tester.tap(find.byKey(const Key('youtube_share_native_button')));
      await tester.pump();
      expect(adapter.calls, hasLength(2));
      expect(adapter.calls.last.text, 'https://youtu.be/abc123XYZ');
    });

    testWidgets('copies link to clipboard and toggles QR code cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: YouTubeShareBottomSheet(
              broadcast: _sampleBroadcast(),
              stage: YouTubeBroadcastStage.ready,
            ),
          ),
        ),
      );

      // Copy link
      await tester.tap(find.byKey(const Key('youtube_share_copy_link_button')));
      await tester.pump();
      expect(copiedClipboardText, 'https://youtu.be/abc123XYZ');
      expect(find.text('Skopiowano'), findsOneWidget);

      // Show QR
      expect(find.byType(QrImageView), findsNothing);
      await tester.tap(find.byKey(const Key('youtube_share_qr_toggle_button')));
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('Ukryj QR'), findsOneWidget);

      // Let copy timer complete before test ends
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('renders without overflow in compact landscape viewport', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: YouTubeShareBottomSheet(
              broadcast: _sampleBroadcast(
                privacyStatus: YouTubePrivacyStatus.private,
              ),
              stage: YouTubeBroadcastStage.streaming,
              initialShowQr: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('YouTube UI integration (Banner & CreatorCard)', () {
    late StreamerProvider streamer;
    late YouTubeBroadcastProvider yt;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      streamer = StreamerProvider();
      yt = YouTubeBroadcastProvider(
        authService: _FakeYouTubeAuthService(),
        apiService: YouTubeLiveApiService(
          httpClient: _buildCreateBroadcastMockClient(),
        ),
      );
      await yt.initialize();
      await yt.createBroadcast(
        request: YouTubeBroadcastCreateRequest(title: 'KS Volley vs Orzeł'),
        streamerProvider: streamer,
      );
    });

    tearDown(() {
      yt.dispose();
      streamer.dispose();
    });

    testWidgets('YouTubeLiveSessionBanner opens share sheet on tap', (
      tester,
    ) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<StreamerProvider>.value(value: streamer),
            ChangeNotifierProvider<YouTubeBroadcastProvider>.value(value: yt),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: YouTubeLiveSessionBanner(
                isStreamLive: false,
                onStartOrResumeStream: () async {},
                onStopStreamOnly: () async {},
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('youtube_banner_share_button')));
      await tester.pumpAndSettle();

      expect(find.byType(YouTubeShareBottomSheet), findsOneWidget);
      expect(find.text('Udostępnij transmisję YouTube'), findsOneWidget);
    });

    testWidgets('YouTubeBroadcastCreatorCard opens share sheet and QR view', (
      tester,
    ) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<StreamerProvider>.value(value: streamer),
            ChangeNotifierProvider<YouTubeBroadcastProvider>.value(value: yt),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              body: SingleChildScrollView(
                child: YouTubeBroadcastCreatorCard(),
              ),
            ),
          ),
        ),
      );

      // Open directly in QR mode via QR button
      await tester.tap(find.byKey(const Key('youtube_card_qr_button')));
      await tester.pumpAndSettle();

      expect(find.byType(YouTubeShareBottomSheet), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
    });
  });
}
