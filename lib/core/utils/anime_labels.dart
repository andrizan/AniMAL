String cleanAniListDescription(String desc) {
  return desc
      .replaceAll(RegExp(r'\[/?[a-zA-Z]+\](?!\(https?://)'), '')
      .replaceAll(RegExp('~!.*?!~'), '[Spoiler]')
      .replaceAll(RegExp(r'\b(?:img\d*|webm|youtube)\(https?://[^)\s]+\)'), '')
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</?(?:b|strong)>', caseSensitive: false), '**')
      .replaceAll(RegExp(r'</?(?:i|em)>', caseSensitive: false), '*')
      .replaceAllMapped(
        RegExp(r'^#{1,6}[ \t]+(.+?)[ \t]*#*[ \t]*$', multiLine: true),
        (m) => '**${m[1]}**',
      )
      .replaceAll(
        RegExp(r'^[ \t]*(?:-{3,}|\*{3,}|_{3,})[ \t]*$', multiLine: true),
        '',
      )
      .replaceAllMapped(
        RegExp(r'^([ \t]*)[-*+][ \t]+', multiLine: true),
        (m) => '${m[1]}\u2022 ',
      )
      .replaceAll('&#039;', "'")
      .replaceAll('&quot;', '"')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&');
}

class AnimeLabels {
  const AnimeLabels._();

  static String statusLabel(String? status, {bool compact = false}) =>
      switch (status) {
        'currently_airing' => compact ? 'AIRING' : 'Airing',
        'finished_airing' => compact ? 'FINISHED' : 'Finished',
        'not_yet_aired' => compact ? 'UPCOMING' : 'Upcoming',
        _ => status ?? '',
      };

  static String ratingLabel(String? rating, {bool compact = false}) =>
      switch (rating) {
        'g' => compact ? 'G' : 'G - All Ages',
        'pg' => compact ? 'PG' : 'PG - Children',
        'pg_13' => 'PG-13',
        'r' => compact ? 'R' : 'R - 17+',
        'r+' => compact ? 'R+' : 'R+ - Profanity',
        'rx' => compact ? 'Rx' : 'Rx - Hentai',
        _ => rating ?? '',
      };

  static String mediaTypeLabel(String? type, {bool compact = false}) =>
      switch (type) {
        'tv' => 'TV',
        'movie' => compact ? 'MOVIE' : 'Movie',
        'ova' => 'OVA',
        'ona' => 'ONA',
        'special' => compact ? 'SP' : 'Special',
        'music' => compact ? 'MV' : 'Music',
        'tv_special' => compact ? 'TV SP' : 'TV Special',
        'cm' => 'CM',
        'pv' => 'PV',
        _ => type ?? '',
      };

  static String sourceLabel(String? source) => switch (source) {
    'original' => 'Original',
    'manga' => 'Manga',
    'light_novel' => 'Light Novel',
    'visual_novel' => 'Visual Novel',
    'video_game' => 'Video Game',
    'other' => 'Other',
    'novel' => 'Novel',
    'doujinshi' => 'Doujinshi',
    'anime' => 'Anime',
    'web_manga' => 'Web Manga',
    'web_novel' => 'Web Novel',
    'game' => 'Game',
    'comic' => 'Comic',
    'multimedia_project' => 'Multimedia Project',
    'picture_book' => 'Picture Book',
    _ => source ?? '',
  };

  static String seasonLabel(String? season) => switch (season) {
    'winter' => 'Winter',
    'spring' => 'Spring',
    'summer' => 'Summer',
    'fall' => 'Fall',
    _ => season ?? '',
  };

  static String durationLabel(int? seconds) {
    if (seconds == null || seconds <= 0) return '';
    final minutes = seconds ~/ 60;
    if (minutes < 60) return '${minutes}m';
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    if (remaining == 0) return '${hours}h';
    return '${hours}h ${remaining}m';
  }
}
