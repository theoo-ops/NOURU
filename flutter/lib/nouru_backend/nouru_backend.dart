/// NOURU data layer for the Firebase Spark (free) plan.
///
/// Import this one file:
///   `import 'package:<your_app>/nouru_backend/nouru_backend.dart';`
library;

export 'config.dart';
export 'logic/dates.dart';
export 'logic/goals_calculator.dart';
export 'logic/insights_builder.dart';
export 'logic/search_text.dart';
export 'logic/summary_aggregator.dart';
export 'logic/usda_normalizer.dart';
export 'models/custom_food.dart';
export 'models/food.dart';
export 'models/logs.dart';
export 'models/nutrients.dart';
export 'models/profile.dart';
export 'services/account_service.dart';
export 'services/custom_food_service.dart';
export 'services/favorites_service.dart';
export 'services/firestore_refs.dart';
export 'services/food_log_service.dart';
export 'services/food_search_service.dart';
export 'services/image_service.dart';
export 'services/insights_service.dart';
export 'services/profile_service.dart';
export 'services/reminder_service.dart';
export 'services/tracking_service.dart';
export 'services/usda_client.dart';
