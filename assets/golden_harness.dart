// Reusable golden-test scaffold: renders every screen to a PNG you can open and review.
//
// Copy into test/, adjust the imports and the screen list. Run:
//   flutter test --update-goldens   # write PNGs to test/goldens/
//   flutter test                    # assert nothing moved
//
// Four details this gets right, each of which silently ruins goldens when missed:
//   1. Bundled fonts are registered — otherwise the test renderer substitutes a fallback
//      face and every measurement is wrong.
//   2. Two pumps. An AnimationController baselines on its FIRST tick, so a single long pump
//      leaves it at t=0: charts render empty, implicit animations never move.
//   3. A phone-sized surface. The default 800x600 window pushes below-the-fold content out
//      of a lazy list, so it never builds and never appears in the image.
//   4. Timers are drained. A pending Future.delayed at test end fails with "Pending timers".
//
// Never use pumpAndSettle on a screen with an infinite animation — it times out.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// import your app's theme + screens here.

/// Register the bundled typefaces with the test binding.
Future<void> loadAppFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();

  const families = <String, List<String>>{
    // 'Inter': ['assets/fonts/Inter-400.ttf', 'assets/fonts/Inter-700.ttf'],
  };

  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      loader.addFont(rootBundle.load(path));
    }
    await loader.load();
  }
}

void main() {
  setUpAll(loadAppFonts);

  Future<void> pumpScreen(WidgetTester tester, Widget screen, {ThemeData? theme}) async {
    final view = tester.view;
    // iPhone-class metrics; pick whatever the design was drawn for.
    view.physicalSize = const Size(1128, 2412);
    view.devicePixelRatio = 3;
    addTearDown(() {
      view.resetPhysicalSize();
      view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: screen,
      ),
    );

    await tester.pump(); // start tickers
    await tester.pump(const Duration(seconds: 3)); // advance past every reveal
  }

  testWidgets('01 home', (tester) async {
    await pumpScreen(tester, const Placeholder());
    await expectLater(find.byType(Placeholder), matchesGoldenFile('goldens/01_home.png'));
  });

  // Interaction states are worth a golden too — that is where colour bugs hide.
  testWidgets('01b home, pressed state', (tester) async {
    await pumpScreen(tester, const Placeholder());
    await tester.tap(find.text('Some option'));
    await tester.pump(); // kick the implicit colour animations
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(Placeholder), matchesGoldenFile('goldens/01b_home_pressed.png'));
    await tester.pump(const Duration(seconds: 2)); // drain any hold timer
  });

  // Render the same screen in an outlier preset: token bugs are invisible in the default
  // theme and obvious in a light or high-chroma one.
  testWidgets('01 home, light preset', (tester) async {
    await pumpScreen(tester, const Placeholder() /*, theme: buildTheme(light) */);
    await expectLater(find.byType(Placeholder), matchesGoldenFile('goldens/01_home_light.png'));
  });
}
