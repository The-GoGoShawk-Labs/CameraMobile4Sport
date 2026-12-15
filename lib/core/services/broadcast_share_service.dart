import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';
import 'package:volleylive/domain/models/youtube_broadcast.dart';

/// Wynik wywołania natywnego arkusza udostępniania.
enum BroadcastShareOutcome {
  success,
  dismissed,
  unavailable,
}

/// Gotowy pakiet danych tekstowych do udostępnienia transmisji YouTube Live.
class BroadcastSharePayload {
  final String text;
  final String subject;
  final String url;

  const BroadcastSharePayload({
    required this.text,
    required this.subject,
    required this.url,
  });
}

/// Abstrakcja adaptera udostępniania systemowego — ułatwia testowanie bez kanałów platformowych.
abstract class IBroadcastShareAdapter {
  Future<BroadcastShareOutcome> share({
    required String text,
    String? subject,
    Rect? sharePositionOrigin,
  });
}

/// Domyślna implementacja wykorzystująca:
/// - na Androidzie: dedykowany kanał natywny `com.goshawk.volleylive/share`, który uruchamia
///   `Intent.createChooser` z flagą `FLAG_ACTIVITY_NEW_TASK` (bez `startActivityForResult`),
///   dzięki czemu zewnętrzne aplikacje (np. WhatsApp) otwierają się w osobnym tasku i powrót
///   do VolleyLive nigdy nie restartuje ani nie zawiesza `MainActivity`;
/// - na pozostałych platformach (iOS/macOS/Windows/Web): `share_plus`.
class SharePlusBroadcastShareAdapter implements IBroadcastShareAdapter {
  static const MethodChannel _androidShareChannel = MethodChannel(
    'com.goshawk.volleylive/share',
  );

  const SharePlusBroadcastShareAdapter();

  @override
  Future<BroadcastShareOutcome> share({
    required String text,
    String? subject,
    Rect? sharePositionOrigin,
  }) async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final ok = await _androidShareChannel.invokeMethod<bool>('shareText', {
          'text': text,
          'subject': subject,
          'title': subject ?? 'Udostępnij transmisję',
        });
        return ok == true
            ? BroadcastShareOutcome.success
            : BroadcastShareOutcome.unavailable;
      } on MissingPluginException {
        // Fallback do share_plus w środowiskach bez zarejestrowanego kanału natywnego.
      }
    }

    final result = await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: subject,
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
    switch (result.status) {
      case ShareResultStatus.success:
        return BroadcastShareOutcome.success;
      case ShareResultStatus.dismissed:
        return BroadcastShareOutcome.dismissed;
      case ShareResultStatus.unavailable:
        return BroadcastShareOutcome.unavailable;
    }
  }
}

/// Serwis odpowiedzialny za budowanie przyjaznych wiadomości udostępniania
/// transmisji YouTube Live oraz uruchamianie systemowego arkusza udostępniania.
///
/// Operuje wyłącznie na publicznych metadanych [YouTubeBroadcastInfo] (`watchUrl`,
/// `title`, `privacyStatus`) — nigdy nie ma dostępu do adresu RTMP ani klucza strumienia.
class BroadcastShareService {
  BroadcastShareService._();

  static const IBroadcastShareAdapter _defaultAdapter =
      SharePlusBroadcastShareAdapter();

  /// Buduje gotowy tekst i temat udostępniania dopasowany do etapu transmisji.
  static BroadcastSharePayload buildPayload({
    required YouTubeBroadcastInfo broadcast,
    required YouTubeBroadcastStage stage,
    bool includeInvitation = true,
  }) {
    final cleanTitle = broadcast.title.trim().isNotEmpty
        ? broadcast.title.trim()
        : 'Transmisja na żywo';
    final url = broadcast.watchUrl;
    final isCompleted = stage == YouTubeBroadcastStage.completed;

    final subject = isCompleted
        ? 'Nagranie meczu: $cleanTitle'
        : 'Transmisja na żywo: $cleanTitle';

    if (!includeInvitation) {
      return BroadcastSharePayload(
        text: url,
        subject: subject,
        url: url,
      );
    }

    final headline = isCompleted
        ? '🎬 Zobacz nagranie meczu: $cleanTitle'
        : '🔴 Oglądaj mecz na żywo: $cleanTitle';

    return BroadcastSharePayload(
      text: '$headline\n$url',
      subject: subject,
      url: url,
    );
  }

  /// Oblicza prostokąt zakotwiczenia arkusza udostępniania (wymagane m.in. na iPadach).
  static Rect? resolveShareOrigin(BuildContext? context) {
    if (context == null || !context.mounted) return null;
    final renderObject = context.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      final offset = renderObject.localToGlobal(Offset.zero);
      if (renderObject.size.width > 0 && renderObject.size.height > 0) {
        return offset & renderObject.size;
      }
    }
    return null;
  }

  /// Uruchamia systemowy arkusz udostępniania (WhatsApp, Messenger, SMS, e-mail itd.).
  static Future<BroadcastShareOutcome> shareBroadcast({
    required YouTubeBroadcastInfo broadcast,
    required YouTubeBroadcastStage stage,
    bool includeInvitation = true,
    BuildContext? originContext,
    Rect? sharePositionOrigin,
    IBroadcastShareAdapter? adapter,
  }) async {
    final payload = buildPayload(
      broadcast: broadcast,
      stage: stage,
      includeInvitation: includeInvitation,
    );
    final effectiveOrigin =
        sharePositionOrigin ?? resolveShareOrigin(originContext);
    final targetAdapter = adapter ?? _defaultAdapter;

    return targetAdapter.share(
      text: payload.text,
      subject: payload.subject,
      sharePositionOrigin: effectiveOrigin,
    );
  }
}
