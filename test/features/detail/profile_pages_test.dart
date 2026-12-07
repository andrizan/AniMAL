import 'dart:async';

import 'package:animal/core/notification/anime_notification_service.dart';
import 'package:animal/core/providers.dart';
import 'package:animal/data/models/anilist/anilist_models.dart';
import 'package:animal/data/models/anime.dart';
import 'package:animal/features/detail/presentation/screens/character_staff_page.dart';
import 'package:animal/features/detail/presentation/screens/studio_page.dart';
import 'package:animal/shared/providers/anilist_providers.dart';
import 'package:animal/shared/providers/anime_providers.dart';
import 'package:animal/shared/widgets/anime_card.dart';
import 'package:animal/shared/widgets/full_screen_image.dart';
import 'package:animal/shared/widgets/info_chip.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/theme_fonts.dart';

class _Notifications extends Fake implements AnimeNotificationService {
  @override
  bool get permissionGranted => true;

  @override
  Set<int> get notificationIds => const {};
}

Future<void> _open(
  WidgetTester tester,
  Widget page,
  List<Override> overrides,
) async {
  await tester.pumpWidget(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        notificationServiceProvider.overrideWithValue(_Notifications()),
        ...overrides,
      ],
      child: MaterialApp(home: page),
    ),
  );
  await tester.pumpAndSettle();
}

AniListMediaAppearance _media(
  int id, {
  int? malId,
  String type = 'ANIME',
  String? english,
  String? role,
}) => AniListMediaAppearance(
  anilistId: id,
  malId: malId,
  title: 'Title $id',
  titleEnglish: english,
  type: type,
  role: role,
);

