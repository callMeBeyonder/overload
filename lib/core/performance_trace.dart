import 'dart:developer' as developer;

/// Adds a named async span to Flutter DevTools' timeline when profiling.
Future<T> traceAsync<T>(String name, Future<T> Function() operation) async {
  final task = developer.TimelineTask()..start(name);
  try {
    return await operation();
  } finally {
    task.finish();
  }
}
