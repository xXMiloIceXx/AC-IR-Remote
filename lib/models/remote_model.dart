import 'package:flutter/material.dart';

enum AcBrand {
  panasonic(
    'panasonic',
    '松下 Panasonic',
    Icons.ac_unit_rounded,
    Color(0xFF0D6EFD),
    '客厅 · 松下空调',
  ),
  daikin(
    'daikin',
    '大金 Daikin',
    Icons.wind_power_rounded,
    Color(0xFF0097E6),
    '客厅 · 大金空调',
  ),
  mitsubishi(
    'mitsubishi',
    '三菱 Mitsubishi',
    Icons.air_rounded,
    Color(0xFFE50914),
    '主卧 · 三菱空调',
  ),
  midea(
    'midea',
    '美的 Midea',
    Icons.waves_rounded,
    Color(0xFF00A8FF),
    '卧室 · 美的空调',
  ),
  gree(
    'gree',
    '格力 Gree',
    Icons.ac_unit_rounded,
    Color(0xFF0066CC),
    '客厅 · 格力空调',
  ),
  lg(
    'lg',
    'LG 空调',
    Icons.mode_fan_off_rounded,
    Color(0xFFA50034),
    '次卧 · LG 空调',
  ),
  haier(
    'haier',
    '海尔 Haier',
    Icons.air_rounded,
    Color(0xFF005AAA),
    '书房 · 海尔空调',
  ),
  samsung(
    'samsung',
    '三星 Samsung',
    Icons.severe_cold_rounded,
    Color(0xFF1428A0),
    '主卧 · 三星空调',
  ),
  sharp(
    'sharp',
    '夏普 Sharp',
    Icons.bolt_rounded,
    Color(0xFFE60012),
    '次卧 · 夏普空调',
  ),
  hitachi(
    'hitachi',
    '日立 Hitachi',
    Icons.ac_unit_rounded,
    Color(0xFFD91E18),
    '书房 · 日立空调',
  ),
  tcl(
    'tcl',
    'TCL 空调',
    Icons.thermostat_rounded,
    Color(0xFFE31937),
    '卧室 · TCL 空调',
  );

  final String id;
  final String label;
  final IconData icon;
  final Color brandColor;
  final String defaultRoomName;

  const AcBrand(
    this.id,
    this.label,
    this.icon,
    this.brandColor,
    this.defaultRoomName,
  );

  static AcBrand fromId(String id) {
    return AcBrand.values.firstWhere(
      (b) => b.id == id,
      orElse: () => AcBrand.panasonic,
    );
  }
}

enum AcMode {
  cool(0, '制冷', 'Cool'),
  heat(1, '制热', 'Heat'),
  dry(3, '除湿', 'Dry'),
  auto(4, '自动', 'Auto'),
  fan(2, '送风', 'Fan');

  final int id;
  final String labelZh;
  final String labelEn;

  const AcMode(this.id, this.labelZh, this.labelEn);

  static AcMode fromId(int id) {
    return AcMode.values.firstWhere(
      (m) => m.id == id,
      orElse: () => AcMode.cool,
    );
  }
}

enum AcSwing {
  auto('自动摆风', 0xF),
  up('上风向', 0x1),
  mid('居中风向', 0x3),
  down('下风向', 0x5);

  final String label;
  final int value;
  const AcSwing(this.label, this.value);
}

enum IrSignalKind { pronto, raw }

class IrSignal {
  final IrSignalKind kind;
  final String? prontoHex;
  final int frequency;
  final String? mainframe;
  final List<int>? pattern;

  const IrSignal.pronto(this.prontoHex)
      : kind = IrSignalKind.pronto,
        frequency = 38000,
        mainframe = null,
        pattern = null;

  const IrSignal.raw({
    required this.frequency,
    this.mainframe,
    this.pattern,
  })  : kind = IrSignalKind.raw,
        prontoHex = null;
}

/// Independent state for each air conditioner / brand remote
class AcDeviceState {
  bool isPowerOn;
  AcMode mode;
  int fan;
  int temp;
  AcSwing swing;
  String customRoom;

  AcDeviceState({
    required this.isPowerOn,
    required this.mode,
    required this.fan,
    required this.temp,
    required this.swing,
    this.customRoom = '',
  });

  AcDeviceState clone() {
    return AcDeviceState(
      isPowerOn: isPowerOn,
      mode: mode,
      fan: fan,
      temp: temp,
      swing: swing,
      customRoom: customRoom,
    );
  }
}

class RemoteData {
  final String id;
  final String displayName;
  final int fanSpeeds;
  final int maxTemp;
  final bool hasMode4;
  final String powerOn;
  final String powerOff;
  final Map<String, String> codes;

  RemoteData({
    required this.id,
    required this.displayName,
    required this.fanSpeeds,
    required this.maxTemp,
    required this.hasMode4,
    required this.powerOn,
    required this.powerOff,
    required this.codes,
  });

  factory RemoteData.fromJson(String id, Map<String, dynamic> json) {
    final Map<String, dynamic> rawCodes = json['codes'] as Map<String, dynamic>? ?? {};
    final Map<String, String> codes = rawCodes.map(
      (key, value) => MapEntry(key, value.toString()),
    );

    return RemoteData(
      id: id,
      displayName: _formatDisplayName(id),
      fanSpeeds: json['fan_speeds'] as int? ?? 3,
      maxTemp: json['max_temp'] as int? ?? 30,
      hasMode4: json['has_mode4'] as bool? ?? true,
      powerOn: json['power_on'] as String? ?? '',
      powerOff: json['power_off'] as String? ?? '',
      codes: codes,
    );
  }

  static String _formatDisplayName(String id) {
    final numStr = id.replaceAll(RegExp(r'[^0-9]'), '');
    return '松下 Panasonic #$numStr';
  }

  /// Look up IR Pronto Hex string for given state
  String? getIrCode({
    required int mode,
    required int fan,
    required int temp,
  }) {
    // Exact key format: "${mode}_${fan}_${temp}"
    final key = '${mode}_${fan}_$temp';
    return codes[key];
  }
}
