import 'dart:convert';

import 'package:web/web.dart' as web;

import 'app_state.dart';

const _key = 'patch75.state';

AppState loadBrowserState() {
  final saved = web.window.localStorage.getItem(_key);
  if (saved == null) return const AppState();
  return AppState.fromJson(jsonDecode(saved) as Map<String, Object?>);
}

Future<void> saveBrowserState(AppState state) async {
  web.window.localStorage.setItem(_key, jsonEncode(state.toJson()));
}
