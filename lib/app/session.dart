import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db.dart';
import '../data/repository.dart';
import 'theme.dart';

enum StartupState { loading, setup, login, accountSelect, ready, error }

/// Session + preferences controller. Startup state machine:
/// uninitialized -> setup; protected -> login; unprotected single
/// user -> ready; unprotected multi-user -> account selection;
/// corrupted/inaccessible -> error (never silently a fresh business).
class AppController extends ChangeNotifier {
  AppController(this.repo);

  Repo repo;
  StartupState state = StartupState.loading;
  String errorDetail = '';
  DbRow? business;
  DbRow? currentUser;
  List<DbRow> allUsers = const [];

  bool fa = true;
  ThemeMode themeMode = ThemeMode.system;
  int accentIndex = 0;
  bool jalali = true;
  bool toman = true;
  bool backupAuto = false;
  double fontScale = 1.0;
  int dataRevision = 0;

  Color get accent => accentChoices[accentIndex % accentChoices.length];
  bool get authenticated => state == StartupState.ready;

  Future<void> init() async {
    state = StartupState.loading;
    notifyListeners();
    try {
      final integrity = await repo.integrityCheck();
      if (integrity != 'ok') {
        state = StartupState.error;
        errorDetail = integrity;
        notifyListeners();
        return;
      }
      await loadPrefs();
      if (!await repo.isConfigured()) {
        state = StartupState.setup;
        notifyListeners();
        return;
      }
      business = await repo.business();
      allUsers = await repo.users();
      final protectedUsers = allUsers
          .where((u) => rs(u, 'protection') == 'password')
          .toList();
      if (protectedUsers.isNotEmpty) {
        state = StartupState.login;
      } else if (allUsers.length == 1) {
        currentUser = allUsers.first;
        repo.actor = rs(currentUser!, 'username');
        state = StartupState.ready;
      } else if (allUsers.isEmpty) {
        state = StartupState.error;
        errorDetail = 'no users';
      } else {
        state = StartupState.accountSelect;
      }
    } catch (e) {
      state = StartupState.error;
      errorDetail = '$e';
    }
    notifyListeners();
  }

  Future<void> loadPrefs() async {
    try {
      final s = await repo.settings();
      fa = (s['language'] ?? 'fa') != 'en';
      themeMode = switch (s['theme_mode']) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      accentIndex = int.tryParse(s['accent_index'] ?? '0') ?? 0;
      jalali = (s['calendar'] ?? 'jalali') != 'gregorian';
      toman = (s['display_unit'] ?? 'toman') != 'rial';
      backupAuto = s['backup_auto'] == '1';
      fontScale = double.tryParse(s['font_scale'] ?? '1') ?? 1.0;
    } catch (_) {
      // Fresh database without settings yet: defaults apply.
    }
  }

  Future<void> savePref(String key, String value) async {
    await repo.setSetting(key, value);
    await loadPrefs();
    notifyListeners();
  }

  void previewPrefs({
    bool? fa,
    ThemeMode? themeMode,
    int? accentIndex,
    double? fontScale,
  }) {
    if (fa != null) this.fa = fa;
    if (themeMode != null) this.themeMode = themeMode;
    if (accentIndex != null) this.accentIndex = accentIndex;
    if (fontScale != null) this.fontScale = fontScale;
    notifyListeners();
  }

  void signIn(DbRow user) {
    currentUser = user;
    repo.actor = rs(user, 'username');
    state = StartupState.ready;
    bump();
  }

  void signOut() {
    currentUser = null;
    repo.actor = '';
    final protectedUsers = allUsers
        .where((u) => rs(u, 'protection') == 'password')
        .toList();
    state = protectedUsers.isNotEmpty
        ? StartupState.login
        : StartupState.accountSelect;
    notifyListeners();
  }

  /// After setup/restore: re-run the startup state machine, but a
  /// just-created workspace enters with its setup session (per spec),
  /// while a restored protected workspace must log in.
  Future<void> afterSetup(DbRow user) async {
    business = await repo.business();
    allUsers = await repo.users();
    await loadPrefs();
    signIn(user);
  }

  void bump() {
    dataRevision++;
    notifyListeners();
  }
}

final controllerProvider = Provider<AppController>(
  (ref) => throw UnimplementedError('overridden in main'),
);
