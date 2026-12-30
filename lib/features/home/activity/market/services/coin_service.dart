import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/coin.dart';

import '../../../../../services/config.dart';

String _joinBasePath(Uri base, String endpointPath) {
  final rawBasePath = base.path;
  final basePath = (rawBasePath.isEmpty || rawBasePath == '/')
      ? ''
      : (rawBasePath.endsWith('/')
            ? rawBasePath.substring(0, rawBasePath.length - 1)
            : rawBasePath);
  final ep = endpointPath.startsWith('/') ? endpointPath : '/$endpointPath';
  return basePath.isEmpty ? ep : '$basePath$ep';
}

class CoinService {
  // Прямой CoinGecko лимитирует частоту запросов, поэтому кэшируем
  // результат на несколько минут (временно, пока основной API не починен).
  static const Duration _cacheTtl = Duration(minutes: 5);
  static List<Coin>? _cachedCoins;
  static DateTime? _cachedAt;

  // Returns a list of coins fetched from CoinGecko markets endpoint (single call with sparkline)
  static Future<List<Coin>> fetchTopCoins() async {
    final now = DateTime.now();
    final cached = _cachedCoins;
    if (cached != null &&
        _cachedAt != null &&
        now.difference(_cachedAt!) < _cacheTtl) {
      return cached;
    }
    const order = [
      'ethereum',
      'bitcoin',
      'solana',
      'ripple',
      'binancecoin',
      'litecoin',
      'cosmos',
      'tron',
      'toncoin',
    ];
    final ids = order.join(',');
    final base = Uri.parse(kCoinGeckoBaseUrl);
    final uri = base.replace(
      path: _joinBasePath(base, '/api/v3/coins/markets'),
      queryParameters: {
        'vs_currency': 'usd',
        'ids': ids,
        'sparkline': 'true',
        'price_change_percentage': '24h',
        'per_page': order.length.toString(),
        'page': '1',
      },
    );

    final headers = <String, String>{
      'Accept': 'application/json',
      'User-Agent': 'atx_wallet/1.0',
      if (uri.host.contains('ngrok')) 'ngrok-skip-browser-warning': 'true',
    };

    final res = await http.get(uri, headers: headers);
    if (res.statusCode != 200) {
      // При лимите/ошибке отдаём последний кэш, если он есть.
      if (cached != null) return cached;
      throw Exception('Failed to load coin prices (${res.statusCode})');
    }

    final List<dynamic> json = jsonDecode(res.body) as List<dynamic>;
    final byId = <String, Coin>{
      for (final item in json.whereType<Map>())
        (item['id'] as String?) ?? '': Coin.fromMarketsApi(
          item.cast<String, dynamic>(),
        ),
    };

    final result = [
      for (final id in order)
        if (byId[id] != null) byId[id]!,
    ];
    if (result.isNotEmpty) {
      _cachedCoins = result;
      _cachedAt = now;
    }
    return result;
  }
}
