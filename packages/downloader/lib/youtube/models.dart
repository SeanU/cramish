class Channel {
  Channel({
    required this.id,
    required this.title,
    required this.description,
    required this.customUrl,
    required this.publishedAt,
  });

  final String id;
  final String title;
  final String description;
  final String? customUrl;
  final String publishedAt;
}

class Video {
  Video({
    required this.id,
    required this.channelId,
    required this.title,
    required this.description,
    required this.publishedAt,
    required this.durationSeconds,
    required this.viewCount,
    required this.likeCount,
    required this.commentCount,
    required this.thumbnailsJson,
  });

  final String id;
  final String channelId;
  final String title;
  final String description;
  final String publishedAt;
  final int? durationSeconds;
  final int? viewCount;
  final int? likeCount;
  final int? commentCount;
  final String? thumbnailsJson;
}

