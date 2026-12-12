class Receipt {
  const Receipt({
    required this.planName,
    required this.startsOn,
    required this.expiresOn,
    required this.amountMinor,
    required this.method,
  });

  final String planName;
  final String startsOn;
  final String expiresOn;
  final int amountMinor;
  final String method;

  factory Receipt.fromJson(Map<String, dynamic> json) {
    return Receipt(
      planName: json['planName'] as String,
      startsOn: json['startsOn'] as String,
      expiresOn: json['expiresOn'] as String,
      amountMinor: json['amountMinor'] as int,
      method: json['method'] as String,
    );
  }

  String get amountLabel => (amountMinor / 100).toStringAsFixed(2);

  String get methodLabel => switch (method) {
    'cash' => 'Cash',
    'bank_transfer' => 'Bank transfer',
    'online' => 'Online',
    _ => 'Payment',
  };
}

class ReceiptBatch {
  const ReceiptBatch({
    required this.receipts,
    required this.currency,
    required this.page,
    required this.hasMore,
  });

  final List<Receipt> receipts;
  final String currency;
  final int page;
  final bool hasMore;

  factory ReceiptBatch.fromJson(Map<String, dynamic> json) {
    final rows = (json['receipts'] as List).cast<Map<String, dynamic>>();

    return ReceiptBatch(
      receipts: rows.map(Receipt.fromJson).toList(),
      currency: json['currency'] as String? ?? 'ETB',
      page: json['page'] as int,
      hasMore: json['hasMore'] == true,
    );
  }
}
