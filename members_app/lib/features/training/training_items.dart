class TrainingPost {
  const TrainingPost({
    required this.title,
    required this.body,
    required this.authorName,
    required this.videoUrl,
    this.imageUrl,
    this.videoPlaybackUrl,
    
  });

  final String title;
  final String body;
  final String? authorName;
  final String? videoUrl;
final String? imageUrl;
final String? videoPlaybackUrl;
  factory TrainingPost.fromJson(Map<String, dynamic> json) {
    return TrainingPost(
      videoPlaybackUrl: json['videoPlaybackUrl'] as String?,
      imageUrl: json['imageUrl'] as String?,
      title: json['title'] as String,
      body: json['body'] as String,
      authorName: json['authorName'] as String?,
      videoUrl: json['videoUrl'] as String?,
    );
  }
}

class TrainingEvent {
  const TrainingEvent({
    required this.title,
    required this.description,
    required this.startsAt,
  });

  final String title;
  final String? description;
  final DateTime? startsAt;

  factory TrainingEvent.fromJson(Map<String, dynamic> json) {
    final startsAt = json['startsAt'] as String?;

    return TrainingEvent(
      title: json['title'] as String,
      description: json['description'] as String?,
      startsAt: startsAt == null ? null : DateTime.tryParse(startsAt),
    );
  }
}
