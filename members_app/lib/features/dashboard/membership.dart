class Membership {
  const Membership({
    required this.planName,
    required this.status,
    required this.expiresOn,
    required this.paidThrough,
  });

  final String? planName;
  final String status;
  final String? expiresOn;
  final String? paidThrough;

  factory Membership.fromJson(Map<String, dynamic> json) {
    return Membership(
      planName: json['planName'] as String?,
      status: json['status'] as String? ?? '',
      expiresOn: json['expiresOn'] as String?,
      paidThrough: json['paidThrough'] as String?,
    );
  }

  String get statusLabel => switch (status) {
    'active' => 'Active',
    'expiring_soon' => 'Expiring soon',
    'expired' => 'Expired',
    'no_package' => 'No package yet',
    _ => 'Status unavailable',
  };
}
