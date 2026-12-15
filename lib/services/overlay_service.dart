import 'package:flutter/services.dart';

class OverlayService {
  static const MethodChannel _channel =
  MethodChannel('com.buggie/overlay');

  static Future<bool> requestPermission() async {
    return await _channel.invokeMethod<bool>(
      'requestOverlayPermission',
    ) ?? false;
  }

  static Future<bool> show() async {
    return await _channel.invokeMethod<bool>(
      'showTestOverlay',
    ) ?? false;
  }

  // 애벌레 수를 지정해서 오버레이 실행
  static Future<bool> showWithBugCount(int count) async {
    return await _channel.invokeMethod<bool>(
      'setOverlayBugCount',
      {'count': count},
    ) ?? false;
  }

  static Future<void> hide() async {
    await _channel.invokeMethod('hideOverlay');
  }
}