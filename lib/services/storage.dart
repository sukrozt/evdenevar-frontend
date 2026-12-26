import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Keeps one text.
abstract class Storage {
  /// Null when nothing has been written yet.
  Future<String?> read();
  Future<void> write(String text);
}

class FileStorage implements Storage {
  /// [directory] is only given by tests.
  FileStorage({this._directory});

  Directory? _directory;

  Future<File> _file(String name) async {
    final directory = _directory ??= await getApplicationDocumentsDirectory();
    return File('${directory.path}/$name');
  }

  @override
  Future<String?> read() async {
    final file = await _file('evdenevar.json');
    return await file.exists() ? file.readAsString() : null;
  }

  /// Written next to the old file and then moved over it, so that losing power
  /// half way never costs the old data.
  @override
  Future<void> write(String text) async {
    final draft = await _file('evdenevar.json.tmp');
    await draft.writeAsString(text, flush: true);
    await draft.rename((await _file('evdenevar.json')).path);
  }
}
