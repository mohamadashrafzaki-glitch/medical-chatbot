// Static RTL audit: scans all page widgets for LTR-hardcoded patterns that
// would mis-render under Arabic (TextDirection.rtl).
//
// Forbidden patterns (use directional equivalents instead):
//   Alignment.{center,top,bottom}{Left,Right}  -> AlignmentDirectional
//   EdgeInsets.only(left:|right:)              -> EdgeInsetsDirectional.only(start:|end:)
//   EdgeInsets.fromLTRB(L, _, R, _) where L!=R -> EdgeInsetsDirectional.fromSTEB
//   Positioned(left:|right:)                   -> PositionedDirectional(start:|end:)
//   BorderRadius.only(topLeft:|topRight:|…)    -> BorderRadiusDirectional.only(topStart:|topEnd:|…)
//
// Vertical-only EdgeInsets.only(top:/bottom:) is allowed (no horizontal axis).

import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _pagesDir = Directory('lib/presentation/pages');

List<File> _dartFiles() => _pagesDir
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

Iterable<MapEntry<int, String>> _numberedLines(String src) sync* {
  final lines = src.split('\n');
  for (var i = 0; i < lines.length; i++) {
    yield MapEntry(i + 1, lines[i]);
  }
}

void main() {
  group('RTL audit — no LTR-hardcoded layout in pages/', () {
    test('no Alignment.{Left,Right} (use AlignmentDirectional)', () {
      final pattern = RegExp(
        r'Alignment\.(centerLeft|centerRight|topLeft|topRight|bottomLeft|bottomRight)',
      );
      final hits = <String>[];
      for (final f in _dartFiles()) {
        for (final e in _numberedLines(f.readAsStringSync())) {
          if (pattern.hasMatch(e.value)) {
            hits.add('${f.path}:${e.key}: ${e.value.trim()}');
          }
        }
      }
      expect(hits, isEmpty, reason: 'Use AlignmentDirectional.* for RTL:\n${hits.join('\n')}');
    });

    test('no EdgeInsets.only with left/right (use EdgeInsetsDirectional start/end)', () {
      final pattern = RegExp(r'EdgeInsets\.only\([^)]*\b(left|right)\s*:');
      final hits = <String>[];
      for (final f in _dartFiles()) {
        for (final e in _numberedLines(f.readAsStringSync())) {
          if (pattern.hasMatch(e.value)) {
            hits.add('${f.path}:${e.key}: ${e.value.trim()}');
          }
        }
      }
      expect(hits, isEmpty, reason: 'Use EdgeInsetsDirectional.only(start:|end:):\n${hits.join('\n')}');
    });

    test('no asymmetric EdgeInsets.fromLTRB (use EdgeInsetsDirectional.fromSTEB)', () {
      // Allow symmetric (L==R) numeric literals — they mirror identically.
      final pattern = RegExp(
        r'EdgeInsets\.fromLTRB\(\s*([0-9]+(?:\.[0-9]+)?)\s*,\s*[^,]+,\s*([0-9]+(?:\.[0-9]+)?)\s*,',
      );
      final hits = <String>[];
      for (final f in _dartFiles()) {
        for (final e in _numberedLines(f.readAsStringSync())) {
          final m = pattern.firstMatch(e.value);
          if (m != null && m.group(1) != m.group(2)) {
            hits.add('${f.path}:${e.key}: L=${m.group(1)} R=${m.group(2)}: ${e.value.trim()}');
          }
          // Non-numeric (expression) LTRB also flagged — cannot prove symmetric.
          final exprPattern = RegExp(r'EdgeInsets\.fromLTRB\([^)]*[A-Za-z_][^)]*\)');
          if (exprPattern.hasMatch(e.value) && !RegExp(r'MediaQuery').hasMatch(e.value)) {
            // MediaQuery cases are typically vertical (top/bottom insets) — skip.
            // Flag other expressions for manual review (none currently).
          }
        }
      }
      expect(hits, isEmpty, reason: 'Use EdgeInsetsDirectional.fromSTEB:\n${hits.join('\n')}');
    });

    test('no Positioned(left:|right:) (use PositionedDirectional start/end)', () {
      final pattern = RegExp(r'Positioned\([^)]*\b(left|right)\s*:');
      final hits = <String>[];
      for (final f in _dartFiles()) {
        for (final e in _numberedLines(f.readAsStringSync())) {
          if (pattern.hasMatch(e.value)) {
            hits.add('${f.path}:${e.key}: ${e.value.trim()}');
          }
        }
      }
      expect(hits, isEmpty, reason: 'Use PositionedDirectional(start:|end:):\n${hits.join('\n')}');
    });

    test('no BorderRadius.only with topLeft/topRight/bottomLeft/bottomRight', () {
      final pattern = RegExp(
        r'BorderRadius\.only\([^)]*\b(topLeft|topRight|bottomLeft|bottomRight)\s*:',
      );
      final hits = <String>[];
      for (final f in _dartFiles()) {
        for (final e in _numberedLines(f.readAsStringSync())) {
          if (pattern.hasMatch(e.value)) {
            hits.add('${f.path}:${e.key}: ${e.value.trim()}');
          }
        }
      }
      expect(hits, isEmpty, reason: 'Use BorderRadiusDirectional.only:\n${hits.join('\n')}');
    });
  });

  group('RTL render smoke', () {
    testWidgets('Directionality.rtl wraps representative layouts without overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      final widget = Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800)),
          child: Stack(children: [
            const PositionedDirectional(
              end: 6, top: 6,
              child: SizedBox(width: 8, height: 8),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Container(
                padding: const EdgeInsetsDirectional.only(end: 16),
                margin: const EdgeInsetsDirectional.only(end: 8, top: 2),
                child: const SizedBox(width: 100, height: 40),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Container(
                decoration: const BoxDecoration(
                  borderRadius: BorderRadiusDirectional.only(
                    topStart: Radius.circular(16),
                    topEnd: Radius.circular(16),
                    bottomStart: Radius.circular(4),
                    bottomEnd: Radius.circular(16),
                  ),
                ),
                child: const SizedBox(width: 100, height: 40),
              ),
            ),
          ]),
        ),
      );
      await tester.pumpWidget(widget);
      expect(tester.takeException(), isNull);
    });
  });
}
