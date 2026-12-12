class MembershipPlan {
  const MembershipPlan({
    required this.name,
    required this.durationDays,
    required this.priceMinor,
    required this.id,
  });
final String id;
  final String name;
  final int durationDays;
  final int priceMinor;

  factory MembershipPlan.fromJson(Map<String, dynamic> json) {
    return MembershipPlan(
      name: json['name'] as String,
      durationDays: json['durationDays'] as int,
      priceMinor: json['priceMinor'] as int,
      id: json['id'] as String,
    );
  }

  String get priceLabel => (priceMinor / 100).toStringAsFixed(2);
}
