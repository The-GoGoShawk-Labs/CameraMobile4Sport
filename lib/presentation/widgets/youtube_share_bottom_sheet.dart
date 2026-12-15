import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:volleylive/core/services/broadcast_share_service.dart';
import 'package:volleylive/core/theme/app_theme.dart';
import 'package:volleylive/domain/models/youtube_broadcast.dart';

/// Otwiera dedykowany arkusz dolny (Bottom Sheet) do udostępniania transmisji YouTube Live.
Future<void> showYouTubeShareSheet(
  BuildContext context, {
  required YouTubeBroadcastInfo broadcast,
  required YouTubeBroadcastStage stage,
  String? channelTitle,
  bool initialShowQr = false,
  IBroadcastShareAdapter? shareAdapter,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => YouTubeShareBottomSheet(
      broadcast: broadcast,
      stage: stage,
      channelTitle: channelTitle,
      initialShowQr: initialShowQr,
      shareAdapter: shareAdapter,
    ),
  );
}

/// Dedykowany arkusz udostępniania transmisji YouTube Live zaprojektowany pod kątem
/// ergonomii jednoręcznej (strefa kciuka), czytelności w trybie poziomym i pionowym
/// oraz udostępniania na hali (natywny arkusz OS + kopiowanie + kod QR).
class YouTubeShareBottomSheet extends StatefulWidget {
  final YouTubeBroadcastInfo broadcast;
  final YouTubeBroadcastStage stage;
  final String? channelTitle;
  final bool initialShowQr;
  final IBroadcastShareAdapter? shareAdapter;

  const YouTubeShareBottomSheet({
    super.key,
    required this.broadcast,
    required this.stage,
    this.channelTitle,
    this.initialShowQr = false,
    this.shareAdapter,
  });

  @override
  State<YouTubeShareBottomSheet> createState() =>
      _YouTubeShareBottomSheetState();
}

class _YouTubeShareBottomSheetState extends State<YouTubeShareBottomSheet> {
  bool _includeInvitation = true;
  late bool _showQr;
  bool _isSharing = false;
  bool _linkCopied = false;
  bool _previewCopied = false;
  String? _shareError;

  Timer? _linkCopiedTimer;
  Timer? _previewCopiedTimer;

  @override
  void initState() {
    super.initState();
    _showQr = widget.initialShowQr;
  }

  @override
  void dispose() {
    _linkCopiedTimer?.cancel();
    _previewCopiedTimer?.cancel();
    super.dispose();
  }

  BroadcastSharePayload get _currentPayload =>
      BroadcastShareService.buildPayload(
        broadcast: widget.broadcast,
        stage: widget.stage,
        includeInvitation: _includeInvitation,
      );

