import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'session.dart';
import 'theme.dart';

class HeliumApp extends ConsumerStatefulWidget {
  const HeliumApp({super.key});

  @override
  ConsumerState<HeliumApp> createState() => _HeliumAppState();
}

class _HeliumAppState extends ConsumerState<HeliumApp> {
  late final _router = buildRouter(ref.read(controllerProvider));

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(controllerProvider);
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => MaterialApp.router(
        title: 'Helium',
        debugShowCheckedModeBanner: false,
        theme: heliumTheme(dark: false, accent: app.accent),
        darkTheme: heliumTheme(dark: true, accent: app.accent),
        themeMode: app.themeMode,
        locale: app.fa ? const Locale('fa', 'IR') : const Locale('en', 'US'),
        supportedLocales: const [Locale('fa', 'IR'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        routerConfig: _router,
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(
                media.textScaler.scale(1) * app.fontScale,
              ),
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
      ),
    );
  }
}
