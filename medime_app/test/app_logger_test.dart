import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';
import 'package:medime_app/core/utils/app_logger.dart';

class _RecordingOutput extends LogOutput {
  final List<String> lines = [];

  @override
  void output(OutputEvent event) => lines.addAll(event.lines);
}

void main() {
  group('DevOnlyFilter', () {
    test('shouldLog returns kDebugMode value', () {
      final filter = DevOnlyFilter();
      final event = LogEvent(Level.debug, 'test message');
      expect(filter.shouldLog(event), equals(kDebugMode));
    });

    test('allows all levels in debug mode', () {
      final filter = DevOnlyFilter();
      for (final level in [Level.debug, Level.info, Level.warning, Level.error]) {
        final event = LogEvent(level, 'msg');
        expect(filter.shouldLog(event), equals(kDebugMode),
            reason: 'level $level should match kDebugMode');
      }
    });
  });

  group('log instance', () {
    test('debug calls do not throw', () {
      expect(() => log.d('debug'), returnsNormally);
      expect(() => log.i('info'), returnsNormally);
      expect(() => log.w('warning'), returnsNormally);
      expect(() => log.e('error', error: Exception('test')), returnsNormally);
    });

    test('outputs to sink in debug mode (kDebugMode=true in tests)', () {
      final output = _RecordingOutput();
      final testLog = Logger(
        filter: DevOnlyFilter(),
        printer: SimplePrinter(printTime: false),
        output: output,
      );
      testLog.w('test warning');
      // In test environment kDebugMode is true, so output is expected
      expect(output.lines, isNotEmpty);
    });

    test('silent when filter blocks', () {
      final output = _RecordingOutput();
      final testLog = Logger(
        filter: ProductionFilter()..level = Level.off,
        printer: SimplePrinter(printTime: false),
        output: output,
      );
      testLog.w('should be silent');
      expect(output.lines, isEmpty);
    });
  });
}
