import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/session.dart';
import 'data/db.dart';
import 'data/repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await openDatabase();
  final controller = AppController(Repo(db));
  runApp(
    ProviderScope(
      overrides: [controllerProvider.overrideWithValue(controller)],
      child: const HeliumApp(),
    ),
  );
  await controller.init();
}
