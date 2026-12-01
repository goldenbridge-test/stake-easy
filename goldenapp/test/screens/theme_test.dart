import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldenapp/app_theme.dart';
import 'package:goldenapp/features/profile/settings_screen.dart';
import 'package:goldenapp/features/profile/theme_screen.dart';
import 'package:goldenapp/shared/providers/theme_mode_provider.dart';

import '../fake_backend.dart';
import '../helpers.dart';

/// Application minimale branchée comme MyApp sur [themeModeProvider].
class _App extends ConsumerWidget {
  const _App();

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: ref.watch(themeModeProvider),
    home: const ThemeScreen(),
  );
}

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(ThemeScreen))).brightness;

void main() {
  setUpAll(disableFontFetching);

  testWidgets('Thème : sombre par défaut, puis clair et réglage de l\'appareil', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(const ProviderScope(child: _App()));
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.dark);

    await tester.tap(find.text('Clair'));
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.light);
    final palette = Theme.of(tester.element(find.byType(ThemeScreen))).extension<AppPalette>()!;
    expect(palette.bg, AppPalette.light.bg);

    await tester.tap(find.text('Réglage de l\'appareil'));
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.light);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.dark);
  });

  testWidgets('Paramètres : la ligne Thème ouvre le choix et affiche la valeur', (tester) async {
    await pumpWithBackend(tester, const SettingsScreen(), fullBackend());
    await settle(tester);
    expect(find.text('Sombre'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Thème'), 200);
    await tester.tap(find.text('Thème'));
    await tester.pumpAndSettle();
    expect(find.byType(ThemeScreen), findsOneWidget);
    await tester.tap(find.text('Clair'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Clair'), findsOneWidget);
  });
}
