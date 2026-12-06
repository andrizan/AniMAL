import 'package:animal/data/models/anilist/anilist_models.dart';
import 'package:animal/data/models/anime.dart';

/// MAL's `media_type` for an AniList media `format`, so AniList data can be
/// shown through the labels the app already has.
String? malMediaTypeOf(String? format) => switch (format) {
  null => null,
  'TV' || 'TV_SHORT' => 'tv',
  'MOVIE' => 'movie',
  'SPECIAL' => 'special',
  'OVA' => 'ova',
  'ONA' => 'ona',
  'MUSIC' => 'music',
  _ => format.toLowerCase(),
};

/// MAL's `status` for an AniList media `status`.
String? malStatusOf(String? status) => switch (status) {
  'RELEASING' => 'currently_airing',
  'FINISHED' || 'CANCELLED' => 'finished_airing',
  'NOT_YET_RELEASED' => 'not_yet_aired',
  _ => status,
};

/// AniList scores are out of 100; MAL's, and the app's, out of 10.
double? scoreOutOfTen(double? meanScore) =>
    meanScore == null ? null : meanScore / 10;

/// An [Anime] for an AniList search hit, for the anime MAL's own search
/// cannot find (queries of fewer than three letters).
/// It carries what AniList knows, in MAL's terms; the detail page loads the
/// rest from MAL.
Anime animeFromSearchHit(AniListSearchHit hit) => Anime(
  id: hit.malId,
  title: hit.title,
  mainPicture: MainPicture(medium: hit.imageMedium, large: hit.imageLarge),
  mean: scoreOutOfTen(hit.averageScore),
  numEpisodes: hit.episodes,
  status: malStatusOf(hit.status),
  mediaType: malMediaTypeOf(hit.format),
  startYear: hit.startYear,
  alternativeTitles: AlternativeTitles(
    en: hit.titleEnglish,
    ja: hit.titleNative,
  ),
);
