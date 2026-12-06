const _callbackPath = '/oauth/callback';

String? oauthCallbackLocation(Uri uri) {
  if (uri.scheme != 'animal' ||
      uri.host != 'oauth' ||
      uri.path != '/callback') {
    return null;
  }
  final code = uri.queryParameters['code'];
  final state = uri.queryParameters['state'];
  final params = <String, String>{
    if (code != null) 'code': code,
    if (state != null) 'state': state,
  };
  return Uri(
    path: _callbackPath,
    queryParameters: params.isEmpty ? null : params,
  ).toString();
}

const _malHosts = {'myanimelist.net', 'www.myanimelist.net'};

int? malAnimeId(Uri uri) {
  if ((uri.scheme != 'https' && uri.scheme != 'http') ||
      !_malHosts.contains(uri.host)) {
    return null;
  }
  final segments = uri.pathSegments;
  if (segments.length < 2 || segments[0] != 'anime') return null;
  final id = int.tryParse(segments[1]);
  return id != null && id > 0 ? id : null;
}

enum AniListLinkKind { anime, character, staff, studio }

const _aniListHosts = {'anilist.co', 'www.anilist.co'};

/// The AniList page a link points at: an anime, character, staff member or
/// studio, with its AniList id (not its MAL id). Null for any other link.
({AniListLinkKind kind, int id})? aniListLink(Uri uri) {
  if ((uri.scheme != 'https' && uri.scheme != 'http') ||
      !_aniListHosts.contains(uri.host)) {
    return null;
  }
  final segments = uri.pathSegments;
  if (segments.length < 2) return null;
  final kind = switch (segments[0]) {
    'anime' => AniListLinkKind.anime,
    'character' => AniListLinkKind.character,
    'staff' => AniListLinkKind.staff,
    'studio' => AniListLinkKind.studio,
    _ => null,
  };
  final id = int.tryParse(segments[1]);
  return kind == null || id == null || id <= 0 ? null : (kind: kind, id: id);
}
