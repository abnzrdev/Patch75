import 'package:flutter/material.dart';

import '../core/design/olt_design.dart';
import '../features/workspace/workspace_screen.dart';
import 'app_controller.dart';

class OfflineTrainerApp extends StatelessWidget {
  const OfflineTrainerApp({required this.controller, super.key});

  final AppController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Patch75',
      theme: buildOltTheme(),
      darkTheme: buildOltTheme(Brightness.dark),
      themeMode: ThemeMode.values.firstWhere(
        (mode) => mode.name == controller.state.settings['workspace.theme'],
        orElse: () => ThemeMode.system,
      ),
      home: WorkspaceScreen(controller: controller),
    ),
  );
}
