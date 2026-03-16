import 'package:args/args.dart';

import 'package:downloader/auth/google_oauth.dart';
import 'package:downloader/config.dart';
import 'package:downloader/db/database.dart';
import 'package:downloader/db/video_repository.dart';
import 'package:downloader/services/sync_service.dart';

Future<void> main(List<String> arguments) async {
  final parser = ArgParser();

  final initDbCommand = ArgParser();

  final syncChannelCommand = ArgParser()
    ..addOption(
      'channel',
      abbr: 'c',
      help: 'Channel ID, handle, or URL to sync.',
      valueHelp: 'CHANNEL',
    )
    ..addFlag(
      'with-transcripts',
      abbr: 't',
      help: 'Attempt to download transcripts where possible.',
      defaultsTo: false,
    )
    ..addOption(
      'max-videos',
      abbr: 'n',
      help: 'Maximum number of recent videos to sync.',
      valueHelp: 'N',
    );

  final listVideosCommand = ArgParser()
    ..addOption(
      'channel',
      abbr: 'c',
      help: 'Channel ID whose videos to list.',
      valueHelp: 'CHANNEL_ID',
    )
    ..addOption(
      'limit',
      abbr: 'n',
      help: 'Maximum number of videos to list.',
      valueHelp: 'N',
    );

  final showVideoCommand = ArgParser()
    ..addOption(
      'id',
      abbr: 'i',
      help: 'Video ID to show.',
      valueHelp: 'VIDEO_ID',
    );

  final authCommand = ArgParser();

  parser
    ..addCommand('init-db', initDbCommand)
    ..addCommand('sync-channel', syncChannelCommand)
    ..addCommand('list-videos', listVideosCommand)
    ..addCommand('show-video', showVideoCommand)
    ..addCommand('auth', authCommand);

  ArgResults results;
  try {
    results = parser.parse(arguments);
  } on FormatException catch (e) {
    print('Error: ${e.message}');
    _printUsage(parser);
    return;
  }

  final command = results.command;
  if (command == null) {
    _printUsage(parser);
    return;
  }

  switch (command.name) {
    case 'init-db':
      await _handleInitDb();
      break;
    case 'sync-channel':
      await _handleSyncChannel(command);
      break;
    case 'list-videos':
      await _handleListVideos(command);
      break;
    case 'show-video':
      await _handleShowVideo(command);
      break;
    case 'auth':
      await _handleAuth();
      break;
    default:
      _printUsage(parser);
  }
}

void _printUsage(ArgParser parser) {
  print('YouTube Downloader CLI');
  print('');
  print('Usage: downloader <command> [options]');
  print('');
  print('Commands:');
  print('  init-db       Initialize or migrate the SQLite database');
  print('  sync-channel  Sync videos and transcripts for a channel');
  print('  list-videos   List videos from the local database');
  print('  show-video    Show details for a specific video');
  print('  auth          Perform OAuth2 login for Google APIs');
  print('');
  print('Run "downloader <command> --help" for command-specific options.');
}

Future<void> _handleInitDb() async {
  final config = await loadConfig();
  final manager = DatabaseManager(config.databasePath);
  // Opening the manager runs migrations.
  manager.close();
  print('Database initialized at ${config.databasePath}');
}

Future<void> _handleSyncChannel(ArgResults command) async {
  final channelInput = command['channel'] as String?;
  if (channelInput == null || channelInput.isEmpty) {
    print('Error: --channel is required.');
    return;
  }

  final withTranscripts = command['with-transcripts'] as bool? ?? false;
  final maxVideosRaw = command['max-videos'] as String?;
  final maxVideos = maxVideosRaw != null ? int.tryParse(maxVideosRaw) : null;

  final config = await loadConfig();

  // Initialize OAuth token provider if configured; this will be required
  // when downloading transcripts.
  GoogleOAuthTokenProvider? tokenProvider;
  if (config.googleClientId != null &&
      config.googleClientId!.isNotEmpty) {
    tokenProvider = FileBackedGoogleOAuthTokenProvider(
      config: config,
    );
  }

  final syncService = SyncService(
    config: config,
    tokenProvider: tokenProvider,
  );
  try {
    await syncService.syncChannel(
      channelInput,
      withTranscripts: withTranscripts,
      maxVideos: maxVideos,
    );
    print('Sync completed.');
  } finally {
    syncService.close();
  }
}

Future<void> _handleAuth() async {
  final config = await loadConfig();
  if (config.googleClientId == null ||
      config.googleClientId!.isEmpty) {
    print(
      'GOOGLE_CLIENT_ID is not configured. Set it in .env or the environment '
      'before running the auth command.',
    );
    return;
  }

  final provider = FileBackedGoogleOAuthTokenProvider(config: config);
  try {
    await provider.getAccessToken();
    print('OAuth login completed and tokens stored at '
        '${config.googleOAuthTokenStorePath}.');
  } catch (e) {
    print('OAuth login failed: $e');
  }
}

Future<void> _handleListVideos(ArgResults command) async {
  final channelId = command['channel'] as String?;
  if (channelId == null || channelId.isEmpty) {
    print('Error: --channel is required.');
    return;
  }

  final limitRaw = command['limit'] as String?;
  final limit = limitRaw != null ? int.tryParse(limitRaw) : null;

  final config = await loadConfig();
  final manager = DatabaseManager(config.databasePath);
  try {
    final repo = VideoRepository(manager.db);
    final rows = repo.listVideosByChannel(channelId, limit: limit);
    if (rows.isEmpty) {
      print('No videos found for channel $channelId');
      return;
    }

    for (final row in rows) {
      print('${row['id']} | ${row['published_at']} | ${row['title']}');
    }
  } finally {
    manager.close();
  }
}

Future<void> _handleShowVideo(ArgResults command) async {
  final videoId = command['id'] as String?;
  if (videoId == null || videoId.isEmpty) {
    print('Error: --id is required.');
    return;
  }

  final config = await loadConfig();
  final manager = DatabaseManager(config.databasePath);
  try {
    final db = manager.db;
    final videoRows = db.select(
      'SELECT id, title, description, published_at FROM videos WHERE id = ?',
      [videoId],
    );
    if (videoRows.isEmpty) {
      print('Video not found: $videoId');
      return;
    }
    final video = videoRows.first;
    print('Video: ${video['id']}');
    print('Title: ${video['title']}');
    print('Published: ${video['published_at']}');
    print('');

    final transcriptRows = db.select(
      'SELECT language, is_auto_generated, raw_text FROM transcripts WHERE video_id = ? LIMIT 1',
      [videoId],
    );
    if (transcriptRows.isNotEmpty) {
      final t = transcriptRows.first;
      final text = (t['raw_text'] as String?) ?? '';
      final preview = text.length > 400 ? '${text.substring(0, 400)}...' : text;
      print('Transcript (${t['language']}, auto=${t['is_auto_generated']})');
      print(preview);
    } else {
      print('No transcript stored.');
    }
  } finally {
    manager.close();
  }
}

