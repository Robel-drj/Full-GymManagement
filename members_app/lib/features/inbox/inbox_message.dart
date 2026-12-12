class InboxMessage {
  const InboxMessage({
    required this.id,
    required this.subject,
    required this.body,
    required this.senderName,
    required this.readAt,
  });

  final String id;
  final String subject;
  final String body;
  final String senderName;
  final String? readAt;

  bool get isUnread => readAt == null;

  factory InboxMessage.fromJson(Map<String, dynamic> json) {
    return InboxMessage(
      id: json['id'] as String,
      subject: json['subject'] as String,
      body: json['body'] as String,
      senderName: json['senderName'] as String,
      readAt: json['readAt'] as String?,
    );
  }
}

class InboxBatch {
  const InboxBatch({
    required this.messages,
    required this.unreadCount,
    required this.page,
    required this.hasMore,
  });

  final List<InboxMessage> messages;
  final int unreadCount;
  final int page;
  final bool hasMore;

  factory InboxBatch.fromJson(Map<String, dynamic> json) {
    final rows = (json['messages'] as List).cast<Map<String, dynamic>>();

    return InboxBatch(
      messages: rows.map(InboxMessage.fromJson).toList(),
      unreadCount: json['unreadCount'] as int,
      page: json['page'] as int,
      hasMore: json['hasMore'] == true,
    );
  }
}
