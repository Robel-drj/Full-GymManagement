import 'package:flutter/material.dart';

import '../../core/api/gym_api.dart';
import 'receipt.dart';

class ReceiptsPage extends StatefulWidget {
  const ReceiptsPage({super.key, required this.api, required this.session});

  final GymApi api;
  final MemberSession session;

  @override
  State<ReceiptsPage> createState() => _ReceiptsPageState();
}

class _ReceiptsPageState extends State<ReceiptsPage> {
  late Future<ReceiptBatch> _request;
  int _requestedPage = 1;

  // PeakFit Gym Palette
  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  static const List<String> _months = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  @override
  void initState() {
    super.initState();
    _request = _fetchPage(1);
  }

  Future<ReceiptBatch> _fetchPage(int page) async {
    final data = await widget.api.receipts(widget.session.token, page: page);
    return ReceiptBatch.fromJson(data);
  }

  void _loadPage(int page) {
    setState(() {
      _requestedPage = page;
      _request = _fetchPage(page);
    });
  }

  Future<void> _refresh() async {
    _loadPage(_requestedPage);
  }

  String _calculatePageTotal(List<Receipt> receipts) {
    double total = 0;
    for (final r in receipts) {
      final cleaned = r.amountLabel.replaceAll(RegExp(r'[^0-9.]'), '');
      total += double.tryParse(cleaned) ?? 0;
    }
    return total == total.roundToDouble()
        ? total.toInt().toString()
        : total.toStringAsFixed(2);
  }

  ({String day, String month}) _extractDateBadge(String startsOn) {
    final parsed = DateTime.tryParse(startsOn);
    if (parsed != null) {
      return (
        day: parsed.day.toString().padLeft(2, '0'),
        month: _months[parsed.month - 1],
      );
    }

    // Handle formatted strings like "Dec 12, 2026" or "12 Dec 2026"
    final upper = startsOn.toUpperCase();
    String matchedMonth = 'REC';
    for (final m in _months) {
      if (upper.contains(m)) {
        matchedMonth = m;
        break;
      }
    }
    final dayMatch = RegExp(r'\b(\d{1,2})\b').firstMatch(startsOn);
    final dayStr = dayMatch != null ? dayMatch.group(1)!.padLeft(2, '0') : '--';
    return (day: dayStr, month: matchedMonth);
  }

