import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/meal_entry.dart';
import '../providers/auth_provider.dart';
import '../screens/edit_profile_screen.dart';
import '../screens/food_database_screen.dart';
import '../screens/food_details_screen.dart';
import '../screens/food_log_screen.dart';
import '../screens/help_screen.dart';
import '../screens/insights_screen.dart';
import '../screens/login_screen.dart';
import '../screens/nutritional_goals_screen.dart';
import '../screens/privacy_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/splash_screen.dart';
import '../screens/today_screen.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/buttons.dart';
import '../widgets/empty_state.dart';

/// Route paths in one place.
abstract final class AppRoutes {
  static const String splash = '/';
  static const String login = '/login';
  static const String today = '/today';
  static const String foodLog = '/food-log';
  static const String foodDatabase = '/food-log/database';
  static const String insights = '/insights';
  static const String profile = '/profile';
  static const String editProfile = '/profile/edit';
  static const String goals = '/profile/goals';
  static const String settings = '/profile/settings';
  static const String help = '/profile/help';
  static const String privacy = '/profile/privacy';

  /// Food details opened from Today or the meal diary.
  static String foodDetails(String id) => '$foodLog/food/$id';

  /// Food details opened from the Pinoy Food Database.
  static String databaseFoodDetails(String id) => '$foodDatabase/food/$id';

  /// The database, optionally adding foods to a specific meal ("snack").
  static String foodDatabaseFor(MealType? type) =>
      type == null ? foodDatabase : '$foodDatabase?meal=${type.name}';
}

/// Goes back one screen, or to [fallback] if there is nothing to pop
/// (e.g. after a deep link).
void popOr(BuildContext context, String fallback) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}

GoRouter createAppRouter(AuthProvider auth) {
  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: auth,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (loc == AppRoutes.splash) return null;
      if (!auth.isSignedIn && loc != AppRoutes.login) return AppRoutes.login;
      if (auth.isSignedIn && loc == AppRoutes.login) return AppRoutes.today;
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      // The four tabs. Each branch keeps its own navigation stack, and the
      // sub-screens are nested inside their tab so the bottom bar stays
      // visible with the right tab highlighted (as in the design).
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppScaffold(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.today,
                builder: (context, state) => const TodayScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.foodLog,
                builder: (context, state) => const FoodLogScreen(),
                routes: [
                  GoRoute(
                    path: 'food/:id',
                    builder: (context, state) => FoodDetailsScreen(
                      foodId: state.pathParameters['id'] ?? '',
                      backLocation: AppRoutes.foodLog,
                    ),
                  ),
                  GoRoute(
                    path: 'database',
                    builder: (context, state) => FoodDatabaseScreen(
                      mealType: MealType.tryParse(
                        state.uri.queryParameters['meal'],
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: 'food/:id',
                        builder: (context, state) => FoodDetailsScreen(
                          foodId: state.pathParameters['id'] ?? '',
                          backLocation: AppRoutes.foodDatabase,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.insights,
                builder: (context, state) => const InsightsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => const EditProfileScreen(),
                  ),
                  GoRoute(
                    path: 'goals',
                    builder: (context, state) => const NutritionalGoalsScreen(),
                  ),
                  GoRoute(
                    path: 'settings',
                    builder: (context, state) => const SettingsScreen(),
                  ),
                  GoRoute(
                    path: 'help',
                    builder: (context, state) => const HelpScreen(),
                  ),
                  GoRoute(
                    path: 'privacy',
                    builder: (context, state) => const PrivacyScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const EmptyState(
                icon: Icons.explore_off_outlined,
                title: 'Page not found',
                message: "We couldn't find that screen.",
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Back to Today',
                onPressed: () => context.go(AppRoutes.today),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
