import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path_provider/path_provider.dart';


class IntroPreferences {
  final File? _marker;
  bool _seen;

  IntroPreferences._(this._marker, this._seen);


  IntroPreferences.inMemory({bool hasSeenIntro = false})
    : this._(null, hasSeenIntro);

  bool get hasSeenIntro => _seen;

  static Future<IntroPreferences> open() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      return await openAt(File('${directory.path}/house_duties_intro_seen'));
    } catch (error) {

      debugPrint('Could not open intro preferences: $error');
      return IntroPreferences.inMemory();
    }
  }

  static Future<IntroPreferences> openAt(File marker) async {
    try {
      final seen = await marker.exists();
      return IntroPreferences._(marker, seen);
    } catch (error) {
      debugPrint('Could not read intro preferences: $error');
      return IntroPreferences.inMemory();
    }
  }

  Future<void> markSeen() async {
    _seen = true;
    final marker = _marker;
    if (marker == null) return;
    try {
      if (!await marker.exists()) {
        await marker.writeAsString('seen\n', flush: true);
      }
    } catch (error) {

      debugPrint('Could not save intro preferences: $error');
    }
  }
}
