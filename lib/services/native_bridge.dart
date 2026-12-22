import 'package:flutter/services.dart';

class NativeBridge {
  static const MethodChannel _channel = MethodChannel('com.aggregator.app/native');

  static Future<String> getAppDataDir() async {
    final path = await _channel.invokeMethod<String>('getAppDataDir');
    return path ?? '';
  }

  static Future<void> shareText(String text, {String subject = 'Aggregator 订阅导出'}) async {
    await _channel.invokeMethod('shareText', {
      'text': text,
      'subject': subject,
    });
  }

  static Future<String> saveToDownloads({
    required String filename,
    required String content,
    String mimeType = 'text/plain',
  }) async {
    final savedPath = await _channel.invokeMethod<String>('saveToDownloads', {
      'filename': filename,
      'content': content,
      'mimeType': mimeType,
    });
    return savedPath ?? filename;
  }
}