  Future<void> _handleNativeShare(BuildContext buttonContext) async {
    if (_isSharing) return;
    HapticFeedback.lightImpact();
    setState(() {
      _isSharing = true;
      _shareError = null;
    });

    try {
      await BroadcastShareService.shareBroadcast(
        broadcast: widget.broadcast,
        stage: widget.stage,
        includeInvitation: _includeInvitation,
        originContext: buttonContext,
        adapter: widget.shareAdapter,
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _shareError =
              'Nie udało się otworzyć systemowego udostępniania. Możesz skopiować link poniżej.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  Future<void> _handleCopyLink() async {
    HapticFeedback.lightImpact();
    await Clipboard.setData(ClipboardData(text: widget.broadcast.watchUrl));
    if (!mounted) return;
    _linkCopiedTimer?.cancel();
    setState(() => _linkCopied = true);
    _linkCopiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _linkCopied = false);
      }
    });
  }

  Future<void> _handleCopyPreview() async {
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: _currentPayload.text));
    if (!mounted) return;
    _previewCopiedTimer?.cancel();
    setState(() => _previewCopied = true);
    _previewCopiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _previewCopied = false);
      }
    });
  }

  void _toggleQr() {
    HapticFeedback.selectionClick();
    setState(() => _showQr = !_showQr);
  }

  @override
  Widget build(BuildContext context) {
    final isCompleted = widget.stage == YouTubeBroadcastStage.completed;
    final isPrivate =
        widget.broadcast.privacyStatus == YouTubePrivacyStatus.private;
    final payload = _currentPayload;
    final mediaQuery = MediaQuery.of(context);
    final maxSheetHeight = mediaQuery.size.height * 0.9;

    final (statusLabel, statusColor) = switch (widget.stage) {
      YouTubeBroadcastStage.streaming => ('● NA ŻYWO', AppTheme.redLive),
      YouTubeBroadcastStage.paused => ('WSTRZYMANA', AppTheme.amberAccent),
      YouTubeBroadcastStage.completed => ('NAGRANIE VOD', AppTheme.greenLive),
      _ => ('GOTOWA DO STARTU', AppTheme.greenLive),
    };

    final (privacyIcon, privacyColor) = switch (widget.broadcast.privacyStatus) {
      YouTubePrivacyStatus.public => (Icons.public, AppTheme.greenLive),
      YouTubePrivacyStatus.unlisted => (Icons.link, AppTheme.cyanAccent),
      YouTubePrivacyStatus.private => (
        Icons.lock_outline,
        AppTheme.amberAccent,
      ),
    };

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: maxSheetHeight,
        ),
        child: Container(
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            border: Border(
              top: BorderSide(color: Color(0xFF26334A), width: 1.2),
              left: BorderSide(color: Color(0xFF26334A), width: 1.0),
              right: BorderSide(color: Color(0xFF26334A), width: 1.0),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Drag handle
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
                  const SizedBox(height: 10),

                  // Header
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppTheme.redLive.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppTheme.redLive.withValues(alpha: 0.45),
                          ),
                        ),
                        child: const Icon(
                          Icons.share_rounded,
                          color: AppTheme.redLive,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isCompleted
                                  ? 'Udostępnij nagranie YouTube'
                                  : 'Udostępnij transmisję YouTube',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (widget.channelTitle != null &&
                                widget.channelTitle!.trim().isNotEmpty)
                              Text(
                                'Kanał: ${widget.channelTitle!.trim()}',
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 11,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Zamknij',
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white60,
                          size: 20,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Broadcast context card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceCard,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF253249)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _StatusChip(
                              label: statusLabel,
                              color: statusColor,
                            ),
                            _StatusChip(
                              label: widget.broadcast.privacyStatus.shortLabel,
                              color: privacyColor,
                              icon: privacyIcon,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.broadcast.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.broadcast.watchUrl,
                          style: const TextStyle(
                            color: AppTheme.cyanAccent,
                            fontSize: 11.5,
                            fontFamily: 'monospace',
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),

                  // Proactive warning for private broadcasts
                  if (isPrivate) ...[
                    const SizedBox(height: 10),
                    Container(
                      key: const Key('youtube_share_private_warning'),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.amberAccent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.amberAccent.withValues(alpha: 0.55),
                        ),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: AppTheme.amberAccent,
                            size: 18,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Transmisja jest prywatna — link zadziała wyłącznie dla Twojego konta Google. Aby kibice mogli oglądać, zmień widoczność na Niepubliczną lub Publiczną w YouTube Studio.',
                              style: TextStyle(
                                color: Color(0xFFFFE082),
                                fontSize: 11.5,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  // Share mode segmented switch
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceCard,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _ModeTab(
                            key: const Key('youtube_share_mode_invitation'),
                            label: 'Zaproszenie + link',
                            icon: Icons.chat_bubble_outline_rounded,
                            selected: _includeInvitation,
                            onTap: () {
                              if (!_includeInvitation) {
                                HapticFeedback.selectionClick();
                                setState(() => _includeInvitation = true);
                              }
                            },
                          ),
                        ),
                        Expanded(
                          child: _ModeTab(
                            key: const Key('youtube_share_mode_link_only'),
                            label: 'Sam link',
                            icon: Icons.link_rounded,
                            selected: !_includeInvitation,
                            onTap: () {
                              if (_includeInvitation) {
                                HapticFeedback.selectionClick();
                                setState(() => _includeInvitation = false);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Live message preview box (tap to copy exact preview)
                  InkWell(
                    onTap: _handleCopyPreview,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0C111B),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _previewCopied
                              ? AppTheme.greenLive.withValues(alpha: 0.7)
                              : Colors.white12,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'PODGLĄD WIADOMOŚCI',
                                  style: TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                              Text(
                                _previewCopied
                                    ? 'Skopiowano ✓'
                                    : 'Dotknij, aby skopiować',
                                style: TextStyle(
                                  color: _previewCopied
                                      ? AppTheme.greenLive
                                      : AppTheme.textSecondary,
                                  fontSize: 10,
                                  fontWeight: _previewCopied
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            payload.text,
                            key: const Key('youtube_share_preview_text'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Expandable high-contrast QR code card for courtside sharing
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: _showQr
                        ? Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Container(
                              key: const Key('youtube_share_qr_container'),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                children: [
                                  QrImageView(
                                    data: widget.broadcast.watchUrl,
                                    version: QrVersions.auto,
                                    size: 172,
                                    backgroundColor: Colors.white,
                                    eyeStyle: const QrEyeStyle(
                                      eyeShape: QrEyeShape.square,
                                      color: Color(0xFF080B11),
                                    ),
                                    dataModuleStyle: const QrDataModuleStyle(
                                      dataModuleShape: QrDataModuleShape.square,
                                      color: Color(0xFF080B11),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Zeskanuj aparatem, aby obejrzeć na YouTube',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Color(0xFF161E2E),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.broadcast.watchUrl,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xFF455A64),
                                      fontSize: 10.5,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),

                  if (_shareError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _shareError!,
                      style: const TextStyle(
                        color: Color(0xFFFF8A80),
                        fontSize: 11.5,
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),

                  // Primary CTA: Native OS Share Sheet
                  Builder(
                    builder: (buttonCtx) => SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        key: const Key('youtube_share_native_button'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.cyanAccent,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        onPressed: _isSharing
                            ? null
                            : () => _handleNativeShare(buttonCtx),
                        icon: _isSharing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.black,
                                ),
                              )
                            : const Icon(Icons.share_rounded, size: 20),
                        label: Text(
                          _isSharing
                              ? 'OTWIERANIE UDOSTĘPNIANIA...'
                              : 'UDOSTĘPNIJ...',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Secondary actions: Copy link & QR code
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton.icon(
                            key: const Key('youtube_share_copy_link_button'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _linkCopied
                                  ? AppTheme.greenLive
                                  : AppTheme.cyanAccent,
                              side: BorderSide(
                                color: _linkCopied
                                    ? AppTheme.greenLive
                                    : AppTheme.cyanAccent.withValues(
                                        alpha: 0.65,
                                      ),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _handleCopyLink,
                            icon: Icon(
                              _linkCopied
                                  ? Icons.check_rounded
                                  : Icons.copy_rounded,
                              size: 17,
                            ),
                            label: Text(
                              _linkCopied ? 'Skopiowano' : 'Kopiuj link',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: OutlinedButton.icon(
                            key: const Key('youtube_share_qr_toggle_button'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _showQr
                                  ? Colors.white
                                  : Colors.white70,
                              backgroundColor: _showQr
                                  ? AppTheme.surfaceCardLight
                                  : Colors.transparent,
                              side: BorderSide(
                                color: _showQr
                                    ? AppTheme.cyanAccent
                                    : Colors.white24,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _toggleQr,
                            icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                            label: Text(
                              _showQr ? 'Ukryj QR' : 'Kod QR',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const _StatusChip({
    required this.label,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTab({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.cyanAccent.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? AppTheme.cyanAccent.withValues(alpha: 0.6)
                : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? AppTheme.cyanAccent : Colors.white54,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.white70,
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
