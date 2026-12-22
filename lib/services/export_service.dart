import 'dart:convert';
import '../models/proxy_node.dart';

class ExportService {
  static String exportPlainUris(List<ProxyNode> nodes) {
    return nodes.map((n) => n.rawUri).where((u) => u.isNotEmpty).join('\n');
  }

  static String exportV2RayBase64(List<ProxyNode> nodes) {
    final plain = exportPlainUris(nodes);
    return base64Encode(utf8.encode(plain));
  }

  static String exportClashYaml(List<ProxyNode> nodes) {
    final buf = StringBuffer();
    buf.writeln('mixed-port: 7890');
    buf.writeln('allow-lan: false');
    buf.writeln('mode: rule');
    buf.writeln('log-level: info');
    buf.writeln('external-controller: 127.0.0.1:9090');
    buf.writeln('');
    buf.writeln('proxies:');

    final uniqueNames = <String>[];
    final usedNames = <String>{};

    for (final node in nodes) {
      var safeName = node.name.replaceAll('"', '\\"').replaceAll('\n', ' ').trim();
      if (safeName.isEmpty) safeName = '${node.server}:${node.port}';
      var candidate = safeName;
      int suffix = 2;
      while (usedNames.contains(candidate)) {
        candidate = '$safeName ($suffix)';
        suffix++;
      }
      usedNames.add(candidate);
      uniqueNames.add(candidate);

      final proxyLine = _nodeToClashYamlLine(node, candidate);
      if (proxyLine != null) {
        buf.writeln('  - $proxyLine');
      }
    }

    buf.writeln('');
    buf.writeln('proxy-groups:');
    buf.writeln('  - name: "节点选择"');
    buf.writeln('    type: select');
    buf.writeln('    proxies:');
    buf.writeln('      - "自动选择"');
    buf.writeln('      - "故障转移"');
    for (final name in uniqueNames) {
      buf.writeln('      - "$name"');
    }

    buf.writeln('  - name: "自动选择"');
    buf.writeln('    type: url-test');
    buf.writeln('    url: "https://www.gstatic.com/generate_204"');
    buf.writeln('    interval: 300');
    buf.writeln('    tolerance: 50');
    buf.writeln('    proxies:');
    for (final name in uniqueNames) {
      buf.writeln('      - "$name"');
    }

    buf.writeln('  - name: "故障转移"');
    buf.writeln('    type: fallback');
    buf.writeln('    url: "https://www.gstatic.com/generate_204"');
    buf.writeln('    interval: 300');
    buf.writeln('    proxies:');
    for (final name in uniqueNames) {
      buf.writeln('      - "$name"');
    }

    buf.writeln('');
    buf.writeln('rules:');
    buf.writeln('  - GEOIP,CN,DIRECT');
    buf.writeln('  - MATCH,节点选择');
    return buf.toString();
  }

  static String? _nodeToClashYamlLine(ProxyNode node, String safeName) {
    final p = node.params;
    switch (node.protocol) {
      case ProxyProtocol.vmess:
        final tls = p['tls'] == true;
        final net = p['network'] ?? 'tcp';
        return '{name: "$safeName", type: vmess, server: "${node.server}", port: ${node.port}, uuid: "${p['uuid'] ?? ''}", alterId: ${p['alterId'] ?? 0}, cipher: "${p['cipher'] ?? 'auto'}", tls: $tls, network: "$net"}';
      case ProxyProtocol.vless:
        final sec = (p['security'] ?? 'none').toString();
        final tls = sec == 'tls' || sec == 'reality';
        final sni = (p['sni'] ?? '').toString();
        final net = (p['network'] ?? 'tcp').toString();
        return '{name: "$safeName", type: vless, server: "${node.server}", port: ${node.port}, uuid: "${p['uuid'] ?? ''}", tls: $tls, servername: "$sni", network: "$net"}';
      case ProxyProtocol.trojan:
        final sni = (p['sni'] ?? node.server).toString();
        final skip = p['allowInsecure'] == true;
        return '{name: "$safeName", type: trojan, server: "${node.server}", port: ${node.port}, password: "${p['password'] ?? ''}", sni: "$sni", skip-cert-verify: $skip}';
      case ProxyProtocol.ss:
        return '{name: "$safeName", type: ss, server: "${node.server}", port: ${node.port}, cipher: "${p['cipher'] ?? 'aes-256-gcm'}", password: "${p['password'] ?? ''}"}';
      case ProxyProtocol.hysteria2:
        final sni = (p['sni'] ?? '').toString();
        final skip = p['insecure'] == true;
        return '{name: "$safeName", type: hysteria2, server: "${node.server}", port: ${node.port}, password: "${p['password'] ?? ''}", sni: "$sni", skip-cert-verify: $skip}';
      case ProxyProtocol.tuic:
        final sni = (p['sni'] ?? '').toString();
        return '{name: "$safeName", type: tuic, server: "${node.server}", port: ${node.port}, uuid: "${p['uuid'] ?? ''}", password: "${p['password'] ?? ''}", sni: "$sni"}';
      case ProxyProtocol.socks5:
        return '{name: "$safeName", type: socks5, server: "${node.server}", port: ${node.port}}';
      default:
        return null;
    }
  }

