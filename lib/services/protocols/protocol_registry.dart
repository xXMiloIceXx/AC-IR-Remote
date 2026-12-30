import '../../models/remote_model.dart';
import 'panasonic_protocol.dart';
import 'ac_ir_encoder.dart';
import 'daikin_protocol.dart';
import 'gree_protocol.dart';
import 'haier_protocol.dart';
import 'lg_protocol.dart';
import 'midea_coolix_protocol.dart';
import 'mitsubishi_protocol.dart';
import 'samsung_protocol.dart';
import 'sharp_hitachi_tcl.dart';

/// Central registry for all pure-Dart AC IR protocol encoders.
class ProtocolRegistry {
  static final List<AcIrEncoder> _encoders = [
    // Panasonic
    Panasonic19ByteEncoder(),
    Panasonic27ByteEncoder(),
    Panasonic32BitEncoder(),
    // Daikin
    DaikinArc433Encoder(),
    Daikin152Encoder(),
    Daikin216Encoder(),
    // Mitsubishi
    Mitsubishi112Encoder(),
    Mitsubishi136Encoder(),
    // Midea / Coolix / Toshiba / Carrier
    Coolix24Encoder(),
    Midea48Encoder(),
    // Gree
    GreeYacEncoder(),
    // LG
    Lg28BitEncoder(),
    // Haier
    HaierYrw02Encoder(),
    // Samsung
    SamsungAcEncoder(),
    // Sharp / Hitachi / TCL
    SharpAcEncoder(),
    HitachiAcEncoder(),
    TclAcEncoder(),
  ];

  static final Map<String, AcIrEncoder> _byId = {
    for (final encoder in _encoders) encoder.id: encoder,
  };

  static List<AcIrEncoder> get all => List.unmodifiable(_encoders);

  static Map<String, AcIrEncoder> get byId => Map.unmodifiable(_byId);

  static AcIrEncoder? getById(String id) => _byId[id];

  static List<AcIrEncoder> encodersForBrand(AcBrand brand) {
    return _encoders.where((e) => e.brand == brand).toList();
  }

  static String defaultIdForBrand(AcBrand brand) {
    final list = encodersForBrand(brand);
    if (list.isNotEmpty) return list.first.id;
    return 'remote_10';
  }
}
