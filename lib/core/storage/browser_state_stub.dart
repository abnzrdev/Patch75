import '../storage/app_state.dart';

AppState loadBrowserState() => const AppState();

Future<void> saveBrowserState(AppState state) =>
    throw UnsupportedError('Browser storage is unavailable.');
