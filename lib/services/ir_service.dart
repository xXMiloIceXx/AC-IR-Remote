import 'package:flutter/services.dart';

class IrService {
  static const MethodChannel _channel = MethodChannel('com.xxjsxx.panasonic/ir');

  /// Check if the Android device has an infrared emitter.
  static Future<bool> hasIrEmitter() async {
    try {
      final bool? result = await _channel.invokeMethod<bool>('hasIrEmitter');
      return result ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Transmit a Pronto Hex string.
  static Future<bool> transmitPronto(String prontoHex) async {
    try {
      final bool? result = await _channel.invokeMethod<bool>('transmitPronto', {
        'code': prontoHex,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      throw Exception('IR Transmit Error: ${e.message}');
    }
  }
}
