import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart' as crypto;
import 'package:http/http.dart' as http;

import '../config.dart';

/// Simple value object representing Google OAuth2 tokens.
class GoogleOAuthTokens {
  GoogleOAuthTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.expiry,
    required this.scope,
    required this.tokenType,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime expiry;
  final String scope;
  final String tokenType;

  bool get isExpired => DateTime.now().isAfter(expiry);

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'access_token': accessToken,
      'refresh_token': refreshToken,
      'expiry': expiry.toIso8601String(),
      'scope': scope,
      'token_type': tokenType,
    };
  }

  static GoogleOAuthTokens fromJson(Map<String, Object?> json) {
    return GoogleOAuthTokens(
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String,
      expiry: DateTime.parse(json['expiry'] as String),
      scope: json['scope'] as String? ?? '',
      tokenType: json['token_type'] as String? ?? 'Bearer',
    );
  }
}

/// Contract for obtaining an access token suitable for Google APIs.
abstract class GoogleOAuthTokenProvider {
  Future<String> getAccessToken();
}

/// http.Client wrapper that injects Authorization: Bearer tokens into
/// outgoing requests using a [GoogleOAuthTokenProvider].
class AuthHttpClient extends http.BaseClient {
  AuthHttpClient({
    required this.inner,
    required this.tokenProvider,
  });

  final http.Client inner;
  final GoogleOAuthTokenProvider tokenProvider;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final token = await tokenProvider.getAccessToken();
    request.headers['Authorization'] = 'Bearer $token';
    return inner.send(request);
  }
}

/// Implementation of the Google OAuth2 Authorization Code + PKCE flow.
///
/// This helper:
/// - Loads configuration from [AppConfig].
/// - Caches tokens on disk as JSON.
/// - Refreshes tokens automatically when expired.
/// - Performs an interactive browser-based login when no tokens exist.
class FileBackedGoogleOAuthTokenProvider implements GoogleOAuthTokenProvider {
  FileBackedGoogleOAuthTokenProvider({
    required this.config,
    http.Client? httpClient,
    Random? random,
  })  : _http = httpClient ?? http.Client(),
        _random = random ?? Random.secure();

  final AppConfig config;
  final http.Client _http;
  final Random _random;

  static const _authEndpoint =
      'https://accounts.google.com/o/oauth2/v2/auth';
  static const _tokenEndpoint =
      'https://oauth2.googleapis.com/token';

  GoogleOAuthTokens? _cachedTokens;

  @override
  Future<String> getAccessToken() async {
    final existing = await _loadTokens();
    if (existing != null && !existing.isExpired) {
      return existing.accessToken;
    }

    if (existing != null && existing.refreshToken.isNotEmpty) {
      final refreshed = await _refreshTokens(existing.refreshToken);
      await _saveTokens(refreshed);
      _cachedTokens = refreshed;
      return refreshed.accessToken;
    }

    final fresh = await _performInteractiveLogin();
    await _saveTokens(fresh);
    _cachedTokens = fresh;
    return fresh.accessToken;
  }

  Future<GoogleOAuthTokens?> _loadTokens() async {
    if (_cachedTokens != null) return _cachedTokens;

    final path = config.googleOAuthTokenStorePath;
    final file = File(path);
    if (!await file.exists()) {
      return null;
    }
    final contents = await file.readAsString();
    if (contents.trim().isEmpty) {
      return null;
    }

    final decoded =
        jsonDecode(contents) as Map<String, Object?>;
    return GoogleOAuthTokens.fromJson(decoded);
  }

