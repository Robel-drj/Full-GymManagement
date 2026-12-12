import 'package:flutter/material.dart';

import '../../core/api/gym_api.dart';
import 'inbox_message.dart';

class InboxPage extends StatefulWidget {
  const InboxPage({super.key, required this.api, required this.session});

  final GymApi api;
  final MemberSession session;

  @override
  State<InboxPage> createState() => _InboxPageState();
}

enum _InboxFilter { all, unreadOnly }

class _InboxPageState extends State<InboxPage> {
  late Future<InboxBatch> _request;
  int _page = 1;
  bool _markingRead = false;
  _InboxFilter _filter = _InboxFilter.all;

  // PeakFit Gym Palette
  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _unreadSurfaceTop = Color(0xFF2B340E);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  @override
  void initState() {
    super.initState();
    _request = _fetchPage(1);
  }

  Future<InboxBatch> _fetchPage(int page) async {
    final data = await widget.api.inbox(widget.session.token, page: page);
    return InboxBatch.fromJson(data);
  }

  void _loadPage(int page) {
    setState(() {
      _page = page;
      _request = _fetchPage(page);
    });
  }

  Future<void> _refresh() async {
    _loadPage(_page);
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'PF';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _openMessage(InboxMessage message) async {
    final markRead = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: message.isUnread ? _voltLime : _cardBorder,
            width: 1.3,
          ),
        ),
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: message.isUnread
                    ? _voltLime
                    : _voltLime.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  _initials(message.senderName),
                  style: TextStyle(
                    color: message.isUnread ? _bgDark : _voltLime,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message.senderName,
                    style: const TextStyle(
                      color: _voltLime,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message.subject,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _bgDark,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _cardBorder),
            ),
            child: Text(
              message.body,
              style: const TextStyle(
                color: Color(0xFFE5E9EF),
                fontSize: 14.5,
                height: 1.5,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: TextButton.styleFrom(foregroundColor: _textMuted),
            child: const Text(
              'Close',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (message.isUnread)
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: _voltLime,
                foregroundColor: _bgDark,
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'Mark as read',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );

    if (!mounted || markRead != true || _markingRead) return;

    setState(() => _markingRead = true);

    try {
      await widget.api.markMessageRead(widget.session.token, message.id);
      if (mounted) _loadPage(_page);
    } on Exception catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _cardSurface,
          behavior: SnackBarBehavior.floating,
          content: Text(
            error is GymApiException
                ? error.message
                : 'Could not mark this message as read. Try again.',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _markingRead = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Sleek Top Header Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
              child: Row(
                children: [
                  if (canPop) ...[
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: _cardSurface,
                        shape: BoxShape.circle,
                        border: Border.all(color: _cardBorder),
                      ),
                      child: IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        padding: EdgeInsets.zero,
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                        tooltip: 'Back',
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  const Text(
                    'Inbox',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _cardSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: IconButton(
                      onPressed: _markingRead ? null : () => _loadPage(_page),
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      tooltip: 'Refresh inbox',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _cardSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: Center(
                      child: CustomPaint(
                        size: const Size(26, 14),
                        painter: const _PeakMountainPainter(color: _voltLime),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Container(
              height: 1,
              width: double.infinity,
              color: _cardBorder.withValues(alpha: 0.7),
            ),

            // 2. Inbox Body
            Expanded(
              child: FutureBuilder<InboxBatch>(
                future: _request,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                      child: CircularProgressIndicator(color: _voltLime),
                    );
                  }

                  if (snapshot.hasError) {
                    final error = snapshot.error;

                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 400),
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: _cardSurface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: _cardBorder),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                color: Colors.redAccent,
                                size: 40,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                error is GymApiException
                                    ? error.message
                                    : 'Could not load your inbox. Tap Refresh to try again.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 20),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: FilledButton(
                                  onPressed: () => _loadPage(_page),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _voltLime,
                                    foregroundColor: _bgDark,
                                    shape: const StadiumBorder(),
                                  ),
                                  child: const Text(
                                    'Try again',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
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

                  final inbox = snapshot.data!;
                  final visibleMessages = _filter == _InboxFilter.all
                      ? inbox.messages
                      : inbox.messages.where((m) => m.isUnread).toList();

                  return RefreshIndicator(
                    color: _voltLime,
                    backgroundColor: _cardSurface,
                    onRefresh: _refresh,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                          children: [
                            // Unread Count Summary Pill
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: inbox.unreadCount > 0
                                        ? _voltLime
                                        : _cardSurface,
                                    borderRadius: BorderRadius.circular(999),
                                    border: inbox.unreadCount > 0
                                        ? null
                                        : Border.all(color: _cardBorder),
                                  ),
                                  child: Text(
                                    '${inbox.unreadCount} unread',
                                    style: TextStyle(
                                      color: inbox.unreadCount > 0
                                          ? _bgDark
                                          : _textMuted,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  '${inbox.unreadCount} unread messages',
                                  style: const TextStyle(
                                    color: _textMuted,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const Spacer(),
                                if (_markingRead)
                                  const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: _voltLime,
                                    ),
                                  ),
                              ],
                            ),

                            const SizedBox(height: 16),

                            // Segmented Pill Filter Toggle (All Messages / Unread Only)
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: _cardSurface,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: _cardBorder),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _SegmentedFilterButton(
                                      label: 'All Messages',
                                      selected: _filter == _InboxFilter.all,
                                      onTap: () => setState(
                                        () => _filter = _InboxFilter.all,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: _SegmentedFilterButton(
                                      label: 'Unread Only',
                                      selected:
                                          _filter == _InboxFilter.unreadOnly,
                                      onTap: () => setState(
                                        () => _filter = _InboxFilter.unreadOnly,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 18),

                            // Empty State
                            if (visibleMessages.isEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 44,
                                  horizontal: 24,
                                ),
                                decoration: BoxDecoration(
                                  color: _cardSurface,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: _cardBorder),
                                ),
                                child: Column(
                                  children: [
                                    const Icon(
                                      Icons.mail_outline_rounded,
                                      color: _textMuted,
                                      size: 38,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      _filter == _InboxFilter.unreadOnly
                                          ? 'No unread messages on this page.'
                                          : inbox.page == 1
                                          ? 'No messages yet.'
                                          : 'No messages on this page.',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: _textMuted,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            // Message Cards (Olive-Accent Unread vs Dark Slate Read)
                            for (final message in visibleMessages)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(18),
                                    boxShadow: message.isUnread
                                        ? [
                                            BoxShadow(
                                              color: _voltLime.withValues(
                                                alpha: 0.12,
                                              ),
                                              blurRadius: 16,
                                              spreadRadius: 1,
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: Ink(
                                      decoration: BoxDecoration(
                                        gradient: message.isUnread
                                            ? const LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                colors: [
                                                  _unreadSurfaceTop,
                                                  _cardSurface,
                                                ],
                                              )
                                            : null,
                                        color: message.isUnread
                                            ? null
                                            : _cardSurface,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: message.isUnread
                                              ? _voltLime
                                              : _cardBorder,
                                          width: message.isUnread ? 1.4 : 1.0,
                                        ),
                                      ),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(18),
                                        splashColor: _voltLime.withValues(
                                          alpha: 0.12,
                                        ),
                                        highlightColor: _voltLime.withValues(
                                          alpha: 0.06,
                                        ),
                                        onTap: _markingRead
                                            ? null
                                            : () => _openMessage(message),
                                        child: Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              // Circular Sender Initials Avatar
                                              Container(
                                                width: 44,
                                                height: 44,
                                                decoration: BoxDecoration(
                                                  color: message.isUnread
                                                      ? _bgDark
                                                      : const Color(0xFF2A2E35),
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: message.isUnread
                                                        ? _voltLime
                                                        : _cardBorder,
                                                    width: 1.5,
                                                  ),
                                                ),
                                                child: Center(
                                                  child: Text(
                                                    _initials(
                                                      message.senderName,
                                                    ),
                                                    style: TextStyle(
                                                      color: message.isUnread
                                                          ? _voltLime
                                                          : Colors.white70,
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 14),

                                              // Sender, Unread Pill, Subject & Body Preview
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Flexible(
                                                          child: Text(
                                                            message.senderName,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style:
                                                                const TextStyle(
                                                                  color: Colors
                                                                      .white,
                                                                  fontSize:
                                                                      13.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                ),
                                                          ),
                                                        ),
                                                        if (message
                                                            .isUnread) ...[
                                                          const SizedBox(
                                                            width: 8,
                                                          ),
                                                          Container(
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal: 9,
                                                                  vertical: 2.5,
                                                                ),
                                                            decoration:
                                                                BoxDecoration(
                                                                  color:
                                                                      _voltLime,
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        999,
                                                                      ),
                                                                ),
                                                            child: const Text(
                                                              'Unread',
                                                              style: TextStyle(
                                                                color: _bgDark,
                                                                fontSize: 10.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w900,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      message.subject,
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 16,
                                                        fontWeight:
                                                            message.isUnread
                                                            ? FontWeight.w800
                                                            : FontWeight.w700,
                                                        letterSpacing: -0.2,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 5),
                                                    Text(
                                                      message.body,
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        color: _textMuted,
                                                        fontSize: 13.5,
                                                        height: 1.4,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                            // Pagination Controls
                            if (inbox.page > 1 || inbox.hasMore) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: _cardSurface,
                                  borderRadius: BorderRadius.circular(30),
                                  border: Border.all(color: _cardBorder),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    TextButton.icon(
                                      onPressed: inbox.page > 1 && !_markingRead
                                          ? () => _loadPage(inbox.page - 1)
                                          : null,
                                      style: TextButton.styleFrom(
                                        foregroundColor: _voltLime,
                                        disabledForegroundColor: Colors.white24,
                                      ),
                                      icon: const Icon(
                                        Icons.chevron_left_rounded,
                                      ),
                                      label: const Text(
                                        'Previous',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'Page ${inbox.page}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: inbox.hasMore && !_markingRead
                                          ? () => _loadPage(inbox.page + 1)
                                          : null,
                                      style: TextButton.styleFrom(
                                        foregroundColor: _voltLime,
                                        disabledForegroundColor: Colors.white24,
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Next',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          SizedBox(width: 4),
                                          Icon(Icons.chevron_right_rounded),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentedFilterButton extends StatelessWidget {
  const _SegmentedFilterButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  static const Color _bgDark = Color(0xFF141619);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? _voltLime : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? _bgDark : _textMuted,
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _PeakMountainPainter extends CustomPainter {
  const _PeakMountainPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(size.width * 0.14, size.height * 0.85)
      ..lineTo(size.width * 0.34, size.height * 0.46)
      ..lineTo(size.width * 0.44, size.height * 0.66)
      ..moveTo(size.width * 0.36, size.height * 0.85)
      ..lineTo(size.width * 0.58, size.height * 0.24)
      ..lineTo(size.width * 0.86, size.height * 0.85);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PeakMountainPainter oldDelegate) =>
      oldDelegate.color != color;
}
