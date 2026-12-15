import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path_provider/path_provider.dart';

class AppStorage {
  final File _file;
  final Map<String, dynamic> _data;

  AppStorage(this._file, this._data);

  // LAB 5: open the original local storage file.
  static Future<AppStorage> open() async {
    final folder = await getApplicationDocumentsDirectory();
    final file = File('${folder.path}/house_duties.json');
    debugPrint('Storage: ${file.path}');
    return load(file);
  }

  // Open a separate local storage file for each Firebase user.
  static Future<AppStorage> openForUser(String uid) async {
    final folder = await getApplicationDocumentsDirectory();

    final safeUid = base64Url.encode(utf8.encode(uid));

    final file = File(
      '${folder.path}/house_duties_$safeUid.json',
    );

    debugPrint('Storage: opened authenticated user storage');

    return load(file);
  }

  static Future<AppStorage> load(File file) async {
    if (!await file.exists()) return AppStorage(file, {});

    try {
      final text = await file.readAsString();
      final json = jsonDecode(text) as Map<String, dynamic>;
      return AppStorage(file, json);
    } catch (error) {
      debugPrint('Storage: could not read the file ($error)');
      return AppStorage(file, {});
    }
  }

  dynamic read(String key) => _data[key];

  Future<void> _writing = Future.value();

  Future<void> write(String key, Object value) {
    _data[key] = value;
    final text = jsonEncode(_data);

    _writing = _writing
        .then((_) => _file.writeAsString(text))
        .catchError((Object error) {
          debugPrint('Storage: could not write the file ($error)');
          return _file;
        });

    return _writing;
  }
}