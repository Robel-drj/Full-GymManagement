import 'package:flutter/material.dart';

import '../../core/api/gym_api.dart';
import 'membership.dart';
import '../plans/plans_page.dart';
import '../profile/profile_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.api,
    required this.session,
    required this.onSignOut,
  });

  final GymApi api;
  final MemberSession session;
  final VoidCallback onSignOut;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<Membership> _request;

  // PeakFit Gym Palette
  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF212429);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _cardOliveTop = Color(0xFF47570C);
  static const Color _cardOliveBottom = Color(0xFF232C09);
  static const Color _cardOliveBorder = Color(0xFF7B9916);
  static const Color _mutedLabel = Color(0xFF9CA3AF);

  @override
  void initState() {
    super.initState();
    _request = _fetchMembership();
  }

  Future<Membership> _fetchMembership() async {
    final data = await widget.api.membership(widget.session.token);
    return Membership.fromJson(data);
  }

  void _refresh() {
    setState(() => _request = _fetchMembership());
  }

  Future<void> _openProfile() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProfilePage(api: widget.api, session: widget.session),
      ),
    );

    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _cardSurface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: _voltLime, width: 1.1),
          ),
          content: const Text(
            'Password changed. Sign in with your new password.',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ),
      );
      widget.onSignOut();
    }
  }

  /// Estimates progress ratio (0.0 - 1.0) from ISO or parseable date strings if available,
  /// falling back to a clean visual indicator when active vs inactive.
  double _membershipProgress(Membership membership) {
    if (membership.planName == null) return 0.0;
    final expiry = DateTime.tryParse(membership.expiresOn ?? '');
    if (expiry == null) return 0.72;

    final now = DateTime.now();
    final remainingDays = expiry.difference(now).inDays;
    if (remainingDays <= 0) return 0.0;
    return (remainingDays / 30).clamp(0.08, 1.0);
  }

  String _memberCode() {
    final raw = widget.session.token.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final suffix = raw.length >= 4
        ? raw.substring(raw.length - 4).toUpperCase()
        : '0841';
    return 'PF-2026-$suffix';
  }

  void _showQuickQrDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: _cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: _cardBorder),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Member Check-In Pass',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.session.fullName,
                style: const TextStyle(color: _mutedLabel, fontSize: 14),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: _bgDark,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _voltLime.withValues(alpha: 0.45)),
                ),
                child: const Icon(
                  Icons.qr_code_2_rounded,
                  size: 140,
                  color: _voltLime,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _memberCode(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: _voltLime,
                    foregroundColor: _bgDark,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: _bgDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 20,
        title: const Text(
          'Member dashboard',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white,
              size: 21,
            ),
            tooltip: 'Refresh membership',
          ),
          OutlinedButton.icon(
            onPressed: _openProfile,
            style: OutlinedButton.styleFrom(
              backgroundColor: _cardSurface,
              foregroundColor: Colors.white,
              side: const BorderSide(color: _cardBorder),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              minimumSize: const Size(0, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.person_outline, size: 16, color: _voltLime),
            label: const Text(
              'Profile',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: InkWell(
              onTap: widget.onSignOut,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: _cardSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _cardBorder),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.logout_rounded, color: _voltLime, size: 16),
                    SizedBox(width: 5),
                    Text(
                      'Sign out',
                      style: TextStyle(
                        color: _voltLime,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: FutureBuilder<Membership>(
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
                            : 'Could not load your membership.',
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
                          onPressed: _refresh,
                          style: FilledButton.styleFrom(
                            backgroundColor: _voltLime,
                            foregroundColor: _bgDark,
                            shape: const StadiumBorder(),
                          ),
                          child: const Text(
                            'Try again',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final membership = snapshot.data!;
          final expiresOn = membership.expiresOn;
          final paidThrough = membership.paidThrough;
          final hasPlan = membership.planName != null;
          final progress = _membershipProgress(membership);

          return RefreshIndicator(
            color: _voltLime,
            backgroundColor: _cardSurface,
            onRefresh: () async => _refresh(),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
                  children: [
                    // 1. Hero Welcome Banner Card
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        height: 190,
                        decoration: BoxDecoration(
                          color: _cardSurface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _cardBorder, width: 1),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.network(
                              'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?auto=format&fit=crop&w=1000&q=80',
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  Container(color: _cardSurface),
                            ),
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.25),
                                    Colors.black.withValues(alpha: 0.48),
                                    Colors.black.withValues(alpha: 0.88),
                                  ],
                                  stops: const [0.0, 0.5, 1.0],
                                ),
                              ),
                            ),
                            // Top-right PeakFit Gym logo mark
                            Positioned(
                              top: 20,
                              right: 20,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CustomPaint(
                                    size: const Size(52, 22),
                                    painter: const _PeakMountainPainter(
                                      color: _voltLime,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  RichText(
                                    text: const TextSpan(
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        fontStyle: FontStyle.italic,
                                        letterSpacing: -0.2,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: 'PeakFit ',
                                          style: TextStyle(color: _voltLime),
                                        ),
                                        TextSpan(
                                          text: 'Gym',
                                          style: TextStyle(color: Colors.white),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Bottom-left Member Greeting
                            Positioned(
                              left: 20,
                              right: 20,
                              bottom: 18,
                              child: Text(
                                'Welcome,\n${widget.session.fullName}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  height: 1.15,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // 2. Two-Column Bento Stats Strip
                    Row(
                      children: [
                        // Left Tile: Membership Status
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _cardSurface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: _cardBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Icon(
                                      Icons.verified_outlined,
                                      color: _mutedLabel,
                                      size: 20,
                                    ),
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: hasPlan
                                            ? _voltLime
                                            : Colors.amberAccent,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color:
                                                (hasPlan
                                                        ? _voltLime
                                                        : Colors.amberAccent)
                                                    .withValues(alpha: 0.55),
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'Membership Status',
                                  style: TextStyle(
                                    color: _mutedLabel,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  hasPlan ? membership.statusLabel : 'Inactive',
                                  style: TextStyle(
                                    color: hasPlan ? _voltLime : Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Right Tile: Member ID
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _cardSurface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: _cardBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.badge_outlined,
                                  color: _mutedLabel,
                                  size: 20,
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'Member ID',
                                  style: TextStyle(
                                    color: _mutedLabel,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _memberCode(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    // 3. Olive-Lime Gradient Active Membership Card
                    Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [_cardOliveTop, _cardOliveBottom],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _cardOliveBorder, width: 1.2),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(19),
                        child: Stack(
                          children: [
                            // Subtle watermark dumbbell graphic
                            Positioned(
                              right: 10,
                              top: 44,
                              child: Transform.rotate(
                                angle: -0.25,
                                child: Icon(
                                  Icons.fitness_center_rounded,
                                  size: 108,
                                  color: _voltLime.withValues(alpha: 0.12),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          membership.planName ??
                                              'No package yet',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 24,
                                            fontWeight: FontWeight.w800,
                                            height: 1.15,
                                            letterSpacing: -0.4,
                                          ),
                                        ),
                                      ),
                                      if (hasPlan) ...[
                                        const SizedBox(width: 12),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _voltLime,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: const Text(
                                            'CURRENT',
                                            style: TextStyle(
                                              color: _bgDark,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),

                                  // Volt Lime Progress Bar
                                  const SizedBox(height: 18),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: progress,
                                      minHeight: 7,
                                      backgroundColor: Colors.white.withValues(
                                        alpha: 0.16,
                                      ),
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                            _voltLime,
                                          ),
                                    ),
                                  ),

                                  if (expiresOn != null ||
                                      paidThrough != null) ...[
                                    const SizedBox(height: 20),
                                    Divider(
                                      height: 1,
                                      color: Colors.white.withValues(
                                        alpha: 0.18,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    IntrinsicHeight(
                                      child: Row(
                                        children: [
                                          if (expiresOn != null)
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                    'Package expiry',
                                                    style: TextStyle(
                                                      color: Color(0xFFD6DCE2),
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 5),
                                                  Text(
                                                    expiresOn,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 16.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          if (expiresOn != null &&
                                              paidThrough != null)
                                            Container(
                                              width: 1,
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 16,
                                                  ),
                                              color: Colors.white.withValues(
                                                alpha: 0.22,
                                              ),
                                            ),
                                          if (paidThrough != null)
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                    'Paid through',
                                                    style: TextStyle(
                                                      color: Color(0xFFD6DCE2),
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 5),
                                                  Text(
                                                    paidThrough,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 16.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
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
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 4. Split CTA Row (Primary Pill + Circular QR Check-in Button)
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 56,
                            child: FilledButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => PlansPage(
                                      api: widget.api,
                                      session: widget.session,
                                    ),
                                  ),
                                );
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: _voltLime,
                                foregroundColor: _bgDark,
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Browse membership packages',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Icon(Icons.arrow_forward_rounded, size: 20),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 56,
                          height: 56,
                          child: OutlinedButton(
                            onPressed: _showQuickQrDialog,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: _cardSurface,
                              foregroundColor: _voltLime,
                              side: const BorderSide(
                                color: _cardOliveBorder,
                                width: 1.2,
                              ),
                              shape: const CircleBorder(),
                              padding: EdgeInsets.zero,
                            ),
                            child: const Icon(
                              Icons.qr_code_scanner_rounded,
                              size: 24,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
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
      ..strokeWidth = 3.0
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
