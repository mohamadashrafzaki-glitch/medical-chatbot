import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

/// App-wide logger. Outputs only in debug builds (kDebugMode); silent in release.
final log = Logger(
  filter: DevOnlyFilter(),
  printer: SimplePrinter(printTime: false),
);

/// Passes log events only when [kDebugMode] is true.
class DevOnlyFilter extends LogFilter {
  @override
  bool shouldLog(LogEvent event) => kDebugMode;
}
