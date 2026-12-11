import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helium_mobile/app/app.dart';
import 'package:helium_mobile/app/session.dart';
import 'package:helium_mobile/data/db.dart';
import 'package:helium_mobile/data/repository.dart';

void main() {
  testWidgets('fresh install opens welcome/setup, not dashboard', (
    tester,
  ) async {
    final controller = AppController(Repo(HeliumDb.memory()));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [controllerProvider.overrideWithValue(controller)],
        child: const HeliumApp(),
      ),
    );
    await controller.init();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('welcome.new')), findsOneWidget);
    // Provided kit brand mark is used, not a drawn substitute.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName ==
                'assets/images/helium-mark.png',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('shell.home')), findsNothing);

    // The v3 welcome illustration pushes the buttons below the fold of
    // the 800x600 test surface.
    await tester.ensureVisible(find.byKey(const Key('welcome.new')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('welcome.new')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('business.name')), findsOneWidget);

    await controller.repo.db.close();
  });
}
