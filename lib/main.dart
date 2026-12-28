import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:gyra/shell/shell_chrome.dart';
import 'package:gyra/shell/gyra_app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Manifests also lock portrait. Do not block the first frame on the reply.
  unawaited(applyShellChrome());
  runApp(const GyraApp());
}
