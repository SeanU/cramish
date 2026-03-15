import 'package:sqlite3/sqlite3.dart';

class ChannelRepository {
  ChannelRepository(this.db);

  final Database db;

  void upsertChannel({
    required String id,
    required String title,
    required String description,
    required String? customUrl,
    required String publishedAt,
    required String lastSyncedAt,
  }) {
    db.execute(
      '''
      INSERT INTO channels (id, title, description, custom_url, published_at, last_synced_at)
      VALUES (?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        title=excluded.title,
        description=excluded.description,
        custom_url=excluded.custom_url,
        published_at=excluded.published_at,
        last_synced_at=excluded.last_synced_at
      ''',
      [id, title, description, customUrl, publishedAt, lastSyncedAt],
    );
  }
}

