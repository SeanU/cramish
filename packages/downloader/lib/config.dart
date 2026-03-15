import 'dart:io';

import 'package:dotenv/dotenv.dart' as dotenv;

class AppConfig {
  AppConfig({
    required this.youtubeApiKey,
    required this.databasePath,
  });

  final String youtubeApiKey;
  final String databasePath;
}

Future<AppConfig> loadConfig() async {
  // Load from .env in current working directory if present.
  if (File('.env').existsSync()) {
    dotenv.load();
  }

  final apiKey = dotenv.env['YOUTUBE_API_KEY'] ?? Platform.environment['YOUTUBE_API_KEY'];
  if (apiKey == null || apiKey.isEmpty) {
    throw Exception('YOUTUBE_API_KEY is not set in .env or environment variables.');
  }

  final dbPath = dotenv.env['DATABASE_PATH'] ?? Platform.environment['DATABASE_PATH'] ?? 'data/youtube.db';

  return AppConfig(
    youtubeApiKey: apiKey,
    databasePath: dbPath,
  );
}

