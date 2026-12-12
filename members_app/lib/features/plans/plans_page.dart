import 'package:flutter/material.dart';

import '../../core/api/gym_api.dart';
import 'membership_plan.dart';
import '../checkout/checkout_page.dart';

class PlansPage extends StatefulWidget {
  const PlansPage({super.key, required this.api, required this.session});

  final GymApi api;
  final MemberSession session;

  @override
  State<PlansPage> createState() => _PlansPageState();
}

class _PlansPageState extends State<PlansPage> {
  late Future<({String currency, List<MembershipPlan> plans})> _request;
  MembershipPlan? _selectedPlan;

  // PeakFit Gym Palette
  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  @override
  void initState() {
    super.initState();
    _request = _fetchPlans();
  }

  Future<({String currency, List<MembershipPlan> plans})> _fetchPlans() async {
    final data = await widget.api.availablePlans(widget.session.token);
    final rows = data['plans'];

    if (rows is! List) {
      throw const GymApiException('The API did not return a package list.');
    }

    final plans = rows.cast<Map<String, dynamic>>().map(MembershipPlan.fromJson).toList();

    return (currency: data['currency'] as String? ?? 'ETB', plans: plans);
  }

  void _refresh() {
    setState(() {
      _selectedPlan = null;
      _request = _fetchPlans();
    });
  }

  MembershipPlan _pickDefaultPlan(List<MembershipPlan> plans) {
    final monthly = plans.where(
      (p) => p.durationDays >= 28 && p.durationDays <= 31,
    );
    if (monthly.isNotEmpty) return monthly.first;
    return plans.length > 1 ? plans[1] : plans.first;
  }

  bool _isSamePlan(MembershipPlan a, MembershipPlan b) {
    return a.name == b.name &&
        a.durationDays == b.durationDays &&
        a.priceLabel == b.priceLabel;
  }

