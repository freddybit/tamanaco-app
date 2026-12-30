import 'dart:async';

import 'package:tamanaco_app/core/theme/app_theme.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AppTheme.useGoogleFonts = false;
  await testMain();
}