  @override
  Widget build(BuildContext context) {
    final bool canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        child: Column(
          children: [
            // 1. Editorial Header Bar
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
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Payment receipts',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'History & transaction records',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _cardSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: IconButton(
                      onPressed: () => _loadPage(_requestedPage),
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      tooltip: 'Refresh receipts',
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

            // 2. Body Content
            Expanded(
              child: FutureBuilder<ReceiptBatch>(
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
                                    : 'Could not load your receipts.',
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
                                  onPressed: () => _loadPage(_requestedPage),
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

                  final batch = snapshot.data!;
                  final pageTotal = _calculatePageTotal(batch.receipts);

                  return RefreshIndicator(
                    color: _voltLime,
                    backgroundColor: _cardSurface,
                    onRefresh: _refresh,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                          children: [
                            // 1. Two-Column Summary Bento Strip
                            if (batch.receipts.isNotEmpty) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: _cardSurface,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(color: _cardBorder),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 34,
                                            height: 34,
                                            decoration: BoxDecoration(
                                              color: _bgDark,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              border: Border.all(
                                                color: _cardBorder,
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons.receipt_long_outlined,
                                              color: _textMuted,
                                              size: 18,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          const Text(
                                            'Receipts on Page',
                                            style: TextStyle(
                                              color: _textMuted,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.baseline,
                                            textBaseline:
                                                TextBaseline.alphabetic,
                                            children: [
                                              Text(
                                                '${batch.receipts.length}',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                batch.receipts.length == 1
                                                    ? 'Receipt'
                                                    : 'Receipts',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Page ${batch.page}',
                                            style: const TextStyle(
                                              color: _textMuted,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: _cardSurface,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(color: _cardBorder),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 34,
                                            height: 34,
                                            decoration: BoxDecoration(
                                              color: _bgDark,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              border: Border.all(
                                                color: _cardBorder,
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons
                                                  .account_balance_wallet_outlined,
                                              color: _textMuted,
                                              size: 18,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          const Text(
                                            'Page Total',
                                            style: TextStyle(
                                              color: _textMuted,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              '${batch.currency} $pageTotal',
                                              style: const TextStyle(
                                                color: _voltLime,
                                                fontSize: 20,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          const Text(
                                            'Verified payments',
                                            style: TextStyle(
                                              color: _textMuted,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                            ],

                            // 2. Empty State
                            if (batch.receipts.isEmpty)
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
                                      Icons.receipt_long_outlined,
                                      color: _textMuted,
                                      size: 38,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      batch.page == 1
                                          ? 'No payment receipts yet.'
                                          : 'No receipts on this page.',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: _textMuted,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            // 3. Left-Accented Timeline Receipt Cards
                            for (final receipt in batch.receipts)
                              _TimelineReceiptCard(
                                receipt: receipt,
                                currency: batch.currency,
                                dateBadge: _extractDateBadge(receipt.startsOn),
                              ),

                            // 4. Pagination Controls
                            if (batch.page > 1 || batch.hasMore) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: _cardSurface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: _cardBorder),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: batch.page > 1
                                          ? () => _loadPage(batch.page - 1)
                                          : null,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        disabledForegroundColor: Colors.white24,
                                        side: BorderSide(
                                          color: batch.page > 1
                                              ? _cardBorder
                                              : Colors.white10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.chevron_left_rounded,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'Prev',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _voltLime,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        'Page ${batch.page}',
                                        style: const TextStyle(
                                          color: _bgDark,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    OutlinedButton(
                                      onPressed: batch.hasMore
                                          ? () => _loadPage(batch.page + 1)
                                          : null,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        disabledForegroundColor: Colors.white24,
                                        side: BorderSide(
                                          color: batch.hasMore
                                              ? _cardBorder
                                              : Colors.white10,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Next',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                          SizedBox(width: 4),
                                          Icon(
                                            Icons.chevron_right_rounded,
                                            size: 18,
                                          ),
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

class _TimelineReceiptCard extends StatelessWidget {
  const _TimelineReceiptCard({
    required this.receipt,
    required this.currency,
    required this.dateBadge,
  });

  final Receipt receipt;
  final String currency;
  final ({String day, String month}) dateBadge;

  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _paidBg = Color(0xFF1F3322);
  static const Color _paidText = Color(0xFF4ADE80);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  IconData _methodIcon(String methodLabel) {
    final lower = methodLabel.toLowerCase();
    if (lower.contains('bank') || lower.contains('transfer')) {
      return Icons.account_balance_outlined;
    }
    if (lower.contains('cash')) {
      return Icons.payments_outlined;
    }
    return Icons.phone_android_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder, width: 1.1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Volt Lime Left Accent Bar
              Container(width: 4, color: _voltLime),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Compact Date Block (Day + Month)
                      Container(
                        width: 48,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _bgDark,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _cardBorder),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              dateBadge.day,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              dateBadge.month,
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Middle: Plan Name, Coverage Range & Payment Method + PAID Pill
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    receipt.planName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '$currency ${receipt.amountLabel}',
                                  style: const TextStyle(
                                    color: _voltLime,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'Coverage: ${receipt.startsOn} – ${receipt.expiresOn}',
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _bgDark,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: _cardBorder),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _methodIcon(receipt.methodLabel),
                                        color: const Color(0xFFD6DCE2),
                                        size: 13,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        receipt.methodLabel,
                                        style: const TextStyle(
                                          color: Color(0xFFD6DCE2),
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _paidBg,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircleAvatar(
                                        radius: 3,
                                        backgroundColor: _paidText,
                                      ),
                                      SizedBox(width: 5),
                                      Text(
                                        'PAID',
                                        style: TextStyle(
                                          color: _paidText,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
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
