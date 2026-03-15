import 'package:sqlite3/sqlite3.dart';

class VideoRepository {
  VideoRepository(this.db);

  final Database db;

  void upsertVideo({
    required String id,
    required String channelId,
    required String title,
    required String description,
    required String publishedAt,
    required int? durationSeconds,
    required int? viewCount,
    required int? likeCount,
    required int? commentCount,
    required String? thumbnailsJson,
    required bool syncedTranscript,
  }) {
    db.execute(
      '''
      INSERT INTO videos (
        id,
        channel_id,
        title,
        description,
        published_at,
        duration_seconds,
        view_count,
        like_count,
        comment_count,
        thumbnails_json,
        synced_transcript
      )
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        channel_id=excluded.channel_id,
        title=excluded.title,
        description=excluded.description,
        published_at=excluded.published_at,
        duration_seconds=excluded.duration_seconds,
        view_count=excluded.view_count,
        like_count=excluded.like_count,
        comment_count=excluded.comment_count,
        thumbnails_json=excluded.thumbnails_json,
        synced_transcript=excluded.synced_transcript
      ''',
      [
        id,
        channelId,
        title,
        description,
        publishedAt,
        durationSeconds,
        viewCount,
        likeCount,
        commentCount,
        thumbnailsJson,
        syncedTranscript ? 1 : 0,
      ],
    );
  }

  List<Map<String, Object?>> listVideosByChannel(String channelId, {int? limit}) {
    final buffer = StringBuffer(
      'SELECT id, title, published_at FROM videos WHERE channel_id = ? ORDER BY published_at DESC',
    );
    final params = <Object?>[channelId];
    if (limit != null) {
      buffer.write(' LIMIT ?');
      params.add(limit);
    }
    final result = db.select(buffer.toString(), params);
    return result.map((row) => row).toList();
  }
}

