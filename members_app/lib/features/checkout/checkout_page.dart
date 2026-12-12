import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api/gym_api.dart';
import '../plans/membership_plan.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({
    super.key,
    required this.api,
    required this.session,
    required this.plan,
    required this.currency,
  });

  final GymApi api;
  final MemberSession session;
  final MembershipPlan plan;
  final String currency;

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

enum _PaymentMethod { telebirr, bankTransfer }

class _CheckoutPageState extends State<CheckoutPage> {
  _PaymentMethod _selectedMethod = _PaymentMethod.telebirr;
  final TextEditingController _referenceController = TextEditingController();
  late final String _requestId;
  bool _submitting = false;
  String? _errorMessage;
  Map<String, dynamic>? _checkoutResult;

  // PeakFit Gym Palette
  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _cardOliveTop = Color(0xFF47570C);
  static const Color _cardOliveBottom = Color(0xFF232C09);
  static const Color _cardOliveBorder = Color(0xFF7B9916);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  @override
  void initState() {
    super.initState();
    _requestId = _generateRequestId();
  }

  @override
  void dispose() {
    _referenceController.dispose();
    super.dispose();
  }

  String _generateRequestId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-'
        '${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }

  String _memberReferenceCode() {
    final raw = widget.session.token.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final suffix = raw.length >= 4
        ? raw.substring(raw.length - 4).toUpperCase()
        : '0841';
    return 'PF-2026-$suffix';
  }

