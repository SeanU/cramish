import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../auth/google_oauth.dart';
import '../config.dart';
import 'models.dart';

class YouTubeClient {
  YouTubeClient({
    required this.config,
    GoogleOAuthTokenProvider? tokenProvider,
    http.Client? httpClient,
  }) : _http = httpClient ??
            (tokenProvider != null
                ? AuthHttpClient(
                    inner: http.Client(),
                    tokenProvider: tokenProvider,
                  )
                : http.Client());

  final AppConfig config;
  final http.Client _http;

  static const _baseUrl = 'www.googleapis.com';

  /// List available caption tracks for a video using the authenticated client.
  Future<List<Map<String, Object?>>> listCaptions(String videoId) async {
    final uri = Uri.https(
      _baseUrl,
      '/youtube/v3/captions',
      <String, String>{
        'part': 'snippet',
        'videoId': videoId,
      },
    );

    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      throw Exception(
        'YouTube API error ${response.statusCode} when listing captions: ${response.body}',
      );
    }

    final data =
        jsonDecode(response.body) as Map<String, Object?>;
    final items = data['items'] as List<dynamic>? ?? <dynamic>[];
    return items.cast<Map<String, Object?>>();
  }

  /// Download caption text for a specific caption track.
  ///
  /// Returns the raw caption text (e.g. WebVTT) if available.
  Future<String?> downloadCaptionText(String captionId) async {
    final uri = Uri.https(
      _baseUrl,
      '/youtube/v3/captions/$captionId',
      <String, String>{
        'tfmt': 'vtt',
        'alt': 'media',
      },
    );

    final response = await _http.get(uri);
    if (response.statusCode == 404) {
      return null;
    }
    if (response.statusCode != 200) {
      throw Exception(
        'YouTube API error ${response.statusCode} when downloading caption: ${response.body}',
      );
    }

    return response.body;
  }

  Future<Channel> getChannel(String input) async {
    // Assume input is a channel ID to start with.
    final uri = Uri.https(
      _baseUrl,
      '/youtube/v3/channels',
      <String, String>{
        'part': 'snippet,contentDetails',
        'id': input,
      },
    );

    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      throw Exception('YouTube API error ${response.statusCode}: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, Object?>;
    final items = data['items'] as List<dynamic>? ?? <dynamic>[];
    if (items.isEmpty) {
      throw Exception('Channel not found for input: $input');
    }

    final snippet = (items.first as Map<String, Object?>)['snippet'] as Map<String, Object?>;
    final id = (items.first as Map<String, Object?>)['id'] as String;

    return Channel(
      id: id,
      title: snippet['title'] as String? ?? '',
      description: snippet['description'] as String? ?? '',
      customUrl: snippet['customUrl'] as String?,
      publishedAt: snippet['publishedAt'] as String? ?? '',
    );
  }

  Stream<Video> listChannelVideos(String channelId) async* {
    // Fetch uploads playlist ID
    final uploadsPlaylistId = await _getUploadsPlaylistId(channelId);

    String? pageToken;
    do {
      final uri = Uri.https(
        _baseUrl,
        '/youtube/v3/playlistItems',
        <String, String>{
          'part': 'contentDetails',
          'playlistId': uploadsPlaylistId,
          'maxResults': '50',
          'pageToken': pageToken ?? '',
        }..removeWhere((_, v) => v.isEmpty),
      );

      final response = await _http.get(uri);
      if (response.statusCode != 200) {
        throw Exception('YouTube API error ${response.statusCode}: ${response.body}');
      }

      final data = jsonDecode(response.body) as Map<String, Object?>;
      final items = data['items'] as List<dynamic>? ?? <dynamic>[];
      pageToken = data['nextPageToken'] as String?;

      final videoIds = <String>[];
      for (final raw in items) {
        final contentDetails = (raw as Map<String, Object?>)['contentDetails'] as Map<String, Object?>;
        final videoId = contentDetails['videoId'] as String?;
        if (videoId != null) {
          videoIds.add(videoId);
        }
      }

      if (videoIds.isEmpty) continue;

      final videos = await _getVideos(channelId, videoIds);
      for (final video in videos) {
        yield video;
      }
    } while (pageToken != null && pageToken.isNotEmpty);
  }

  Future<String> _getUploadsPlaylistId(String channelId) async {
    final uri = Uri.https(
      _baseUrl,
      '/youtube/v3/channels',
      <String, String>{
        'part': 'contentDetails',
        'id': channelId,
      },
    );

    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      throw Exception('YouTube API error ${response.statusCode}: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, Object?>;
    final items = data['items'] as List<dynamic>? ?? <dynamic>[];
    if (items.isEmpty) {
      throw Exception('No contentDetails found for channel: $channelId');
    }

    final contentDetails =
        (items.first as Map<String, Object?>)['contentDetails'] as Map<String, Object?>;
    final relatedPlaylists = contentDetails['relatedPlaylists'] as Map<String, Object?>;
    final uploads = relatedPlaylists['uploads'] as String?;
    if (uploads == null) {
      throw Exception('Uploads playlist not found for channel: $channelId');
    }
    return uploads;
  }

  Future<List<Video>> _getVideos(String channelId, List<String> videoIds) async {
    final uri = Uri.https(
      _baseUrl,
      '/youtube/v3/videos',
      <String, String>{
        'part': 'snippet,contentDetails,statistics',
        'id': videoIds.join(','),
      },
    );

    final response = await _http.get(uri);
    if (response.statusCode != 200) {
      throw Exception('YouTube API error ${response.statusCode}: ${response.body}');
    }

    final data = jsonDecode(response.body) as Map<String, Object?>;
    final items = data['items'] as List<dynamic>? ?? <dynamic>[];

    return items.map((raw) {
      final map = raw as Map<String, Object?>;
      final snippet = map['snippet'] as Map<String, Object?>;
      final contentDetails = map['contentDetails'] as Map<String, Object?>;
      final statistics = map['statistics'] as Map<String, Object?>?;

      final thumbnailsJson = jsonEncode(snippet['thumbnails']);

      return Video(
        id: map['id'] as String,
        channelId: snippet['channelId'] as String? ?? channelId,
        title: snippet['title'] as String? ?? '',
        description: snippet['description'] as String? ?? '',
        publishedAt: snippet['publishedAt'] as String? ?? '',
        durationSeconds: _parseDuration(contentDetails['duration'] as String?),
        viewCount: _parseInt(statistics?['viewCount']),
        likeCount: _parseInt(statistics?['likeCount']),
        commentCount: _parseInt(statistics?['commentCount']),
        thumbnailsJson: thumbnailsJson,
      );
    }).toList();
  }

  int? _parseDuration(String? iso8601) {
    if (iso8601 == null || iso8601.isEmpty) return null;
    // Simple ISO8601 duration parser sufficient for YouTube durations.
    final regex = RegExp(r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$');
    final match = regex.firstMatch(iso8601);
    if (match == null) return null;
    final hours = int.tryParse(match.group(1) ?? '0') ?? 0;
    final minutes = int.tryParse(match.group(2) ?? '0') ?? 0;
    final seconds = int.tryParse(match.group(3) ?? '0') ?? 0;
    return hours * 3600 + minutes * 60 + seconds;
  }

  int? _parseInt(Object? value) {
    if (value == null) return null;
    return int.tryParse(value.toString());
  }
}

