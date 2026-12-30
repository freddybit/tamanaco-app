import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanaco_app/core/theme/theme_controller.dart';

void main() {
  test('defaults to ThemeMode.light when no preference is stored', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final controller = ThemeController();

    await controller.load();

    expect(controller.themeMode, ThemeMode.light);
  });

  test('persists and restores dark and system theme modes', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final controller = ThemeController();

    await controller.setThemeMode(ThemeMode.dark);
    expect(controller.themeMode, ThemeMode.dark);

    final reloaded = ThemeController();
    await reloaded.load();
    expect(reloaded.themeMode, ThemeMode.dark);

    await reloaded.setThemeMode(ThemeMode.system);
    final reloadedSystem = ThemeController();
    await reloadedSystem.load();
    expect(reloadedSystem.themeMode, ThemeMode.system);
  });
}
