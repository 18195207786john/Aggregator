import 'dart:convert';
import '../models/proxy_node.dart';

class SubscriptionParser {
  static List<ProxyNode> parse(String rawContent, {String sourceName = '本地导入'}) {
    final trimmed = rawContent.trim();
    if (trimmed.isEmpty) return [];

    // 1. Try Sing-Box / JSON format
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      final jsonNodes = _tryParseJson(trimmed, sourceName);
      if (jsonNodes.isNotEmpty) return jsonNodes;
    }

    // 2. Try Clash YAML format
    if (_looksLikeClashYaml(trimmed)) {
      final yamlNodes = _parseClashYaml(trimmed, sourceName);
      if (yamlNodes.isNotEmpty) return yamlNodes;
    }

    // 3. Try Base64 decode if no direct scheme prefixes found
    String contentToParse = trimmed;
    if (!_containsUriScheme(trimmed)) {
      final decoded = _tryDecodeBase64(trimmed);
      if (decoded != null && decoded.isNotEmpty) {
        if (_looksLikeClashYaml(decoded)) {
          final yamlNodes = _parseClashYaml(decoded, sourceName);
          if (yamlNodes.isNotEmpty) return yamlNodes;
        }
        contentToParse = decoded;
      }
    }

    // 4. Parse line-by-line URIs
    final nodes = <ProxyNode>[];
    final lines = contentToParse.split(RegExp(r'\r?\n'));
    for (final line in lines) {
      final clean = line.trim();
      if (clean.isEmpty || clean.startsWith('#') || clean.startsWith('//')) {
        continue;
      }
      final node = _parseUriLine(clean, sourceName);
      if (node != null) {
        nodes.add(node);
      }
    }
    return nodes;
  }

  static bool _containsUriScheme(String text) {
    return RegExp(
      r'(vmess|vless|trojan|ss|ssr|hy2|hysteria2|hysteria|tuic|socks5|socks)://',
      caseSensitive: false,
    ).hasMatch(text);
  }

  static bool _looksLikeClashYaml(String text) {
    return text.contains('proxies:') ||
        (text.contains('server:') && text.contains('port:') && text.contains('type:'));
  }

  static String? _tryDecodeBase64(String input) {
    try {
      var normalized = input.replaceAll(RegExp(r'\s+'), '');
      normalized = normalized.replaceAll('-', '+').replaceAll('_', '/');
      while (normalized.length % 4 != 0) {
        normalized += '=';
      }
      final bytes = base64Decode(normalized);
      return utf8.decode(bytes, allowMalformed: true);
    } catch (_) {
      return null;
    }
  }

  static ProxyNode? _parseUriLine(String uriStr, String sourceName) {
    final lower = uriStr.toLowerCase();
    if (lower.startsWith('vmess://')) {
      return _parseVmess(uriStr, sourceName);
    } else if (lower.startsWith('vless://')) {
      return _parseVless(uriStr, sourceName);
    } else if (lower.startsWith('trojan://')) {
      return _parseTrojan(uriStr, sourceName);
    } else if (lower.startsWith('ss://')) {
      return _parseSs(uriStr, sourceName);
    } else if (lower.startsWith('ssr://')) {
      return _parseSsr(uriStr, sourceName);
    } else if (lower.startsWith('hy2://') || lower.startsWith('hysteria2://')) {
      return _parseHysteria2(uriStr, sourceName);
    } else if (lower.startsWith('hysteria://')) {
      return _parseHysteria(uriStr, sourceName);
    } else if (lower.startsWith('tuic://')) {
      return _parseTuic(uriStr, sourceName);
    } else if (lower.startsWith('socks5://') || lower.startsWith('socks://')) {
      return _parseSocks(uriStr, sourceName);
    }
    return null;
  }

  static ProxyNode? _parseVmess(String uriStr, String sourceName) {
    try {
      final b64 = uriStr.substring('vmess://'.length).trim();
      final decoded = _tryDecodeBase64(b64);
      if (decoded == null) return null;
      final map = jsonDecode(decoded) as Map<String, dynamic>;
      final server = (map['add'] ?? '').toString().trim();
      final port = int.tryParse((map['port'] ?? '').toString()) ?? 0;
      if (server.isEmpty || port <= 0) return null;
      final uuid = (map['id'] ?? '').toString();
      final name = (map['ps'] ?? '$server:$port').toString().trim();
      return ProxyNode(
        id: 'vmess:$server:$port:$uuid',
        name: name.isEmpty ? '$server:$port' : name,
        protocol: ProxyProtocol.vmess,
        server: server,
        port: port,
        rawUri: uriStr,
        params: {
          'uuid': uuid,
          'alterId': int.tryParse((map['aid'] ?? '0').toString()) ?? 0,
          'cipher': (map['scy'] ?? 'auto').toString(),
          'network': (map['net'] ?? 'tcp').toString(),
          'tls': (map['tls'] ?? '').toString() == 'tls',
          'sni': (map['sni'] ?? map['host'] ?? '').toString(),
          'host': (map['host'] ?? '').toString(),
          'path': (map['path'] ?? '').toString(),
          'type': (map['type'] ?? '').toString(),
        },
        sourceName: sourceName,
      );
    } catch (_) {
      return null;
    }
  }

  static ProxyNode? _parseVless(String uriStr, String sourceName) {
    try {
      final uri = Uri.parse(uriStr);
      final server = uri.host;
      final port = uri.port;
      if (server.isEmpty || port <= 0) return null;
      final uuid = uri.userInfo;
      final name = uri.fragment.isNotEmpty
          ? Uri.decodeComponent(uri.fragment)
          : '$server:$port';
      final qp = uri.queryParameters;
      return ProxyNode(
        id: 'vless:$server:$port:$uuid',
        name: name,
        protocol: ProxyProtocol.vless,
        server: server,
        port: port,
        rawUri: uriStr,
        params: {
          'uuid': uuid,
          'flow': qp['flow'] ?? '',
          'security': qp['security'] ?? 'none',
          'network': qp['type'] ?? 'tcp',
          'sni': qp['sni'] ?? '',
          'fp': qp['fp'] ?? '',
          'pbk': qp['pbk'] ?? '',
          'sid': qp['sid'] ?? '',
          'path': qp['path'] ?? '',
          'host': qp['host'] ?? '',
          'serviceName': qp['serviceName'] ?? '',
        },
        sourceName: sourceName,
      );
    } catch (_) {
      return null;
    }
  }

  static ProxyNode? _parseTrojan(String uriStr, String sourceName) {
    try {
      final uri = Uri.parse(uriStr);
      final server = uri.host;
      final port = uri.port;
      if (server.isEmpty || port <= 0) return null;
      final password = Uri.decodeComponent(uri.userInfo);
      final name = uri.fragment.isNotEmpty
          ? Uri.decodeComponent(uri.fragment)
          : '$server:$port';
      final qp = uri.queryParameters;
      return ProxyNode(
        id: 'trojan:$server:$port:$password',
        name: name,
        protocol: ProxyProtocol.trojan,
        server: server,
        port: port,
        rawUri: uriStr,
        params: {
          'password': password,
          'sni': qp['sni'] ?? qp['peer'] ?? server,
          'network': qp['type'] ?? 'tcp',
          'path': qp['path'] ?? '',
          'host': qp['host'] ?? '',
          'allowInsecure': qp['allowInsecure'] == '1' || qp['insecure'] == '1',
        },
        sourceName: sourceName,
      );
    } catch (_) {
      return null;
    }
  }

  static ProxyNode? _parseSs(String uriStr, String sourceName) {
    try {
      var body = uriStr.substring('ss://'.length);
      var name = '';
      final hashIdx = body.indexOf('#');
      if (hashIdx != -1) {
        name = Uri.decodeComponent(body.substring(hashIdx + 1));
        body = body.substring(0, hashIdx);
      }

      // Remove plugin query if any
      final qIdx = body.indexOf('?');
      if (qIdx != -1) {
        body = body.substring(0, qIdx);
      }

      String method = 'aes-256-gcm';
      String password = '';
      String server = '';
      int port = 0;

      if (body.contains('@')) {
        // SIP002: base64(method:password)@server:port or method:password@server:port
        final atIdx = body.lastIndexOf('@');
        final userPart = body.substring(0, atIdx);
        final hostPart = body.substring(atIdx + 1);
        final hostUri = Uri.parse('http://$hostPart');
        server = hostUri.host;
        port = hostUri.port;

        final decodedUser = userPart.contains(':')
            ? userPart
            : (_tryDecodeBase64(userPart) ?? userPart);
        final colonIdx = decodedUser.indexOf(':');
        if (colonIdx != -1) {
          method = decodedUser.substring(0, colonIdx);
          password = decodedUser.substring(colonIdx + 1);
        }
      } else {
        // Legacy: base64(method:password@server:port)
        final decoded = _tryDecodeBase64(body);
        if (decoded == null || !decoded.contains('@')) return null;
        final atIdx = decoded.lastIndexOf('@');
        final userPart = decoded.substring(0, atIdx);
        final hostPart = decoded.substring(atIdx + 1);
        final hostUri = Uri.parse('http://$hostPart');
        server = hostUri.host;
        port = hostUri.port;
        final colonIdx = userPart.indexOf(':');
        if (colonIdx != -1) {
          method = userPart.substring(0, colonIdx);
          password = userPart.substring(colonIdx + 1);
        }
      }

      if (server.isEmpty || port <= 0) return null;
      return ProxyNode(
        id: 'ss:$server:$port:$method:$password',
        name: name.isEmpty ? '$server:$port' : name,
        protocol: ProxyProtocol.ss,
        server: server,
        port: port,
        rawUri: uriStr,
        params: {
          'cipher': method,
          'password': password,
        },
        sourceName: sourceName,
      );
    } catch (_) {
      return null;
    }
  }

  static ProxyNode? _parseSsr(String uriStr, String sourceName) {
    try {
      final b64 = uriStr.substring('ssr://'.length).trim();
      final decoded = _tryDecodeBase64(b64);
      if (decoded == null) return null;
      final parts = decoded.split('/?');
      final mainParts = parts[0].split(':');
      if (mainParts.length < 6) return null;

      final server = mainParts[0];
      final port = int.tryParse(mainParts[1]) ?? 0;
      if (server.isEmpty || port <= 0) return null;
      final protocol = mainParts[2];
      final method = mainParts[3];
      final obfs = mainParts[4];
      final password = _tryDecodeBase64(mainParts[5]) ?? '';

      String name = '$server:$port';
      String obfsParam = '';
      String protoParam = '';
      if (parts.length > 1) {
        final qp = Uri.splitQueryString(parts[1]);
        if (qp['remarks'] != null) {
          name = _tryDecodeBase64(qp['remarks']!) ?? name;
        }
        if (qp['obfsparam'] != null) {
          obfsParam = _tryDecodeBase64(qp['obfsparam']!) ?? '';
        }
        if (qp['protoparam'] != null) {
          protoParam = _tryDecodeBase64(qp['protoparam']!) ?? '';
        }
      }

      return ProxyNode(
        id: 'ssr:$server:$port:$method:$password',
        name: name.trim().isEmpty ? '$server:$port' : name.trim(),
        protocol: ProxyProtocol.ssr,
        server: server,
        port: port,
        rawUri: uriStr,
        params: {
          'cipher': method,
          'password': password,
          'protocol': protocol,
          'obfs': obfs,
          'obfsParam': obfsParam,
          'protoParam': protoParam,
        },
        sourceName: sourceName,
      );
    } catch (_) {
      return null;
    }
  }

  static ProxyNode? _parseHysteria2(String uriStr, String sourceName) {
    try {
      final normalized = uriStr.replaceFirst(RegExp(r'^hy2://', caseSensitive: false), 'hysteria2://');
      final uri = Uri.parse(normalized);
      final server = uri.host;
      final port = uri.port;
      if (server.isEmpty || port <= 0) return null;
      final auth = Uri.decodeComponent(uri.userInfo);
      final name = uri.fragment.isNotEmpty
          ? Uri.decodeComponent(uri.fragment)
          : '$server:$port';
      final qp = uri.queryParameters;
      return ProxyNode(
        id: 'hy2:$server:$port:$auth',
        name: name,
        protocol: ProxyProtocol.hysteria2,
        server: server,
        port: port,
        rawUri: uriStr,
        params: {
          'password': auth,
          'sni': qp['sni'] ?? '',
          'obfs': qp['obfs'] ?? '',
          'obfs-password': qp['obfs-password'] ?? '',
          'insecure': qp['insecure'] == '1',
        },
        sourceName: sourceName,
      );
    } catch (_) {
      return null;
    }
  }

  static ProxyNode? _parseHysteria(String uriStr, String sourceName) {
    try {
      final uri = Uri.parse(uriStr);
      final server = uri.host;
      final port = uri.port;
      if (server.isEmpty || port <= 0) return null;
      final name = uri.fragment.isNotEmpty
          ? Uri.decodeComponent(uri.fragment)
          : '$server:$port';
      final qp = uri.queryParameters;
      return ProxyNode(
        id: 'hysteria:$server:$port:${qp['auth'] ?? ''}',
        name: name,
        protocol: ProxyProtocol.hysteria,
        server: server,
        port: port,
        rawUri: uriStr,
        params: Map<String, dynamic>.from(qp),
        sourceName: sourceName,
      );
    } catch (_) {
      return null;
    }
  }

  static ProxyNode? _parseTuic(String uriStr, String sourceName) {
    try {
      final uri = Uri.parse(uriStr);
      final server = uri.host;
      final port = uri.port;
      if (server.isEmpty || port <= 0) return null;
      final userParts = uri.userInfo.split(':');
      final uuid = userParts.isNotEmpty ? userParts[0] : '';
      final password = userParts.length > 1 ? userParts.sublist(1).join(':') : '';
      final name = uri.fragment.isNotEmpty
          ? Uri.decodeComponent(uri.fragment)
          : '$server:$port';
      final qp = uri.queryParameters;
      return ProxyNode(
        id: 'tuic:$server:$port:$uuid',
        name: name,
        protocol: ProxyProtocol.tuic,
        server: server,
        port: port,
        rawUri: uriStr,
        params: {
          'uuid': uuid,
          'password': password,
          'sni': qp['sni'] ?? '',
          'congestion_control': qp['congestion_control'] ?? 'bbr',
          'alpn': qp['alpn'] ?? '',
        },
        sourceName: sourceName,
      );
    } catch (_) {
      return null;
    }
  }

  static ProxyNode? _parseSocks(String uriStr, String sourceName) {
    try {
      final uri = Uri.parse(uriStr);
      final server = uri.host;
      final port = uri.port;
      if (server.isEmpty || port <= 0) return null;
      final name = uri.fragment.isNotEmpty
          ? Uri.decodeComponent(uri.fragment)
          : '$server:$port';
      return ProxyNode(
        id: 'socks5:$server:$port',
        name: name,
        protocol: ProxyProtocol.socks5,
        server: server,
        port: port,
        rawUri: uriStr,
        params: {
          'userInfo': uri.userInfo,
        },
        sourceName: sourceName,
      );
    } catch (_) {
      return null;
    }
  }

  static List<ProxyNode> _tryParseJson(String jsonStr, String sourceName) {
    try {
      final decoded = jsonDecode(jsonStr);
      List<dynamic> outbounds = [];
      if (decoded is Map<String, dynamic> && decoded['outbounds'] is List) {
        outbounds = decoded['outbounds'] as List;
      } else if (decoded is List) {
        outbounds = decoded;
      }
      final nodes = <ProxyNode>[];
      for (final item in outbounds) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final type = (map['type'] ?? '').toString().toLowerCase();
        final server = (map['server'] ?? '').toString();
        final port = (map['server_port'] as num?)?.toInt() ?? 0;
        if (server.isEmpty || port <= 0) continue;
        final tag = (map['tag'] ?? '$server:$port').toString();
        final proto = _mapTypeToProtocol(type);
        if (proto == ProxyProtocol.unknown) continue;

        final node = _buildNodeFromMap(
          protocol: proto,
          name: tag,
          server: server,
          port: port,
          params: map,
          sourceName: sourceName,
        );
        if (node != null) nodes.add(node);
      }
      return nodes;
    } catch (_) {
      return [];
    }
  }

  static List<ProxyNode> _parseClashYaml(String yamlStr, String sourceName) {
    final nodes = <ProxyNode>[];
    final lines = yamlStr.split(RegExp(r'\r?\n'));
    bool inProxies = !yamlStr.contains('proxies:');
    Map<String, dynamic>? current;

    void flushCurrent() {
      if (current == null) return;
      final type = (current!['type'] ?? '').toString().toLowerCase();
      final server = (current!['server'] ?? '').toString();
      final port = int.tryParse((current!['port'] ?? '').toString()) ?? 0;
      final name = (current!['name'] ?? '$server:$port').toString();
      final proto = _mapTypeToProtocol(type);
      if (server.isNotEmpty && port > 0 && proto != ProxyProtocol.unknown) {
        final node = _buildNodeFromMap(
          protocol: proto,
          name: name,
          server: server,
          port: port,
          params: current!,
          sourceName: sourceName,
        );
        if (node != null) nodes.add(node);
      }
      current = null;
    }

    for (final rawLine in lines) {
      final line = rawLine.trimRight();
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;

      if (trimmed == 'proxies:') {
        inProxies = true;
        continue;
      }
      if (inProxies &&
          !line.startsWith(' ') &&
          !line.startsWith('\t') &&
          !trimmed.startsWith('-') &&
          trimmed.endsWith(':')) {
        // Reached another top-level section (e.g. proxy-groups:)
        flushCurrent();
        inProxies = false;
        continue;
      }
      if (!inProxies) continue;

      // Inline Clash proxy object: - {name: ..., type: ..., server: ..., port: ...}
      if (trimmed.startsWith('- {') && trimmed.endsWith('}')) {
        flushCurrent();
        final inner = trimmed.substring(3, trimmed.length - 1);
        final parsedMap = _parseInlineYamlMap(inner);
        current = parsedMap;
        flushCurrent();
        continue;
      }

      if (trimmed.startsWith('- ')) {
        flushCurrent();
        current = {};
        final rest = trimmed.substring(2).trim();
        _parseKeyValueInto(rest, current!);
      } else if (current != null && trimmed.contains(':')) {
        _parseKeyValueInto(trimmed, current!);
      }
    }
    flushCurrent();
    return nodes;
  }

  static Map<String, dynamic> _parseInlineYamlMap(String inner) {
    final map = <String, dynamic>{};
    final parts = <String>[];
    final buf = StringBuffer();
    bool inQuotes = false;
    String quoteChar = '';
    int braceDepth = 0;

    for (int i = 0; i < inner.length; i++) {
      final ch = inner[i];
      if ((ch == '"' || ch == "'") && (i == 0 || inner[i - 1] != '\\')) {
        if (!inQuotes) {
          inQuotes = true;
          quoteChar = ch;
        } else if (ch == quoteChar) {
          inQuotes = false;
        }
        buf.write(ch);
      } else if (!inQuotes && (ch == '{' || ch == '[')) {
        braceDepth++;
        buf.write(ch);
      } else if (!inQuotes && (ch == '}' || ch == ']')) {
        braceDepth--;
        buf.write(ch);
      } else if (!inQuotes && braceDepth == 0 && ch == ',') {
        parts.add(buf.toString().trim());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    if (buf.isNotEmpty) parts.add(buf.toString().trim());

    for (final part in parts) {
      _parseKeyValueInto(part, map);
    }
    return map;
  }

  static void _parseKeyValueInto(String kv, Map<String, dynamic> map) {
    final colonIdx = kv.indexOf(':');
    if (colonIdx <= 0) return;
    final key = kv.substring(0, colonIdx).trim();
    var val = kv.substring(colonIdx + 1).trim();
    if ((val.startsWith('"') && val.endsWith('"')) ||
        (val.startsWith("'") && val.endsWith("'"))) {
      val = val.substring(1, val.length - 1);
    }
    if (val == 'true') {
      map[key] = true;
    } else if (val == 'false') {
      map[key] = false;
    } else if (int.tryParse(val) != null) {
      map[key] = int.parse(val);
    } else {
      map[key] = val;
    }
  }

  static ProxyProtocol _mapTypeToProtocol(String type) {
    switch (type.toLowerCase()) {
      case 'vmess':
        return ProxyProtocol.vmess;
      case 'vless':
        return ProxyProtocol.vless;
      case 'trojan':
        return ProxyProtocol.trojan;
      case 'ss':
      case 'shadowsocks':
        return ProxyProtocol.ss;
      case 'ssr':
        return ProxyProtocol.ssr;
      case 'hysteria2':
      case 'hy2':
        return ProxyProtocol.hysteria2;
      case 'hysteria':
        return ProxyProtocol.hysteria;
      case 'tuic':
        return ProxyProtocol.tuic;
      case 'socks5':
      case 'socks':
        return ProxyProtocol.socks5;
      case 'http':
        return ProxyProtocol.http;
      default:
        return ProxyProtocol.unknown;
    }
  }

  static ProxyNode? _buildNodeFromMap({
    required ProxyProtocol protocol,
    required String name,
    required String server,
    required int port,
    required Map<String, dynamic> params,
    required String sourceName,
  }) {
    final uuid = (params['uuid'] ?? '').toString();
    final password = (params['password'] ?? '').toString();
    final cipher = (params['cipher'] ?? params['method'] ?? 'aes-256-gcm').toString();
    String rawUri = '';

    switch (protocol) {
      case ProxyProtocol.vmess:
        final vmessJson = jsonEncode({
          'v': '2',
          'ps': name,
          'add': server,
          'port': port,
          'id': uuid,
          'aid': params['alterId'] ?? 0,
          'scy': cipher,
          'net': params['network'] ?? 'tcp',
          'type': 'none',
          'host': params['servername'] ?? params['sni'] ?? '',
          'path': params['path'] ?? '',
          'tls': (params['tls'] == true) ? 'tls' : '',
          'sni': params['servername'] ?? params['sni'] ?? '',
        });
        rawUri = 'vmess://${base64Encode(utf8.encode(vmessJson))}';
        break;
      case ProxyProtocol.vless:
        final encName = Uri.encodeComponent(name);
        final sec = (params['tls'] == true) ? 'tls' : (params['security'] ?? 'none');
        final sni = params['servername'] ?? params['sni'] ?? '';
        rawUri = 'vless://$uuid@$server:$port?security=$sec&sni=$sni#$encName';
        break;
      case ProxyProtocol.trojan:
        final encName = Uri.encodeComponent(name);
        final encPass = Uri.encodeComponent(password);
        final sni = params['sni'] ?? params['servername'] ?? server;
        rawUri = 'trojan://$encPass@$server:$port?sni=$sni#$encName';
        break;
      case ProxyProtocol.ss:
        final encName = Uri.encodeComponent(name);
        final userB64 = base64Encode(utf8.encode('$cipher:$password'));
        rawUri = 'ss://$userB64@$server:$port#$encName';
        break;
      case ProxyProtocol.hysteria2:
        final encName = Uri.encodeComponent(name);
        final encPass = Uri.encodeComponent(password);
        final sni = params['sni'] ?? '';
        rawUri = 'hysteria2://$encPass@$server:$port?sni=$sni#$encName';
        break;
      case ProxyProtocol.tuic:
        final encName = Uri.encodeComponent(name);
        rawUri = 'tuic://$uuid:$password@$server:$port#$encName';
        break;
      case ProxyProtocol.socks5:
        final encName = Uri.encodeComponent(name);
        rawUri = 'socks5://$server:$port#$encName';
        break;
      default:
        rawUri = '${protocol.name}://$server:$port#${Uri.encodeComponent(name)}';
    }

    final cred = uuid.isNotEmpty ? uuid : password;
    return ProxyNode(
      id: '${protocol.name}:$server:$port:$cred',
      name: name,
      protocol: protocol,
      server: server,
      port: port,
      rawUri: rawUri,
      params: params,
      sourceName: sourceName,
    );
  }
}
