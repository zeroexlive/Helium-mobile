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
    expect(find.byKey(const Key('shell.home')), findsNothing);

    await tester.tap(find.byKey(const Key('welcome.new')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('business.name')), findsOneWidget);

    await controller.repo.db.close();
  });
}
