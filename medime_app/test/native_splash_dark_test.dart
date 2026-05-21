@Tags(['splash'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards that the dark-mode native splash variants exist on disk.
///
/// flutter_native_splash generates Android `drawable-night*` directories and
/// `values-night*` styles when `color_dark` / `image_dark` are present in
/// pubspec.yaml. If someone removes those keys, this test fails — preventing
/// the regression where dark-mode users saw a teal #00C9A7 flash on cold start.
void main() {
  group('flutter_native_splash dark variants', () {
    test('pubspec declares color_dark and image_dark', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('color_dark: "#07090C"'),
          reason: 'dark splash background color must match AppTheme.canvasBlack');
      expect(pubspec, contains('image_dark: assets/images/app_logo_dark.png'),
          reason: 'dark splash logo asset must be declared');
    });

    test('dark logo asset exists at declared path', () {
      expect(File('assets/images/app_logo_dark.png').existsSync(), isTrue,
          reason: 'run `python gen_logo.py` to regenerate the dark logo');
    });

    test('Android drawable-night resources generated', () {
      final dirs = [
        'android/app/src/main/res/drawable-night',
        'android/app/src/main/res/drawable-night-v21',
        'android/app/src/main/res/drawable-night-hdpi',
        'android/app/src/main/res/drawable-night-xxxhdpi',
        'android/app/src/main/res/values-night',
        'android/app/src/main/res/values-night-v31',
      ];
      for (final d in dirs) {
        expect(Directory(d).existsSync(), isTrue,
            reason: 'missing $d — run `dart run flutter_native_splash:create`');
      }
    });

    test('Android 12 dark splash background uses canvasBlack', () {
      final styles = File('android/app/src/main/res/values-night-v31/styles.xml')
          .readAsStringSync();
      expect(styles, contains('windowSplashScreenBackground">#07090C'),
          reason: 'dark Android-12 splash bg must equal AppTheme.canvasBlack');
    });
  });
}
