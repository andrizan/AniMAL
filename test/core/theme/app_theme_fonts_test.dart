import 'dart:io';

import 'package:animal/core/theme/app_text_styles.dart';
import 'package:animal/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

final Map<FontWeight, String> _weights = {
  FontWeight.w400: 'Regular',
  FontWeight.w500: 'Medium',
  FontWeight.w600: 'SemiBold',
  FontWeight.w700: 'Bold',
  FontWeight.w800: 'ExtraBold',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() => GoogleFonts.config.allowRuntimeFetching = true);

  test(
    'themes load every Plus Jakarta Sans weight from the bundled assets',
    () async {
      buildLightTheme();
      buildDarkTheme();
      for (final weight in _weights.keys) {
        GoogleFonts.plusJakartaSans(fontWeight: weight);
      }

      await expectLater(GoogleFonts.pendingFonts(), completes);
    },
  );

  test('all five weights ship with the app', () {
    for (final name in _weights.values) {
      final file = File('assets/google_fonts/PlusJakartaSans-$name.ttf');

      expect(file.existsSync(), isTrue, reason: 'PlusJakartaSans-$name.ttf');
      expect(file.readAsBytesSync().sublist(0, 4), [
        0x00,
        0x01,
        0x00,
        0x00,
      ], reason: '$name is a TrueType font');
    }
  });

  test('Figtree is retired and the licence is the Plus Jakarta Sans one', () {
    final files = Directory('assets/google_fonts')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last);

    expect(files.where((n) => n.contains('Figtree')), isEmpty);
    expect(
      File('assets/google_fonts/OFL.txt').readAsStringSync(),
      contains('Plus Jakarta Sans Project Authors'),
    );
  });

  test('the font folder is declared as an asset', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('- assets/google_fonts/'),
    );
  });

  test('every slot resolves to the family file of its own weight', () async {
    final text = AppTextStyles.build(buildLightTheme().colorScheme);

    for (final style in [
      text.headlineLarge,
      text.titleLarge,
      text.bodyLarge,
      text.labelLarge,
      text.labelSmall,
    ]) {
      final weight = style!.fontWeight!;

      expect(
        style.fontFamily,
        weight == FontWeight.w400
            ? 'PlusJakartaSans_regular'
            : 'PlusJakartaSans_${weight.value}',
        reason: '${style.fontSize}px',
      );
    }
    await expectLater(GoogleFonts.pendingFonts(), completes);
  });

  test('withWeight swaps the font file, copyWith would keep the old one', () {
    final base = AppTextStyles.build(buildLightTheme().colorScheme).titleLarge!;

    final lighter = AppTextStyles.withWeight(base, FontWeight.w400);

    expect(base.fontFamily, 'PlusJakartaSans_700');
    expect(lighter.fontFamily, 'PlusJakartaSans_regular');
    expect(lighter.fontWeight, FontWeight.w400);
    expect(lighter.fontSize, base.fontSize);
    expect(lighter.height, base.height);
    expect(
      base.copyWith(fontWeight: FontWeight.w400).fontFamily,
      base.fontFamily,
    );
  });
}
