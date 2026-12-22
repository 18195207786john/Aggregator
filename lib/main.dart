import 'package:flutter/material.dart';
import 'models/proxy_node.dart';
import 'models/subscription_source.dart';
import 'services/aggregator_engine.dart';
import 'services/storage_service.dart';
import 'services/subscription_parser.dart';
import 'ui/export_tab.dart';
import 'ui/nodes_tab.dart';
import 'ui/sources_tab.dart';

void main() {
  runApp(const AggregatorApp());
}

class AggregatorApp extends StatelessWidget {
  const AggregatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aggregator',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _tabIndex = 0;
  List<SubscriptionSource> _sources = [];
  List<ProxyNode> _nodes = [];
  bool _isFetching = false;
  bool _isTesting = false;
  int _testDone = 0;
  int _testTotal = 0;
  String _statusMessage = '';

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    final loaded = await StorageService.loadState();
    if (!mounted) return;
    setState(() {
      _sources = loaded.sources;
      _nodes = loaded.nodes;
    });
  }

  Future<void> _save() async {
    await StorageService.saveState(_sources, _nodes);
  }

  Future<void> _aggregateAll() async {
    final enabled = _sources.where((s) => s.enabled).toList();
    if (enabled.isEmpty) {
      _showSnack('请先添加并启用至少一个订阅源');
      return;
    }

    setState(() {
      _isFetching = true;
      _statusMessage = '正在拉取 ${enabled.length} 个订阅源...';
    });

    final collected = <ProxyNode>[];
    int successCount = 0;
    for (final src in enabled) {
      try {
        final fetched = await AggregatorEngine.fetchSource(src);
        collected.addAll(fetched);
        successCount++;
      } catch (_) {
        // Error recorded on src.lastError
      }
    }

    // Keep manually imported nodes
    final manualNodes = _nodes.where((n) => n.sourceName == '本地导入').toList();
    final merged = AggregatorEngine.deduplicate([...collected, ...manualNodes]);

    if (!mounted) return;
    setState(() {
      _nodes = merged;
      _isFetching = false;
      _statusMessage =
          '聚合完成：成功 $successCount/${enabled.length} 个源，去重后共 ${merged.length} 个节点';
    });
    await _save();
  }

  Future<void> _refreshSingle(SubscriptionSource src) async {
    setState(() {
      _isFetching = true;
      _statusMessage = '正在更新 ${src.name}...';
    });

    try {
      final fetched = await AggregatorEngine.fetchSource(src);
      final others = _nodes.where((n) => n.sourceName != src.name).toList();
      final merged = AggregatorEngine.deduplicate([...others, ...fetched]);
      if (!mounted) return;
      setState(() {
        _nodes = merged;
        _isFetching = false;
        _statusMessage = '${src.name} 更新成功，获取 ${fetched.length} 个节点';
      });
      await _save();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isFetching = false;
        _statusMessage = '${src.name} 更新失败';
      });
      _showSnack('更新失败: $e');
    }
  }

  Future<void> _testAllLatency() async {
    if (_nodes.isEmpty) return;
    setState(() {
      _isTesting = true;
      _testDone = 0;
      _testTotal = _nodes.length;
    });

    await AggregatorEngine.testLatency(
      _nodes,
      concurrency: 24,
      timeoutMs: 3000,
      onProgress: (done, total) {
        if (!mounted) return;
        setState(() {
          _testDone = done;
          _testTotal = total;
        });
      },
    );

    if (!mounted) return;
    final alive = _nodes.where((n) => n.isAlive).length;
    setState(() {
      _isTesting = false;
    });
    await _save();
    _showSnack('测速完成：$alive/${_nodes.length} 个节点可用');
  }

  Future<void> _showAddSourceDialog() async {
    final nameCtrl = TextEditingController();
    final urlCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('添加订阅源'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: '订阅名称（可选）',
                hintText: '例如：我的机场 / Gist 聚合',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: urlCtrl,
              decoration: const InputDecoration(
                labelText: '订阅链接 URL',
                hintText: 'https://...',
              ),
              keyboardType: TextInputType.url,
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('添加'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final url = urlCtrl.text.trim();
      if (url.isEmpty || (!url.startsWith('http://') && !url.startsWith('https://'))) {
        _showSnack('请输入有效的 http/https 订阅链接');
        return;
      }
      final name = nameCtrl.text.trim().isEmpty
          ? (Uri.tryParse(url)?.host ?? '新订阅')
          : nameCtrl.text.trim();
      setState(() {
        _sources.add(SubscriptionSource(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: name,
          url: url,
        ));
      });
      await _save();
    }
  }

  Future<void> _showImportTextDialog() async {
    final textCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('粘贴导入节点'),
        content: TextField(
          controller: textCtrl,
          decoration: const InputDecoration(
            hintText: '支持 Base64、Clash YAML、Sing-Box JSON 或每行一个 vmess/vless/trojan/ss/hy2 链接...',
            border: OutlineInputBorder(),
          ),
          maxLines: 8,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('解析导入'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final raw = textCtrl.text.trim();
      if (raw.isEmpty) return;
      final parsed = SubscriptionParser.parse(raw, sourceName: '本地导入');
      if (parsed.isEmpty) {
        _showSnack('未能识别到有效节点，请检查格式');
        return;
      }
      final merged = AggregatorEngine.deduplicate([..._nodes, ...parsed]);
      setState(() {
        _nodes = merged;
        _tabIndex = 1;
      });
      await _save();
      _showSnack('成功导入 ${parsed.length} 个节点（去重后共 ${merged.length} 个）');
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final aliveCount = _nodes.where((n) => n.isAlive).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Aggregator'),
        centerTitle: false,
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: [
          SourcesTab(
            sources: _sources,
            totalNodes: _nodes.length,
            aliveNodes: aliveCount,
            isFetching: _isFetching,
            statusMessage: _statusMessage,
            onAggregateAll: _aggregateAll,
            onAddSource: _showAddSourceDialog,
            onImportText: _showImportTextDialog,
            onToggleSource: (src) async {
              setState(() => src.enabled = !src.enabled);
              await _save();
            },
            onDeleteSource: (src) async {
              setState(() => _sources.remove(src));
              await _save();
            },
            onRefreshSource: _refreshSingle,
          ),
          NodesTab(
            nodes: _nodes,
            isTesting: _isTesting,
            testDone: _testDone,
            testTotal: _testTotal,
            onTestAll: _testAllLatency,
            onRemoveDead: () async {
              setState(() {
                _nodes.removeWhere((n) => n.latencyMs == -1);
              });
              await _save();
            },
            onToggleSelectAll: () async {
              final allSelected = _nodes.every((n) => n.selected);
              setState(() {
                for (final n in _nodes) {
                  n.selected = !allSelected;
                }
              });
              await _save();
            },
            onToggleNode: (node) async {
              setState(() => node.selected = !node.selected);
              await _save();
            },
            onClearAll: () async {
              setState(() => _nodes.clear());
              await _save();
            },
          ),
          ExportTab(nodes: _nodes),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.rss_feed_outlined),
            selectedIcon: Icon(Icons.rss_feed_rounded),
            label: '订阅源',
          ),
          NavigationDestination(
            icon: Icon(Icons.dns_outlined),
            selectedIcon: Icon(Icons.dns_rounded),
            label: '节点池',
          ),
          NavigationDestination(
            icon: Icon(Icons.ios_share_outlined),
            selectedIcon: Icon(Icons.ios_share_rounded),
            label: '导出',
          ),
        ],
      ),
    );
  }
}
