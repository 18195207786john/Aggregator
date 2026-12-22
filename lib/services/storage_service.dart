import 'dart:convert';
import 'dart:io';

import '../models/proxy_node.dart';
import '../models/subscription_source.dart';
import 'native_bridge.dart';

class StorageService {
  static Future<File?> _getStateFile() async {
    try {
      final dir = await NativeBridge.getAppDataDir();
      if (dir.isEmpty) return null;
      return File('$dir/aggregator_state.json');
    } catch (_) {
      return null;
    }
  }

  static Future<({List<SubscriptionSource> sources, List<ProxyNode> nodes})> loadState() async {
    try {
      final file = await _getStateFile();
      if (file == null || !await file.exists()) {
        return (sources: <SubscriptionSource>[], nodes: <ProxyNode>[]);
      }
      final raw = await file.readAsString();
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final sources = (data['sources'] as List? ?? [])
          .map((e) => SubscriptionSource.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final nodes = (data['nodes'] as List? ?? [])
          .map((e) => ProxyNode.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      return (sources: sources, nodes: nodes);
    } catch (_) {
      return (sources: <SubscriptionSource>[], nodes: <ProxyNode>[]);
    }
  }

  static Future<void> saveState(
    List<SubscriptionSource> sources,
    List<ProxyNode> nodes,
  ) async {
    try {
      final file = await _getStateFile();
      if (file == null) return;
      final payload = jsonEncode({
        'sources': sources.map((e) => e.toJson()).toList(),
        'nodes': nodes.map((e) => e.toJson()).toList(),
      });
      await file.writeAsString(payload);
    } catch (_) {
      // Ignore storage write errors gracefully
    }
  }
}
