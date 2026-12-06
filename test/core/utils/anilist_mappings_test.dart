import 'package:animal/core/utils/anilist_mappings.dart';
import 'package:animal/data/models/anilist/anilist_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('animeFromSearchHit', () {
    test('speaks MAL: id, scale, status and type', () {
      final anime = animeFromSearchHit(
        const AniListSearchHit(
          malId: 63337,
          title: 'FX Senshi Kurumi-chan',
          titleEnglish: 'FX Fighter Kurumi-chan',
          titleNative: 'FX戦士くるみちゃん',
          imageMedium: 'm.jpg',
          imageLarge: 'l.jpg',
          status: 'NOT_YET_RELEASED',
          episodes: 12,
          averageScore: 67,
          format: 'TV_SHORT',
        ),
      );

      expect(anime.id, 63337);
      expect(anime.title, 'FX Senshi Kurumi-chan');
      expect(anime.alternativeTitles?.en, 'FX Fighter Kurumi-chan');
      expect(anime.alternativeTitles?.ja, 'FX戦士くるみちゃん');
      expect(anime.mainPicture?.medium, 'm.jpg');
      expect(anime.mainPicture?.large, 'l.jpg');
      expect(anime.mean, 6.7);
      expect(anime.numEpisodes, 12);
      expect(anime.status, 'not_yet_aired');
      expect(anime.mediaType, 'tv');
      expect(anime.myListStatus, isNull);
      expect(anime.rank, isNull);
    });

    test('keeps what AniList does not know empty', () {
      final anime = animeFromSearchHit(
        const AniListSearchHit(malId: 1, title: 'Bare'),
      );

      expect(anime.mean, isNull);
      expect(anime.numEpisodes, isNull);
      expect(anime.status, isNull);
      expect(anime.mediaType, isNull);
    });
  });
}
