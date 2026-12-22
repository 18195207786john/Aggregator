import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:aggregator_app/services/subscription_parser.dart';
import 'package:aggregator_app/services/export_service.dart';
import 'package:aggregator_app/services/aggregator_engine.dart';

void main() {
  test('Parses Base64 V2Ray subscription and exports Clash YAML / Sing-Box JSON', () {
    final vmessPayload = base64Encode(utf8.encode(jsonEncode({
      'v': '2',
      'ps': 'HK-Node-1',
      'add': '1.2.3.4',
      'port': 443,
      'id': '11111111-1111-1111-1111-111111111111',
      'aid': 0,
      'net': 'ws',
      'tls': 'tls',
    })));
    final rawList = [
      'vmess://$vmessPayload',
      'trojan://pass123@5.6.7.8:443?sni=example.com#JP-Trojan',
      'hy2://secret@9.9.9.9:8443?sni=hy.example.com#US-Hy2',
    ].join('\n');
    final b64Sub = base64Encode(utf8.encode(rawList));

    final nodes = SubscriptionParser.parse(b64Sub, sourceName: 'TestSub');
    expect(nodes.length, 3);
    expect(nodes[0].name, 'HK-Node-1');
    expect(nodes[1].name, 'JP-Trojan');
    expect(nodes[2].name, 'US-Hy2');

    final deduped = AggregatorEngine.deduplicate([...nodes, ...nodes]);
    expect(deduped.length, 3);

    final clashYaml = ExportService.exportClashYaml(deduped);
    expect(clashYaml.contains('proxies:'), true);
    expect(clashYaml.contains('HK-Node-1'), true);

    final singBoxJson = ExportService.exportSingBoxJson(deduped);
    final decodedJson = jsonDecode(singBoxJson) as Map<String, dynamic>;
    expect((decodedJson['outbounds'] as List).length, greaterThan(3));
  });

  test('Parses Clash YAML inline and multiline proxies', () {
    const yaml = '''
proxies:
  - {name: "SG-SS", type: ss, server: 10.0.0.1, port: 8388, cipher: aes-256-gcm, password: "pwd"}
  - name: "TW-VLESS"
    type: vless
    server: 10.0.0.2
    port: 443
    uuid: 22222222-2222-2222-2222-222222222222
    tls: true
''';
    final nodes = SubscriptionParser.parse(yaml, sourceName: 'ClashSub');
    expect(nodes.length, 2);
    expect(nodes[0].name, 'SG-SS');
    expect(nodes[1].name, 'TW-VLESS');
  });
}
