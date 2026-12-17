import 'dart:developer' as developer;

import 'package:mamiro/core/storage_failure.dart';

void logUnexpected(
  String name,
  String operation,
  Object error,
  StackTrace stack,
) {
  // SQLite and platform exceptions may embed bound values or notification
  // contents. Keep the failure type and call site, never the raw message.
  developer.log(
    operation,
    name: name,
    error: error.runtimeType.toString(),
    stackTrace: stack,
  );
}

void logFailure(String name, StorageFailure failure) {
  developer.log(failure.code, name: name);
}

void Function(Object error, StackTrace stack) unexpectedLogger(
  String name,
  String operation,
) {
  return (error, stack) => logUnexpected(name, operation, error, stack);
}