void main() {
  setUpAll(loadThemeFonts);
  tearDownAll(restoreFontFetching);

  group('CharacterProfilePage', () {
    List<Override> character(
      FutureOr<AniListCharacterDetail> Function() make,
    ) => [
      anilistCharacterDetailProvider(7)
          .overrideWith((ref) async => await make()),
    ];

    const edward = AniListCharacterDetail(
      id: 7,
      name: 'Edward Elric',
      nativeName: 'エドワード・エルリック',
      description: 'A [b]state alchemist[/b] with ~!a secret!~. Tom &amp; Jerry<br>Line two',
      gender: 'Male',
      age: '16',
      birthMonth: 12,
      birthDay: 3,
      birthYear: 1899,
    );

    testWidgets('shows the loading spinner first', (tester) async {
      final gate = Completer<AniListCharacterDetail>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            anilistCharacterDetailProvider(7)
                .overrideWith((ref) => gate.future),
          ],
          child: const MaterialApp(home: CharacterProfilePage(characterId: 7)),
        ),
      );
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      gate.complete(edward);
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('shows the error and retries', (tester) async {
      var fail = true;
      await _open(
        tester,
        const CharacterProfilePage(characterId: 7),
        character(() {
          if (fail) throw Exception('offline');
          return edward;
        }),
      );
      expect(find.text('Failed to load character'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Failed to load character'), findsNothing);
      expect(find.text('Edward Elric'), findsWidgets);
    });

    testWidgets('draws markdown in the description instead of showing it', (
      tester,
    ) async {
      await _open(
        tester,
        const CharacterProfilePage(characterId: 7),
        character(
          () => const AniListCharacterDetail(
            id: 7,
            name: 'Edward Elric',
            description:
                '__Height:__ 164 cm\n__Alias:__ **Fullmetal**\n- Quick\n* Loud '
                'and [Al](https://anilist.co/character/8/Al)',
          ),
        ),
      );

      expect(
        find.text(
          'Height: 164 cm\nAlias: Fullmetal\n\u2022 Quick\n\u2022 Loud and Al',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('__'), findsNothing);
      expect(find.textContaining('**'), findsNothing);
    });

    testWidgets('shows names, chips and the cleaned description', (
      tester,
    ) async {
      await _open(
        tester,
        const CharacterProfilePage(characterId: 7),
        character(() => edward),
      );

      expect(find.text('Edward Elric'), findsWidgets);
      expect(find.text('エドワード・エルリック'), findsOneWidget);
      expect(find.text('Male'), findsOneWidget);
      expect(find.text('Age: 16'), findsOneWidget);
      expect(find.text('12/3/1899'), findsOneWidget);
      expect(find.text('About'), findsOneWidget);
      expect(
        find.text('A state alchemist with [Spoiler]. Tom & Jerry\nLine two'),
        findsOneWidget,
      );
    });

    testWidgets('leaves out everything that is unknown', (tester) async {
      await _open(
        tester,
        const CharacterProfilePage(characterId: 7),
        character(() => const AniListCharacterDetail(id: 7, name: 'Mystery')),
      );

      expect(find.text('About'), findsNothing);
      expect(find.text('Appears In'), findsNothing);
      expect(find.byType(InfoChip), findsNothing);
    });

    testWidgets('formats a partial birthday', (tester) async {
      await _open(
        tester,
        const CharacterProfilePage(characterId: 7),
        character(
          () => const AniListCharacterDetail(
            id: 7,
            name: 'X',
            birthMonth: 5,
            birthDay: 9,
          ),
        ),
      );

      expect(find.text('5/9'), findsOneWidget);
    });

    testWidgets(
      'lists MAL anime as cards and other media as unsupported tiles',
      (tester) async {
        // The list is lazy, so give it room to build all three cards.
        tester.view.physicalSize = const Size(1080, 6000);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await _open(tester, const CharacterProfilePage(characterId: 7), [
          ...character(
            () => AniListCharacterDetail(
              id: 7,
              name: 'X',
              mediaAppearances: [
                _media(1, malId: 5114),
                _media(2, malId: 777, type: 'MANGA', english: 'Manga Work'),
                _media(3),
              ],
            ),
          ),
          cachedAnimeProvider(5114).overrideWith(
            (ref) async => const Anime(id: 5114, title: 'FMA Brotherhood'),
          ),
        ]);

        expect(find.text('Appears In'), findsOneWidget);
        expect(find.text('3 titles'), findsOneWidget);
        expect(find.text('FMA Brotherhood'), findsOneWidget);
        expect(find.text('Manga Work'), findsOneWidget);
        expect(find.text('Title 3'), findsOneWidget);
        expect(find.byType(AnimeCard), findsNWidgets(3));
        expect(find.text('Manga is not supported in this app'), findsOneWidget);
        expect(find.text('Not available on MyAnimeList'), findsOneWidget);

        await tester.ensureVisible(find.text('Manga Work'));
        await tester.tap(find.text('Manga Work'));
        await tester.pump();
        expect(
          find.text('This app does not support this media type'),
          findsOneWidget,
        );
      },
    );
  });

  group('StaffProfilePage', () {
    List<Override> staff(AniListStaffDetail Function() make) => [
      anilistStaffDetailProvider(8).overrideWith((ref) async => make()),
    ];

    testWidgets('shows the error and retries', (tester) async {
      var fail = true;
      await _open(
        tester,
        const StaffProfilePage(staffId: 8),
        staff(() {
          if (fail) throw Exception('offline');
          return const AniListStaffDetail(id: 8, name: 'Hiromu Arakawa');
        }),
      );
      expect(find.text('Failed to load staff info'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Hiromu Arakawa'), findsWidgets);
    });

    testWidgets('shows occupations, gender, age, hometown and description', (
      tester,
    ) async {
      await _open(
        tester,
        const StaffProfilePage(staffId: 8),
        staff(
          () => const AniListStaffDetail(
            id: 8,
            name: 'Hiromu Arakawa',
            nativeName: '荒川弘',
            gender: 'Female',
            age: 52,
            homeTown: 'Hokkaido',
            occupations: ['Mangaka', 'Novelist'],
            description: 'Wrote ~!the twist!~',
          ),
        ),
      );

      for (final label in [
        'Mangaka',
        'Novelist',
        'Female',
        'Age: 52',
        'Hokkaido',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('荒川弘'), findsOneWidget);
      expect(find.text('Wrote [Spoiler]'), findsOneWidget);
    });

    testWidgets('lists works', (tester) async {
      await _open(tester, const StaffProfilePage(staffId: 8), [
        ...staff(
          () => AniListStaffDetail(
            id: 8,
            name: 'X',
            mediaWorks: [_media(1, malId: 5114, role: 'Original Creator')],
          ),
        ),
        cachedAnimeProvider(5114).overrideWith(
          (ref) async => const Anime(id: 5114, title: 'FMA Brotherhood'),
        ),
      ]);

      expect(find.text('Works'), findsOneWidget);
      expect(find.text('FMA Brotherhood'), findsOneWidget);
    });
  });

  group('StudioProfilePage', () {
    List<Override> studio(AniListStudioDetail Function() make) => [
      anilistStudioDetailProvider(9).overrideWith((ref) async => make()),
    ];

    testWidgets('shows the error and retries', (tester) async {
      var fail = true;
      await _open(
        tester,
        const StudioProfilePage(studioId: 9),
        studio(() {
          if (fail) throw Exception('offline');
          return const AniListStudioDetail(id: 9, name: 'Bones');
        }),
      );
      expect(find.text('Failed to load studio info'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Bones'), findsWidgets);
    });

    testWidgets('shows the studio chips', (tester) async {
      await _open(
        tester,
        const StudioProfilePage(studioId: 9),
        studio(
          () => const AniListStudioDetail(
            id: 9,
            name: 'Bones',
            isAnimationStudio: true,
            favourites: 1234,
          ),
        ),
      );

      expect(find.text('Animation Studio'), findsOneWidget);
      expect(find.text('1234 favourites'), findsOneWidget);
    });

    testWidgets('a non-animation studio without favourites has no chips', (
      tester,
    ) async {
      await _open(
        tester,
        const StudioProfilePage(studioId: 9),
        studio(() => const AniListStudioDetail(id: 9, name: 'Publisher')),
      );

      expect(find.byType(InfoChip), findsNothing);
    });

    testWidgets('lists only works that have a MAL id', (tester) async {
      await _open(tester, const StudioProfilePage(studioId: 9), [
        ...studio(
          () => AniListStudioDetail(
            id: 9,
            name: 'Bones',
            mediaWorks: [_media(1, malId: 5114), _media(2)],
          ),
        ),
        cachedAnimeProvider(5114).overrideWith(
          (ref) async => const Anime(id: 5114, title: 'FMA Brotherhood'),
        ),
      ]);

      expect(find.text('Works'), findsOneWidget);
      expect(find.byType(AnimeCard), findsOneWidget);
      expect(find.text('Title 2'), findsNothing);
    });

    testWidgets('has no Works section when nothing has a MAL id', (
      tester,
    ) async {
      await _open(
        tester,
        const StudioProfilePage(studioId: 9),
        studio(
          () => AniListStudioDetail(
            id: 9,
            name: 'Bones',
            mediaWorks: [_media(2)],
          ),
        ),
      );

      expect(find.text('Works'), findsNothing);
    });
  });

  group('portraits', () {
    Future<void> tapPortrait(WidgetTester tester) async {
      await tester.tapAt(const Offset(200, 150));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    Override character(String? url) => anilistCharacterDetailProvider(7)
        .overrideWith(
          (ref) async =>
              AniListCharacterDetail(id: 7, name: 'Edward', imageUrl: url),
        );

    Override staff(String? url) => anilistStaffDetailProvider(8).overrideWith(
      (ref) async => AniListStaffDetail(id: 8, name: 'Hiromu', imageUrl: url),
    );

    testWidgets('tapping a character portrait opens it full screen', (
      tester,
    ) async {
      await _open(tester, const CharacterProfilePage(characterId: 7), [
        character('https://img.test/big.jpg'),
      ]);

      await tapPortrait(tester);

      final viewer = tester.widget<FullScreenImageViewer>(
        find.byType(FullScreenImageViewer),
      );
      expect(viewer.imageUrl, 'https://img.test/big.jpg');
      expect(viewer.heroTag, 'character');
      expect(viewer.caption, 'Edward');
    });

    testWidgets('a character without a portrait opens nothing', (tester) async {
      await _open(tester, const CharacterProfilePage(characterId: 7), [
        character(null),
      ]);

      await tapPortrait(tester);

      expect(find.byType(FullScreenImageViewer), findsNothing);
    });

    testWidgets('tapping a staff portrait opens it full screen', (
      tester,
    ) async {
      await _open(tester, const StaffProfilePage(staffId: 8), [
        staff('https://img.test/staff.jpg'),
      ]);

      await tapPortrait(tester);

      final viewer = tester.widget<FullScreenImageViewer>(
        find.byType(FullScreenImageViewer),
      );
      expect(viewer.imageUrl, 'https://img.test/staff.jpg');
      expect(viewer.heroTag, 'staff');
      expect(viewer.caption, 'Hiromu');
    });

    testWidgets('a staff member without a portrait opens nothing', (
      tester,
    ) async {
      await _open(tester, const StaffProfilePage(staffId: 8), [staff(null)]);

      await tapPortrait(tester);

      expect(find.byType(FullScreenImageViewer), findsNothing);
    });
  });
}
