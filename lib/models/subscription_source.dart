class SubscriptionSource {
  final String id;
  String name;
  String url;
  bool enabled;
  DateTime? lastUpdated;
  int nodeCount;
  String? lastError;

  SubscriptionSource({
    required this.id,
    required this.name,
    required this.url,
    this.enabled = true,
    this.lastUpdated,
    this.nodeCount = 0,
    this.lastError,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'enabled': enabled,
        'lastUpdated': lastUpdated?.toIso8601String(),
        'nodeCount': nodeCount,
        'lastError': lastError,
      };

  factory SubscriptionSource.fromJson(Map<String, dynamic> json) {
    return SubscriptionSource(
      id: json['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name: json['name'] as String? ?? '未命名订阅',
      url: json['url'] as String? ?? '',
      enabled: json['enabled'] as bool? ?? true,
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.tryParse(json['lastUpdated'] as String)
          : null,
      nodeCount: (json['nodeCount'] as num?)?.toInt() ?? 0,
      lastError: json['lastError'] as String?,
    );
  }
}
