import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/proxy_node.dart';
import '../models/subscription_source.dart';
import 'subscription_parser.dart';

class AggregatorEngine {
  static Future<List<ProxyNode>> fetchSource(SubscriptionSource source) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      final uri = Uri.parse(source.url.trim());
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, 'ClashMetaForAndroid/2.10.0');
      request.headers.set(HttpHeaders.acceptHeader, '*/*');
      final response = await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('HTTP ${response.statusCode}', uri: uri);
      }
      final body = await response.transform(utf8.decoder).join();
      final nodes = SubscriptionParser.parse(body, sourceName: source.name);
      source.lastUpdated = DateTime.now();
      source.nodeCount = nodes.length;
      source.lastError = null;
      return nodes;
    } catch (e) {
      source.lastError = e.toString();
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  static List<ProxyNode> deduplicate(List<ProxyNode> nodes) {
    final map = <String, ProxyNode>{};
    for (final node in nodes) {
      final existing = map[node.id];
      if (existing == null) {
        map[node.id] = node;
      } else {
        // Keep the one with valid latency if available
        if (!existing.isAlive && node.isAlive) {
          map[node.id] = node;
        }
      }
    }
    return map.values.toList();
  }

  static Future<void> testLatency(
    List<ProxyNode> nodes, {
    int concurrency = 24,
    int timeoutMs = 3000,
    void Function(int done, int total)? onProgress,
  }) async {
    if (nodes.isEmpty) return;
    int index = 0;
    int done = 0;
    final total = nodes.length;

    Future<void> worker() async {
      while (true) {
        if (index >= total) break;
        final current = index++;
        final node = nodes[current];
        final sw = Stopwatch()..start();
        try {
          final socket = await Socket.connect(
            node.server,
            node.port,
            timeout: Duration(milliseconds: timeoutMs),
          );
          sw.stop();
          await socket.close();
          node.latencyMs = sw.elapsedMilliseconds;
        } catch (_) {
          sw.stop();
          node.latencyMs = -1;
        }
        done++;
        onProgress?.call(done, total);
      }
    }

    final workerCount = concurrency < total ? concurrency : total;
    await Future.wait(List.generate(workerCount, (_) => worker()));
  }
}
