import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/firebase_env.dart';
import 'providers/auth_provider.dart';
import 'providers/daily_log_provider.dart';
import 'providers/food_catalog_provider.dart';
import 'providers/food_filter_provider.dart';
import 'providers/goals_provider.dart';
import 'providers/hydration_provider.dart';
import 'providers/profile_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseEnv.initialize();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProxyProvider<AuthProvider, DailyLogProvider>(
          lazy: false,
          create: (_) => DailyLogProvider(useFirestore: true),
          update: (_, auth, provider) =>
              (provider ?? DailyLogProvider(useFirestore: true))
                ..syncUser(auth.uid),
        ),
        ChangeNotifierProxyProvider<AuthProvider, HydrationProvider>(
          lazy: false,
          create: (_) => HydrationProvider(useFirestore: true),
          update: (_, auth, provider) =>
              (provider ?? HydrationProvider(useFirestore: true))
                ..syncUser(auth.uid),
        ),
        ChangeNotifierProxyProvider<AuthProvider, GoalsProvider>(
          lazy: false,
          create: (_) => GoalsProvider(useFirestore: true),
          update: (_, auth, provider) =>
              (provider ?? GoalsProvider(useFirestore: true))
                ..syncUser(auth.uid),
        ),
        ChangeNotifierProxyProvider<AuthProvider, FoodCatalogProvider>(
          lazy: false,
          create: (_) => FoodCatalogProvider(useFirestore: true),
          update: (_, auth, provider) =>
              (provider ?? FoodCatalogProvider(useFirestore: true))
                ..syncUser(auth.uid),
        ),
        ChangeNotifierProxyProvider<AuthProvider, FoodFilterProvider>(
          lazy: false,
          create: (_) => FoodFilterProvider(),
          update: (_, auth, provider) =>
              (provider ?? FoodFilterProvider())..syncUser(auth.uid),
        ),
        ChangeNotifierProxyProvider<AuthProvider, ProfileProvider>(
          lazy: false,
          create: (_) => ProfileProvider(useFirestore: true),
          update: (_, auth, provider) =>
              (provider ?? ProfileProvider(useFirestore: true))
                ..syncUser(auth.uid),
        ),
      ],
      child: const NouruApp(),
    ),
  );
}