  static String exportSingBoxJson(List<ProxyNode> nodes) {
    final outbounds = <Map<String, dynamic>>[];
    final tags = <String>[];
    final used = <String>{};

    for (final node in nodes) {
      var tag = node.name.trim();
      if (tag.isEmpty) tag = '${node.server}:${node.port}';
      var candidate = tag;
      int i = 2;
      while (used.contains(candidate)) {
        candidate = '$tag ($i)';
        i++;
      }
      used.add(candidate);
      final ob = _nodeToSingBoxOutbound(node, candidate);
      if (ob != null) {
        tags.add(candidate);
        outbounds.add(ob);
      }
    }

    final config = {
      'log': {'level': 'info'},
      'outbounds': [
        {
          'type': 'selector',
          'tag': 'proxy',
          'outbounds': ['auto', ...tags, 'direct'],
          'default': 'auto',
        },
        {
          'type': 'urltest',
          'tag': 'auto',
          'outbounds': tags,
          'url': 'https://www.gstatic.com/generate_204',
          'interval': '3m',
        },
        ...outbounds,
        {'type': 'direct', 'tag': 'direct'},
        {'type': 'block', 'tag': 'block'},
      ],
    };
    return const JsonEncoder.withIndent('  ').convert(config);
  }

  static Map<String, dynamic>? _nodeToSingBoxOutbound(ProxyNode node, String tag) {
    final p = node.params;
    switch (node.protocol) {
      case ProxyProtocol.vmess:
        return {
          'type': 'vmess',
          'tag': tag,
          'server': node.server,
          'server_port': node.port,
          'uuid': p['uuid'] ?? '',
          'security': p['cipher'] ?? 'auto',
          'alter_id': p['alterId'] ?? 0,
        };
      case ProxyProtocol.vless:
        return {
          'type': 'vless',
          'tag': tag,
          'server': node.server,
          'server_port': node.port,
          'uuid': p['uuid'] ?? '',
        };
      case ProxyProtocol.trojan:
        return {
          'type': 'trojan',
          'tag': tag,
          'server': node.server,
          'server_port': node.port,
          'password': p['password'] ?? '',
        };
      case ProxyProtocol.ss:
        return {
          'type': 'shadowsocks',
          'tag': tag,
          'server': node.server,
          'server_port': node.port,
          'method': p['cipher'] ?? 'aes-256-gcm',
          'password': p['password'] ?? '',
        };
      case ProxyProtocol.hysteria2:
        return {
          'type': 'hysteria2',
          'tag': tag,
          'server': node.server,
          'server_port': node.port,
          'password': p['password'] ?? '',
        };
      case ProxyProtocol.tuic:
        return {
          'type': 'tuic',
          'tag': tag,
          'server': node.server,
          'server_port': node.port,
          'uuid': p['uuid'] ?? '',
          'password': p['password'] ?? '',
        };
      case ProxyProtocol.socks5:
        return {
          'type': 'socks',
          'tag': tag,
          'server': node.server,
          'server_port': node.port,
        };
      default:
        return null;
    }
  }
}