  void _openCheckout(MembershipPlan plan, String currency) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CheckoutPage(
          api: widget.api,
          session: widget.session,
          plan: plan,
          currency: currency,
        ),
      ),
    );
  }

  List<String> _propertiesForPlan(MembershipPlan plan, String currency) {
    final numeric = double.tryParse(
      plan.priceLabel.replaceAll(RegExp(r'[^0-9.]'), ''),
    );
    final dailyText = (numeric != null && numeric > 0 && plan.durationDays > 1)
        ? 'Effective rate: ~${(numeric / plan.durationDays).round()} $currency / day'
        : 'Single-day full facility pass';

    if (plan.durationDays <= 7) {
      return [
        dailyText,
        'Unlimited gym floor & cardio access',
        'Locker room & shower facilities',
      ];
    } else if (plan.durationDays >= 60) {
      return [
        dailyText,
        'Unlimited gym floor, cardio & group classes',
        'Priority trainer consultation & locker access',
      ];
    }
    return [
      dailyText,
      'Unlimited gym floor & cardio access',
      'Free trainer orientation & locker room access',
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: _bgDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.white,
            size: 20,
          ),
          tooltip: 'Back',
        ),
        title: const Text(
          'Membership packages',
          style: TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white,
              size: 23,
            ),
            tooltip: 'Refresh packages',
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          Container(
            height: 1,
            width: double.infinity,
            color: _cardBorder.withValues(alpha: 0.7),
          ),
          Expanded(
            child: FutureBuilder<({String currency, List<MembershipPlan> plans})>(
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
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            error is GymApiException
                                ? error.message
                                : 'Could not load packages. Tap Refresh to try again.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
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
                        ],
                      ),
                    ),
                  );
                }

                final result = snapshot.data!;

                if (result.plans.isEmpty) {
                  return const Center(
                    child: Text(
                      'No packages are available right now.',
                      style: TextStyle(color: _textMuted, fontSize: 15),
                    ),
                  );
                }

                final defaultPlan = _pickDefaultPlan(result.plans);
                final activePlan = _selectedPlan ?? defaultPlan;

                return Column(
                  children: [
                    Expanded(
                      child: RefreshIndicator(
                        color: _voltLime,
                        backgroundColor: _cardSurface,
                        onRefresh: () async => _refresh(),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                18,
                                20,
                                24,
                              ),
                              children: [
                                const Text(
                                  'Tap any package below to inspect its properties',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                const SizedBox(height: 18),

                                // 1. Selected Package Olive-Lime Hero Card (Shows Properties)
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  child: _FeaturedPlanCard(
                                    key: ValueKey(
                                      '${activePlan.name}_${activePlan.durationDays}',
                                    ),
                                    plan: activePlan,
                                    currency: result.currency,
                                    isPopular: _isSamePlan(
                                      activePlan,
                                      defaultPlan,
                                    ),
                                    properties: _propertiesForPlan(
                                      activePlan,
                                      result.currency,
                                    ),
                                    onCheckout: () => _openCheckout(
                                      activePlan,
                                      result.currency,
                                    ),
                                  ),
                                ),

                                if (result.plans.length > 1) ...[
                                  const SizedBox(height: 24),
                                  const Text(
                                    'ALL PACKAGES',
                                    style: TextStyle(
                                      color: _textMuted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                  const SizedBox(height: 12),

                                  // 2. Selectable Package Cards
                                  for (final plan in result.plans)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: _SelectablePlanCard(
                                        plan: plan,
                                        currency: result.currency,
                                        isSelected: _isSamePlan(
                                          plan,
                                          activePlan,
                                        ),
                                        isPopular: _isSamePlan(
                                          plan,
                                          defaultPlan,
                                        ),
                                        onTap: () {
                                          setState(() => _selectedPlan = plan);
                                        },
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // 3. Persistent Bottom Checkout CTA Dock
                    Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: _bgDark,
                        border: Border(
                          top: BorderSide(color: _cardBorder, width: 1),
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                12,
                                20,
                                14,
                              ),
                              child: SizedBox(
                                width: double.infinity,
                                height: 54,
                                child: FilledButton(
                                  onPressed: () => _openCheckout(
                                    activePlan,
                                    result.currency,
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _voltLime,
                                    foregroundColor: _bgDark,
                                    shape: const StadiumBorder(),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          'Continue with ${activePlan.name}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                          ),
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
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturedPlanCard extends StatelessWidget {
  const _FeaturedPlanCard({
    super.key,
    required this.plan,
    required this.currency,
    required this.isPopular,
    required this.properties,
    required this.onCheckout,
  });

  final MembershipPlan plan;
  final String currency;
  final bool isPopular;
  final List<String> properties;
  final VoidCallback onCheckout;

  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardOliveTop = Color(0xFF47570C);
  static const Color _cardOliveBottom = Color(0xFF232C09);
  static const Color _cardOliveBorder = Color(0xFF8EB118);
  static const Color _voltLime = Color(0xFFC8F000);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_cardOliveTop, _cardOliveBottom],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _cardOliveBorder, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: _voltLime.withValues(alpha: 0.10),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Dumbbell Icon + SELECTED / POPULAR Pill Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Transform.rotate(
                  angle: -0.35,
                  child: const Icon(
                    Icons.fitness_center_rounded,
                    color: _voltLime,
                    size: 30,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _voltLime,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isPopular
                            ? Icons.local_fire_department_rounded
                            : Icons.check_circle_rounded,
                        color: _bgDark,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isPopular ? 'POPULAR' : 'SELECTED',
                        style: const TextStyle(
                          color: _bgDark,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Plan Title
            Text(
              plan.name,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 23,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),

            const SizedBox(height: 10),

            // Duration & Currency Pills
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    plan.durationDays == 1
                        ? 'Duration: 1 day'
                        : 'Duration: ${plan.durationDays} days',
                    style: const TextStyle(
                      color: Color(0xFFE5EAD7),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Currency: $currency',
                    style: const TextStyle(
                      color: Color(0xFFE5EAD7),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Price + Quick Checkout Circle Button
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '$currency ${plan.priceLabel}',
                          style: const TextStyle(
                            color: _voltLime,
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          plan.durationDays == 1
                              ? '/ day'
                              : '/ ${plan.durationDays} days',
                          style: const TextStyle(
                            color: Color(0xFFD6DCE2),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                InkWell(
                  onTap: onCheckout,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: _voltLime,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.chevron_right_rounded,
                      color: _bgDark,
                      size: 26,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),
            Divider(height: 1, color: Colors.white.withValues(alpha: 0.16)),
            const SizedBox(height: 14),

            // Package Properties List
            for (int i = 0; i < properties.length; i++) ...[
              _PerkRow(text: properties[i]),
              if (i < properties.length - 1) const SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
  }
}

class _PerkRow extends StatelessWidget {
  const _PerkRow({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: const BoxDecoration(
            color: Color(0xFFC8F000),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Color(0xFFE5EAD7),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _SelectablePlanCard extends StatelessWidget {
  const _SelectablePlanCard({
    required this.plan,
    required this.currency,
    required this.isSelected,
    required this.isPopular,
    required this.onTap,
  });

  final MembershipPlan plan;
  final String currency;
  final bool isSelected;
  final bool isPopular;
  final VoidCallback onTap;

  static const Color _bgDark = Color(0xFF141619);
  static const Color _cardSurface = Color(0xFF1E2226);
  static const Color _cardBorder = Color(0xFF343844);
  static const Color _iconBadgeBg = Color(0xFF2B311B);
  static const Color _pillBg = Color(0xFF2A2E35);
  static const Color _voltLime = Color(0xFFC8F000);
  static const Color _textMuted = Color(0xFFA0A5AD);

  IconData _iconForDuration(int days) {
    if (days <= 7) return Icons.confirmation_number_outlined;
    if (days >= 60) return Icons.workspace_premium_outlined;
    return Icons.fitness_center_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isSelected ? _voltLime : _cardBorder,
          width: isSelected ? 1.5 : 1.1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        splashColor: _voltLime.withValues(alpha: 0.10),
        highlightColor: _voltLime.withValues(alpha: 0.05),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              // Rounded Olive-Tinted Icon Badge
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isSelected ? _voltLime : _iconBadgeBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _voltLime.withValues(alpha: 0.35)),
                ),
                child: Icon(
                  _iconForDuration(plan.durationDays),
                  color: isSelected ? _bgDark : _voltLime,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),

              // Plan Name, Duration Pill & ETB Price
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            plan.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        if (isPopular) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _iconBadgeBg,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _voltLime.withValues(alpha: 0.4),
                              ),
                            ),
                            child: const Text(
                              'POPULAR',
                              style: TextStyle(
                                color: _voltLime,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _pillBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            plan.durationDays == 1
                                ? '1 day'
                                : '${plan.durationDays} days',
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '$currency ${plan.priceLabel}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),
              Icon(
                isSelected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: isSelected ? _voltLime : _textMuted,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
