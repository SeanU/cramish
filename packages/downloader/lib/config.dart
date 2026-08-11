import 'dart:io';

import 'package:dotenv/dotenv.dart' as dotenv;

class AppConfig {
  AppConfig({
    required this.databasePath,
    this.googleClientId,
    this.googleClientSecret,
    this.googleRedirectUri,
    this.googleOAuthScopes = const <String>[
      'https://www.googleapis.com/auth/youtube.readonly',
    ],
    this.googleOAuthTokenStorePath = 'data/google_oauth_tokens.json',
  });

  final String databasePath;

  /// Google OAuth2 client ID for this CLI (installed app type).
  final String? googleClientId;

  /// Google OAuth2 client secret, if provided.
  ///
  /// Some client types (including Desktop) may require this when
  /// exchanging authorization codes or refreshing tokens.
  final String? googleClientSecret;

  /// Redirect URI used for the Authorization Code + PKCE flow.
  ///
  /// Typically a loopback address such as http://127.0.0.1:51789/callback.
  final String? googleRedirectUri;

  /// Scopes requested when performing the OAuth2 flow.
  ///
  /// Defaults to YouTube readonly access.
  final List<String> googleOAuthScopes;

  /// Path on disk where OAuth2 tokens are stored as JSON.
  ///
  /// Defaults to data/google_oauth_tokens.json relative to the CWD.
  final String googleOAuthTokenStorePath;
}

Future<AppConfig> loadConfig() async {
  // Load from .env in current working directory if present.
  final env = dotenv.DotEnv(includePlatformEnvironment: true)..load();

  final dbPath =
      env['DATABASE_PATH'] ??
      Platform.environment['DATABASE_PATH'] ??
      'data/youtube.db';

  // OAuth-related configuration. These are optional but recommended when
  // using OAuth-backed flows such as transcript download.
  final googleClientId =
      env['GOOGLE_CLIENT_ID'] ?? Platform.environment['GOOGLE_CLIENT_ID'];
  final googleClientSecret = env['GOOGLE_CLIENT_SECRET'] ??
      Platform.environment['GOOGLE_CLIENT_SECRET'];
  final googleRedirectUri = env['GOOGLE_REDIRECT_URI'] ??
      Platform.environment['GOOGLE_REDIRECT_URI'] ??
      'http://127.0.0.1:51789/callback';
  final oauthScopesRaw = env['GOOGLE_OAUTH_SCOPES'] ??
      Platform.environment['GOOGLE_OAUTH_SCOPES'] ??
      'https://www.googleapis.com/auth/youtube.readonly';
  final oauthScopes = oauthScopesRaw
      .split(RegExp(r'[,\s]+'))
      .where((scope) => scope.isNotEmpty)
      .toList();
  final tokenStorePath = env['GOOGLE_OAUTH_TOKEN_PATH'] ??
      Platform.environment['GOOGLE_OAUTH_TOKEN_PATH'] ??
      'data/google_oauth_tokens.json';

  return AppConfig(
    databasePath: dbPath,
    googleClientId: googleClientId,
    googleClientSecret: googleClientSecret,
    googleRedirectUri: googleRedirectUri,
    googleOAuthScopes: oauthScopes,
    googleOAuthTokenStorePath: tokenStorePath,
  );
}
