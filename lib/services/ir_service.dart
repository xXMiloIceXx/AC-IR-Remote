import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/remote_model.dart';

class IrService {
  static const MethodChannel _channel = MethodChannel('com.xxjsxx.acremote/ir');

  /// Check if the Android device has an infrared emitter.
  static Future<bool> hasIrEmitter() async {
    try {
      final bool? result = await _channel.invokeMethod<bool>('hasIrEmitter');
      return result ?? false;
    } catch (e) {
      debugPrint('[IrService] hasIrEmitter error: $e');
      return false;
    }
  }

  /// Transmit an [IrSignal] (dispatches Pronto Hex or raw timing pattern).
  static Future<bool> transmit(IrSignal signal) async {
    if (signal.kind == IrSignalKind.pronto) {
      final hex = signal.prontoHex;
      if (hex == null || hex.isEmpty) {
        throw Exception('Pronto Hex code is empty');
      }
      return transmitPronto(hex);
    }
    return transmitRaw(
      frequency: signal.frequency,
      mainframe: signal.mainframe,
      pattern: signal.pattern,
    );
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

  /// Transmit raw pulse/space microsecond durations at given carrier frequency (Hz).
  static Future<bool> transmitRaw({
    required int frequency,
    List<int>? pattern,
    String? mainframe,
  }) async {
    try {
      final bool? result = await _channel.invokeMethod<bool>('transmitRaw', {
        'frequency': frequency,
        if (pattern != null) 'pattern': pattern,
        if (mainframe != null) 'mainframe': mainframe,
      });
      return result ?? false;
    } on PlatformException catch (e) {
      throw Exception('IR Transmit Error: ${e.message}');
    }
  }
}
