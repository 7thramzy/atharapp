import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<String> createTasmiRecordingPath() async {
  final directory = await getTemporaryDirectory();
  return '${directory.path}${Platform.pathSeparator}'
      'athaar-tasmi-${DateTime.now().microsecondsSinceEpoch}.wav';
}

Future<void> deleteTasmiRecording(String path) async {
  try {
    final file = File(path);
    if (await file.exists()) await file.delete();
  } catch (_) {
    // Best-effort cleanup of the temporary recording.
  }
}