  Future<void> _submitCheckout() async {
    if (_submitting) return;

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      final checkout = await widget.api.createCheckout(
        token: widget.session.token,
        planId: widget.plan.id,
        requestId: _requestId,
      );

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _checkoutResult = checkout;
      });
    } on GymApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = 'Could not start checkout. Please try again.';
      });
    }
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _cardSurface,
        behavior: SnackBarBehavior.floating,
        content: Text(
          '$label copied to clipboard',
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isConfirmed = _checkoutResult != null;
    final currentStep = isConfirmed ? 3 : 2;
    final plan = widget.plan;
    final currency = widget.currency;

    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: _bgDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: Container(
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
          ),
        ),
        title: const Text(
          'Checkout',
          style: TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            height: 1,
            width: double.infinity,
            color: _cardBorder.withValues(alpha: 0.7),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: isConfirmed
                    ? _buildSuccessState(currency)
                    : _buildCheckoutForm(currentStep, plan, currency),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckoutForm(
    int currentStep,
    MembershipPlan plan,
    String currency,
  ) {
    final memberRef = _memberReferenceCode();
    final isTelebirr = _selectedMethod == _PaymentMethod.telebirr;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            children: [
              // 1. 3-Step Progress Tracker
              _StepProgressTracker(currentStep: currentStep),

              const SizedBox(height: 22),

              // 2. Compact Olive-Lime Selected Package Strip
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_cardOliveTop, _cardOliveBottom],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _cardOliveBorder, width: 1.2),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _voltLime.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _voltLime.withValues(alpha: 0.35),
                        ),
                      ),
                      child: const Icon(
                        Icons.fitness_center_rounded,
                        color: _voltLime,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            plan.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            plan.durationDays == 1
                                ? '1 day • full gym floor access'
                                : '${plan.durationDays} days • full gym floor access',
                            style: const TextStyle(
                              color: Color(0xFFD6DCE2),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '$currency ${plan.priceLabel}',
                      style: const TextStyle(
                        color: _voltLime,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // 3. Payment Method Selection
              const Text(
                'Select Payment Method',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Choose how you would like to complete your payment.',
                style: TextStyle(color: _textMuted, fontSize: 13.5),
              ),
              const SizedBox(height: 14),

              _PaymentOptionTile(
                title: 'Telebirr Mobile Money',
                subtitle: 'Instant mobile wallet transfer',
                icon: Icons.phone_android_rounded,
                selected: isTelebirr,
                onTap: () =>
                    setState(() => _selectedMethod = _PaymentMethod.telebirr),
              ),
              const SizedBox(height: 12),
              _PaymentOptionTile(
                title: 'CBE / Bank Transfer',
                subtitle: 'Commercial Bank of Ethiopia transfer',
                icon: Icons.account_balance_rounded,
                selected: !isTelebirr,
                onTap: () => setState(
                  () => _selectedMethod = _PaymentMethod.bankTransfer,
                ),
              ),

              const SizedBox(height: 16),

              // 4. Olive-Tinted Payment Instructions & Reference Box
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF232B10),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _cardOliveBorder.withValues(alpha: 0.75),
                    width: 1.2,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          color: _voltLime,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isTelebirr
                              ? 'Telebirr Payment Instructions'
                              : 'Bank Transfer Instructions',
                          style: const TextStyle(
                            color: _voltLime,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isTelebirr
                          ? 'Send $currency ${plan.priceLabel} via Telebirr to PeakFit Gym and include your member ID below in the payment note.'
                          : 'Transfer $currency ${plan.priceLabel} to PeakFit Gym (CBE) and include your member ID below as the transfer reference.',
                      style: const TextStyle(
                        color: Color(0xFFE5EAD7),
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () => _copyToClipboard(memberRef, 'Reference ID'),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: _bgDark.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _voltLime.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Reference: $memberRef',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Row(
                              children: [
                                Icon(
                                  Icons.copy_rounded,
                                  color: _voltLime,
                                  size: 15,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Copy',
                                  style: TextStyle(
                                    color: _voltLime,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _referenceController,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Transaction / receipt number (optional)',
                        hintStyle: const TextStyle(
                          color: _textMuted,
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: _bgDark.withValues(alpha: 0.75),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _cardBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _cardBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _voltLime),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // 5. Totals Breakdown Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _cardBorder),
                ),
                child: Column(
                  children: [
                    _SummaryLine(
                      label: 'Subtotal',
                      value: '$currency ${plan.priceLabel}',
                    ),
                    const SizedBox(height: 10),
                    _SummaryLine(label: 'Service Fee', value: '$currency 0'),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1, color: _cardBorder),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Due',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '$currency ${plan.priceLabel}',
                          style: const TextStyle(
                            color: _voltLime,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        // 6. Bottom Confirm & Pay Dock
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: _bgDark,
            border: Border(top: BorderSide(color: _cardBorder, width: 1)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton(
                      onPressed: _submitting ? null : _submitCheckout,
                      style: FilledButton.styleFrom(
                        backgroundColor: _voltLime,
                        disabledBackgroundColor: _voltLime.withValues(
                          alpha: 0.45,
                        ),
                        foregroundColor: _bgDark,
                        shape: const StadiumBorder(),
                      ),
                      child: _submitting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: _bgDark,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Confirm & Pay $currency ${plan.priceLabel}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 20,
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isTelebirr
                        ? 'Secure payment via Telebirr • Instant verification'
                        : 'Secure payment via Bank Transfer • Receipt logged',
                    style: const TextStyle(color: _textMuted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSuccessState(String currency) {
    final checkout = _checkoutResult!;
    final checkoutId = checkout['id'] ?? checkout['reference'] ?? _requestId;
    final status = checkout['status']?.toString();

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const _StepProgressTracker(currentStep: 3),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _cardSurface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _cardOliveBorder, width: 1.4),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: _voltLime,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: _voltLime.withValues(alpha: 0.35),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: _bgDark,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Checkout Started',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your ${widget.plan.name} ($currency ${widget.plan.priceLabel}) checkout has been created.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _textMuted,
                    fontSize: 14.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _bgDark,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _cardBorder),
                  ),
                  child: Column(
                    children: [
                      _SummaryLine(label: 'Checkout ID', value: '$checkoutId'),
                      if (status != null && status.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _SummaryLine(
                          label: 'Status',
                          value: status.toUpperCase(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: _voltLime,
                      foregroundColor: _bgDark,
                      shape: const StadiumBorder(),
                    ),
                    child: const Text(
                      'Back to dashboard',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

class _StepProgressTracker extends StatelessWidget {
  const _StepProgressTracker({required this.currentStep});

  final int currentStep;

  static const Color _cardBorder = Color(0xFF343844);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _StepNode(
          label: '1. Review Plan',
          completed: currentStep > 1,
          active: currentStep == 1,
        ),
        Expanded(
          child: Container(
            height: 2,
            margin: const EdgeInsets.only(bottom: 18),
            color: currentStep >= 2 ? _voltLime : _cardBorder,
          ),
        ),
        _StepNode(
          label: '2. Payment',
          completed: currentStep > 2,
          active: currentStep == 2,
        ),
        Expanded(
          child: Container(
            height: 2,
            margin: const EdgeInsets.only(bottom: 18),
            color: currentStep >= 3 ? _voltLime : _cardBorder,
          ),
        ),
        _StepNode(
          label: '3. Confirm',
          completed: false,
          active: currentStep == 3,
        ),
      ],
    );
  }
}

class _StepNode extends StatelessWidget {
  const _StepNode({
    required this.label,
    required this.completed,
    required this.active,
  });

  final String label;
  final bool completed;
  final bool active;

  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: completed
                ? _textMuted
                : active
                ? _voltLime
                : _cardSurface,
            shape: BoxShape.circle,
            border: Border.all(
              color: active
                  ? _voltLime
                  : completed
                  ? _textMuted
                  : _cardBorder,
              width: 1.5,
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: _voltLime.withValues(alpha: 0.45),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: completed
                ? const Icon(Icons.check_rounded, size: 15, color: _bgDark)
                : active
                ? Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: _bgDark,
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            color: active ? _voltLime : _textMuted,
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  const _PaymentOptionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _iconBox = Color(0xFF2A2E35);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? _voltLime : _cardBorder,
          width: selected ? 1.5 : 1.1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        splashColor: _voltLime.withValues(alpha: 0.10),
        highlightColor: _voltLime.withValues(alpha: 0.05),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _iconBox,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  color: selected ? _voltLime : Colors.white,
                  size: 21,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(color: _textMuted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? _voltLime : _textMuted,
                size: 23,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFFA0A5AD), fontSize: 14),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
