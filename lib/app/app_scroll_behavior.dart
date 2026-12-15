import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

/// Permette lo scorrimento tramite touch, trackpad, mouse e stylus.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}
