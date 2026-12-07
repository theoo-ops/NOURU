import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'providers/daily_log_provider.dart';
import 'providers/food_filter_provider.dart';
import 'providers/goals_provider.dart';
import 'providers/hydration_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => DailyLogProvider()),
        ChangeNotifierProvider(create: (_) => HydrationProvider()),
        ChangeNotifierProvider(create: (_) => GoalsProvider()),
        ChangeNotifierProvider(create: (_) => FoodFilterProvider()),
      ],
      child: const NouruApp(),
    ),
  );
}
