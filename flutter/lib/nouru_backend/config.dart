/// Build-time configuration.
library;

/// USDA FoodData Central API key, injected at build time so it never lives
/// in source control:
///   flutter run --dart-define=USDA_API_KEY=your-key
/// It is still extractable from a built app (unavoidable without a server);
/// the key is free and only grants read access to public USDA data.
const usdaApiKey = String.fromEnvironment('USDA_API_KEY');

const usdaBaseUrl = 'https://api.nal.usda.gov/fdc/v1';
const usdaTimeout = Duration(seconds: 8);
const usdaMaxRetries = 2;

/// Fixed upstream page size so cached pages serve any client page size.
const usdaPageSize = 50;
const usdaMaxResults = 500;
const usdaDataTypes = ['Foundation', 'SR Legacy', 'Survey (FNDDS)'];
const usdaDetailCacheTtl = Duration(days: 30);

const maxWaterGlasses = 50;
const recentLoginWindow = Duration(minutes: 5);
