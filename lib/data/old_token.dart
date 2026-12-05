import 'dart:io';

/// Deletes the account token an earlier version kept; nothing reads it now.
///
/// A failure is ignored, so cleaning up never stops the app from opening.
Future<void> removeOldToken(Directory documents) async {
  try {
    final file = File('${documents.path}/cardtrader_token');
    if (await file.exists()) await file.delete();
  } on FileSystemException {
    // Tried again on the next start.
  }
}
