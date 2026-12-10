final _videoId = RegExp(r'^[A-Za-z0-9_-]{11}$');
const _songLinkHost = 'jam.blackpiratex.com';

bool isYouTubeVideoId(String id) => _videoId.hasMatch(id);

Uri? musiiSongLink(String? videoId) =>
    videoId != null && isYouTubeVideoId(videoId)
    ? Uri.https(_songLinkHost, '/song/$videoId')
    : null;

String? musiiSongVideoId(String input) {
  final uri = Uri.tryParse(input.trim());
  if (uri == null || uri.userInfo.isNotEmpty || uri.hasPort) return null;
  final segments = uri.pathSegments;
  final isAppLink =
      uri.scheme == 'https' &&
      uri.host == _songLinkHost &&
      segments.length == 2 &&
      segments.first == 'song';
  final isBrowserFallback =
      uri.scheme == 'musii' && uri.host == 'song' && segments.length == 1;
  if (!isAppLink && !isBrowserFallback) return null;
  final id = segments.last;
  return isYouTubeVideoId(id) ? id : null;
}

String? youtubeVideoIdFromLink(String input) {
  final sharedId = musiiSongVideoId(input);
  if (sharedId != null) return sharedId;
  final uri = Uri.tryParse(input.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.hasPort) {
    return null;
  }

  final segments = uri.pathSegments;
  String? id;
  switch (uri.host) {
    case 'youtu.be':
      if (segments.length == 1) id = segments.first;
    case 'music.youtube.com':
    case 'www.youtube.com':
    case 'm.youtube.com':
    case 'youtube.com':
      if (segments.length == 1 && segments.first == 'watch') {
        id = uri.queryParameters['v'];
      }
  }
  return id != null && isYouTubeVideoId(id) ? id : null;
}