  Future<void> _saveTokens(GoogleOAuthTokens tokens) async {
    final path = config.googleOAuthTokenStorePath;
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(tokens.toJson()),
    );
  }

  Future<GoogleOAuthTokens> _refreshTokens(
    String refreshToken,
  ) async {
    final clientId = config.googleClientId;
    final clientSecret = config.googleClientSecret;
    if (clientId == null || clientId.isEmpty) {
      throw Exception(
        'GOOGLE_CLIENT_ID is not configured; cannot refresh OAuth tokens.',
      );
    }

    final body = <String, String>{
      'client_id': clientId,
      'grant_type': 'refresh_token',
      'refresh_token': refreshToken,
    };
    if (clientSecret != null && clientSecret.isNotEmpty) {
      body['client_secret'] = clientSecret;
    }

    final response = await _http.post(
      Uri.parse(_tokenEndpoint),
      headers: <String, String>{
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: body,
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to refresh Google OAuth2 tokens '
        '(status ${response.statusCode}): ${response.body}',
      );
    }

    final data =
        jsonDecode(response.body) as Map<String, Object?>;
    final expiresIn = data['expires_in'] as num? ?? 3600;
    final now = DateTime.now().toUtc();

    return GoogleOAuthTokens(
      accessToken: data['access_token'] as String,
      refreshToken: refreshToken,
      expiry: now.add(Duration(seconds: expiresIn.toInt())),
      scope: data['scope'] as String? ??
          config.googleOAuthScopes.join(' '),
      tokenType: data['token_type'] as String? ?? 'Bearer',
    );
  }

  Future<GoogleOAuthTokens> _performInteractiveLogin() async {
    final clientId = config.googleClientId;
    final redirectUri = config.googleRedirectUri;
    final clientSecret = config.googleClientSecret;
    if (clientId == null ||
        clientId.isEmpty ||
        redirectUri == null ||
        redirectUri.isEmpty) {
      throw Exception(
        'GOOGLE_CLIENT_ID and GOOGLE_REDIRECT_URI must be set to perform OAuth login.',
      );
    }

    final verifier = _generateCodeVerifier();
    final challenge = _generateCodeChallenge(verifier);
    final state = _generateRandomString(32);

    final scopes = config.googleOAuthScopes.join(' ');

    final authUrl = Uri.parse(_authEndpoint).replace(
      queryParameters: <String, String>{
        'response_type': 'code',
        'client_id': clientId,
        'redirect_uri': redirectUri,
        'scope': scopes,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        'access_type': 'offline',
        'prompt': 'consent',
        'state': state,
      },
    );

    stdout.writeln(
      'Open the following URL in your browser to authorize access:',
    );
    stdout.writeln(authUrl.toString());
    stdout.writeln('');
    stdout.writeln(
      'After approving, paste the full redirected URL here and press Enter:',
    );

    final redirectedUrl = stdin.readLineSync();
    if (redirectedUrl == null || redirectedUrl.isEmpty) {
      throw Exception('No redirect URL provided; cannot complete OAuth login.');
    }

    final uri = Uri.parse(redirectedUrl.trim());
    final returnedState = uri.queryParameters['state'];
    if (returnedState != state) {
      throw Exception('State mismatch during OAuth login.');
    }
    final code = uri.queryParameters['code'];
    if (code == null || code.isEmpty) {
      throw Exception('No authorization code found in redirect URL.');
    }

    final body = <String, String>{
      'grant_type': 'authorization_code',
      'code': code,
      'redirect_uri': redirectUri,
      'client_id': clientId,
      'code_verifier': verifier,
    };
    if (clientSecret != null && clientSecret.isNotEmpty) {
      body['client_secret'] = clientSecret;
    }

    final tokenResponse = await _http.post(
      Uri.parse(_tokenEndpoint),
      headers: <String, String>{
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: body,
    );

    if (tokenResponse.statusCode != 200) {
      throw Exception(
        'Failed to exchange authorization code for tokens '
        '(status ${tokenResponse.statusCode}): ${tokenResponse.body}',
      );
    }

    final data =
        jsonDecode(tokenResponse.body) as Map<String, Object?>;
    final expiresIn = data['expires_in'] as num? ?? 3600;
    final now = DateTime.now().toUtc();

    return GoogleOAuthTokens(
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String? ?? '',
      expiry: now.add(Duration(seconds: expiresIn.toInt())),
      scope: data['scope'] as String? ?? scopes,
      tokenType: data['token_type'] as String? ?? 'Bearer',
    );
  }

  String _generateCodeVerifier() {
    // 43–128 characters, allowed characters are A-Z / a-z / 0-9 / "-" / "." / "_" / "~".
    const charset =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final length = 64;
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(charset[_random.nextInt(charset.length)]);
    }
    return buffer.toString();
  }

  String _generateRandomString(int length) {
    const charset =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(charset[_random.nextInt(charset.length)]);
    }
    return buffer.toString();
  }

  String _generateCodeChallenge(String verifier) {
    // SHA-256 + base64url-encoding without padding.
    final bytes = utf8.encode(verifier);
    final digest = _sha256(bytes);
    return _base64UrlEncodeNoPadding(digest);
  }

  List<int> _sha256(List<int> data) {
    final digest = crypto.sha256.convert(data);
    return digest.bytes;
  }

  String _base64UrlEncodeNoPadding(List<int> bytes) {
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}

