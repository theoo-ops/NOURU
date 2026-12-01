/// USDA FoodData Central client: timeouts, retries with backoff on 429/5xx,
/// an in-memory cache for search pages and an on-device cache (30 days) for
/// food details, so repeated lookups don't spend API quota.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../logic/usda_normalizer.dart';
import '../models/food.dart';

enum UsdaErrorKind { rateLimited, timeout, unavailable, notFound, badRequest, config }

class UsdaException implements Exception {
  UsdaException(this.kind, this.message, [this.status]);
  final UsdaErrorKind kind;
  final String message;
  final int? status;

  @override
  String toString() => 'UsdaException($kind): $message';
}

class UsdaSearchPage {
  const UsdaSearchPage(this.totalHits, this.foods);
  final int totalHits;
  final List<Map<String, dynamic>> foods;
}

class UsdaClient {
  UsdaClient({http.Client? httpClient, String apiKey = usdaApiKey, Future<void> Function(Duration)? sleep})
      : _http = httpClient ?? http.Client(),
        _apiKey = apiKey,
        _sleep = sleep ?? ((d) => Future<void>.delayed(d));

  final http.Client _http;
  final String _apiKey;
  final Future<void> Function(Duration) _sleep;
  final _random = Random();

  static final Map<String, ({DateTime expires, UsdaSearchPage page})> _searchCache = {};
  static const _searchTtl = Duration(minutes: 10);
  static const _prefsPrefix = 'usda_food_v1_';

  bool get isConfigured => _apiKey.isNotEmpty;

  Future<UsdaSearchPage> search({
    required String query,
    required int pageNumber,
    required List<String> dataTypes,
  }) async {
    final key = '$query|$pageNumber|${dataTypes.join(',')}';
    final hit = _searchCache[key];
    if (hit != null && hit.expires.isAfter(DateTime.now())) return hit.page;

    final json = await _request('POST', '/foods/search', body: {
      'query': query,
      'pageNumber': pageNumber,
      'pageSize': usdaPageSize,
      'dataType': dataTypes,
    }) as Map<String, dynamic>;

    final page = UsdaSearchPage(
      (json['totalHits'] as num?)?.toInt() ?? 0,
      (json['foods'] as List? ?? []).whereType<Map<String, dynamic>>().toList(),
    );
    if (_searchCache.length >= 200) _searchCache.remove(_searchCache.keys.first);
    _searchCache[key] = (expires: DateTime.now().add(_searchTtl), page: page);
    return page;
  }

  /// Normalized details for one fdcId, served from the device cache when fresh.
  /// If USDA is down, an expired cached copy is returned (isStale = true).
  Future<({NormalizedFood food, bool isStale})> getFood(String fdcId) async {
    if (!RegExp(r'^\d{1,10}$').hasMatch(fdcId)) {
      throw UsdaException(UsdaErrorKind.badRequest, 'Invalid fdcId');
    }
    final prefs = await SharedPreferences.getInstance();
    final cachedRaw = prefs.getString('$_prefsPrefix$fdcId');
    NormalizedFood? cached;
    DateTime? cachedAt;
    if (cachedRaw != null) {
      try {
        final j = jsonDecode(cachedRaw) as Map<String, dynamic>;
        cached = NormalizedFood.fromJson((j['food'] as Map).cast<String, Object?>());
        cachedAt = DateTime.fromMillisecondsSinceEpoch((j['at'] as num).toInt());
      } catch (_) {
        cached = null; // corrupt entry: refetch
      }
    }
    if (cached != null && cachedAt != null && DateTime.now().difference(cachedAt) < usdaDetailCacheTtl) {
      return (food: cached, isStale: false);
    }

    try {
      final raw = await _request('GET', '/food/$fdcId');
      if (raw is! Map<String, dynamic> || raw['fdcId'] is! num) {
        throw UsdaException(UsdaErrorKind.notFound, 'Food not found', 404);
      }
      final food = normalizeUsdaFood(raw);
      await prefs.setString(
        '$_prefsPrefix$fdcId',
        jsonEncode({'at': DateTime.now().millisecondsSinceEpoch, 'food': food.toJson()}),
      );
      return (food: food, isStale: false);
    } on UsdaException catch (e) {
      if (e.kind != UsdaErrorKind.notFound && cached != null) return (food: cached, isStale: true);
      rethrow;
    }
  }

  /// Removes every cached USDA detail (used on account deletion / sign-out).
  static Future<void> clearDeviceCache() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in prefs.getKeys().where((k) => k.startsWith(_prefsPrefix)).toList()) {
      await prefs.remove(k);
    }
  }

  Future<Object?> _request(String method, String path, {Map<String, Object?>? body}) async {
    if (!isConfigured) {
      throw UsdaException(UsdaErrorKind.config, 'USDA_API_KEY missing: build with --dart-define=USDA_API_KEY=...');
    }
    final uri = Uri.parse('$usdaBaseUrl$path');
    final headers = {'X-Api-Key': _apiKey, 'Accept': 'application/json', 'Content-Type': 'application/json'};
    UsdaException? last;

    for (var attempt = 0; attempt <= usdaMaxRetries; attempt++) {
      try {
        final res = await (method == 'POST'
                ? _http.post(uri, headers: headers, body: jsonEncode(body))
                : _http.get(uri, headers: headers))
            .timeout(usdaTimeout);

        if (res.statusCode >= 200 && res.statusCode < 300) return jsonDecode(utf8.decode(res.bodyBytes));
        if (res.statusCode == 404) throw UsdaException(UsdaErrorKind.notFound, 'Food not found', 404);
        if (res.statusCode == 400) throw UsdaException(UsdaErrorKind.badRequest, 'USDA rejected the request', 400);
        if (res.statusCode == 401 || res.statusCode == 403) {
          throw UsdaException(UsdaErrorKind.config, 'USDA API key rejected', res.statusCode);
        }
        final err = UsdaException(
          res.statusCode == 429 ? UsdaErrorKind.rateLimited : UsdaErrorKind.unavailable,
          'USDA responded ${res.statusCode}',
          res.statusCode,
        );
        last = err;
        if (![429, 500, 502, 503, 504].contains(res.statusCode)) throw err;
        final retryAfter = int.tryParse(res.headers['retry-after'] ?? '');
        await _backoff(attempt, retryAfter != null ? Duration(seconds: retryAfter) : null);
      } on UsdaException catch (e) {
        if (![429, 500, 502, 503, 504].contains(e.status)) rethrow;
        last = e;
      } on TimeoutException {
        last = UsdaException(UsdaErrorKind.timeout, 'USDA request timed out');
        await _backoff(attempt);
      } on SocketException catch (e) {
        last = UsdaException(UsdaErrorKind.unavailable, 'No connection: ${e.message}');
        await _backoff(attempt);
      } on http.ClientException catch (e) {
        last = UsdaException(UsdaErrorKind.unavailable, 'Network error: ${e.message}');
        await _backoff(attempt);
      } on FormatException {
        last = UsdaException(UsdaErrorKind.unavailable, 'USDA returned invalid JSON');
        await _backoff(attempt);
      }
    }
    throw last ?? UsdaException(UsdaErrorKind.unavailable, 'USDA unavailable');
  }

  Future<void> _backoff(int attempt, [Duration? hint]) async {
    if (attempt >= usdaMaxRetries) return;
    final ms = hint?.inMilliseconds ?? 300 * pow(2, attempt).toInt();
    await _sleep(Duration(milliseconds: min(5000, ms + _random.nextInt(100))));
  }
}
