enum ProxyProtocol {
  vmess,
  vless,
  trojan,
  ss,
  ssr,
  hysteria2,
  hysteria,
  tuic,
  socks5,
  http,
  unknown;

  String get label {
    switch (this) {
      case ProxyProtocol.vmess:
        return 'VMess';
      case ProxyProtocol.vless:
        return 'VLESS';
      case ProxyProtocol.trojan:
        return 'Trojan';
      case ProxyProtocol.ss:
        return 'SS';
      case ProxyProtocol.ssr:
        return 'SSR';
      case ProxyProtocol.hysteria2:
        return 'Hy2';
      case ProxyProtocol.hysteria:
        return 'Hysteria';
      case ProxyProtocol.tuic:
        return 'TUIC';
      case ProxyProtocol.socks5:
        return 'SOCKS5';
      case ProxyProtocol.http:
        return 'HTTP';
      case ProxyProtocol.unknown:
        return 'Unknown';
    }
  }
}

class ProxyNode {
  final String id;
  final String name;
  final ProxyProtocol protocol;
  final String server;
  final int port;
  final String rawUri;
  final Map<String, dynamic> params;
  final String sourceName;
  int? latencyMs; // null = 未测速, -1 = 超时/不可达, >=0 = 延迟(ms)
  bool selected;

  ProxyNode({
    required this.id,
    required this.name,
    required this.protocol,
    required this.server,
    required this.port,
    required this.rawUri,
    required this.params,
    required this.sourceName,
    this.latencyMs,
    this.selected = true,
  });

  bool get isAlive => latencyMs != null && latencyMs! >= 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'protocol': protocol.name,
        'server': server,
        'port': port,
        'rawUri': rawUri,
        'params': params,
        'sourceName': sourceName,
        'latencyMs': latencyMs,
        'selected': selected,
      };

  factory ProxyNode.fromJson(Map<String, dynamic> json) {
    final protoName = json['protocol'] as String? ?? 'unknown';
    final proto = ProxyProtocol.values.firstWhere(
      (e) => e.name == protoName,
      orElse: () => ProxyProtocol.unknown,
    );
    return ProxyNode(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '未命名节点',
      protocol: proto,
      server: json['server'] as String? ?? '',
      port: (json['port'] as num?)?.toInt() ?? 0,
      rawUri: json['rawUri'] as String? ?? '',
      params: Map<String, dynamic>.from(json['params'] as Map? ?? {}),
      sourceName: json['sourceName'] as String? ?? '本地导入',
      latencyMs: (json['latencyMs'] as num?)?.toInt(),
      selected: json['selected'] as bool? ?? true,
    );
  }
}
