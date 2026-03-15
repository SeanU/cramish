import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

class DatabaseManager {
  DatabaseManager(this.path);

  final String path;

  late final Database _db = _openAndMigrate();

  Database get db => _db;

  Database _openAndMigrate() {
    final file = File(path);
    file.parent.createSync(recursive: true);
    final database = sqlite3.open(path);
    _runMigrations(database);
    return database;
  }

  void _runMigrations(Database db) {
    db.execute('PRAGMA foreign_keys = ON;');

    db.execute('''
      CREATE TABLE IF NOT EXISTS channels (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        custom_url TEXT,
        published_at TEXT NOT NULL,
        last_synced_at TEXT NOT NULL
      );
    ''');

    db.execute('''
      CREATE TABLE IF NOT EXISTS videos (
        id TEXT PRIMARY KEY,
        channel_id TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        published_at TEXT NOT NULL,
        duration_seconds INTEGER,
        view_count INTEGER,
        like_count INTEGER,
        comment_count INTEGER,
        thumbnails_json TEXT,
        synced_transcript INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (channel_id) REFERENCES channels(id) ON DELETE CASCADE
      );
    ''');

    db.execute('''
      CREATE TABLE IF NOT EXISTS transcripts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        video_id TEXT NOT NULL,
        language TEXT NOT NULL,
        is_auto_generated INTEGER NOT NULL,
        raw_text TEXT NOT NULL,
        FOREIGN KEY (video_id) REFERENCES videos(id) ON DELETE CASCADE
      );
    ''');

    db.execute('''
      CREATE TABLE IF NOT EXISTS transcript_segments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        transcript_id INTEGER NOT NULL,
        start_seconds REAL NOT NULL,
        end_seconds REAL NOT NULL,
        text TEXT NOT NULL,
        FOREIGN KEY (transcript_id) REFERENCES transcripts(id) ON DELETE CASCADE
      );
    ''');
  }

  void close() {
    _db.dispose();
  }
}

