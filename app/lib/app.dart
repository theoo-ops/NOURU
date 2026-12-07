import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/constants.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'router/app_router.dart';

class NouruApp extends StatefulWidget {
  const NouruApp({super.key});

  @override
  State<NouruApp> createState() => _NouruAppState();
}

class _NouruAppState extends State<NouruApp> {
  // Created once so hot reload keeps the current route.
  late final GoRouter _router = createAppRouter(context.read<AuthProvider>());

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: '${AppStrings.appName} – ${AppStrings.fullName}',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: _router,
    );
  }
}
