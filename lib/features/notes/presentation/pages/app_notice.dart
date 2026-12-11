import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

class AppNotice {
  const AppNotice(this.message, {this.isError = false, this.retry});

  final String message;
  final bool isError;

  /// Runs the failed action again. Null when there is nothing to re-run.
  final VoidCallback? retry;
}
