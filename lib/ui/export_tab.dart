import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/proxy_node.dart';
import '../services/export_service.dart';
import '../services/native_bridge.dart';

enum ExportFormat {
  clashYaml('Clash Meta (YAML)', 'aggregator_clash.yaml', 'text/yaml'),
  v2rayBase64('V2Ray / v2rayNG (Base64)', 'aggregator_v2ray.txt', 'text/plain'),
  singBoxJson('Sing-Box (JSON)', 'aggregator_singbox.json', 'application/json'),
  plainUris('原始分享链接 (URI)', 'aggregator_nodes.txt', 'text/plain');

  final String title;
  final String defaultFilename;
  final String mimeType;
  const ExportFormat(this.title, this.defaultFilename, this.mimeType);
}

class ExportTab extends StatefulWidget {
  final List<ProxyNode> nodes;

  const ExportTab({super.key, required this.nodes});

  @override
  State<ExportTab> createState() => _ExportTabState();
}

class _ExportTabState extends State<ExportTab> {
  ExportFormat _format = ExportFormat.clashYaml;
  bool _onlyAlive = false;

  List<ProxyNode> get _targetNodes {
    return widget.nodes.where((n) {
      if (!n.selected) return false;
      if (_onlyAlive && !n.isAlive) return false;
      return true;
    }).toList();
  }

  String _generateContent(List<ProxyNode> targets) {
    if (targets.isEmpty) return '';
    switch (_format) {
      case ExportFormat.clashYaml:
        return ExportService.exportClashYaml(targets);
      case ExportFormat.v2rayBase64:
        return ExportService.exportV2RayBase64(targets);
      case ExportFormat.singBoxJson:
        return ExportService.exportSingBoxJson(targets);
      case ExportFormat.plainUris:
        return ExportService.exportPlainUris(targets);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final targets = _targetNodes;
    final content = _generateContent(targets);
    final previewLines = content.split('\n').take(18).join('\n');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          color: cs.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '导出配置',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ExportFormat>(
                  initialValue: _format,
                  decoration: InputDecoration(
                    labelText: '目标客户端格式',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    isDense: true,
                  ),
                  items: ExportFormat.values
                      .map((f) => DropdownMenuItem(value: f, child: Text(f.title)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _format = v);
                  },
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('仅导出测速可用节点'),
                  subtitle: Text('当前将导出 ${targets.length} 个已选节点'),
                  value: _onlyAlive,
                  onChanged: (v) => setState(() => _onlyAlive = v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: content.isEmpty
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: content));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('已复制 ${targets.length} 个节点的 ${_format.title} 内容')),
                        );
                      },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('复制'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: content.isEmpty
                    ? null
                    : () async {
                        await NativeBridge.shareText(
                          content,
                          subject: 'Aggregator ${_format.title}',
                        );
                      },
                icon: const Icon(Icons.share_rounded, size: 18),
                label: const Text('分享'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: content.isEmpty
                    ? null
                    : () async {
                        try {
                          final saved = await NativeBridge.saveToDownloads(
                            filename: _format.defaultFilename,
                            content: content,
                            mimeType: _format.mimeType,
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('已保存到: $saved')),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('保存失败: $e')),
                            );
                          }
                        }
                      },
                icon: const Icon(Icons.download_rounded, size: 18),
                label: const Text('保存'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          '输出预览',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.4)),
          ),
          child: SelectableText(
            content.isEmpty ? '暂无可导出的节点，请先添加订阅或取消“仅导出测速可用节点”。' : previewLines,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
