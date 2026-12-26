import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'package:share_plus/share_plus.dart';
import '../models/item.dart';

/// Opens the share menu, to send the backup to Drive, mail or somewhere else
/// outside of this phone.
Future<void> shareBackup(String text) async {
  final name = 'evdenevar-yedek-${formatDate(DateTime.now())}.json';
  final file = XFile.fromData(utf8.encode(text), mimeType: 'application/json', name: name);
  await SharePlus.instance.share(ShareParams(files: [file], fileNameOverrides: [name]));
}

/// Null when the user picks nothing.
Future<String?> pickBackup() async {
  // No filter: files that came through a messenger often lose their type.
  final file = await openFile();
  return file == null ? null : utf8.decode(await file.readAsBytes());
}
