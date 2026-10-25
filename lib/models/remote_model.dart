import 'package:flutter/material.dart';

enum AcBrand {
  panasonic('panasonic', '松下 Panasonic', Icons.ac_unit_rounded),
  mitsubishi('mitsubishi', '三菱 Mitsubishi', Icons.air_rounded);

  final String id;
  final String label;
  final IconData icon;

  const AcBrand(this.id, this.label, this.icon);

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

class MitsubishiRemoteData {
  final String id;
  final String displayName;
  final bool isDiscrete;
  final List<int> tempRange;
  final List<String> modes;
  final List<String> fans;
  final bool hasSwing;
  final Map<String, List<dynamic>> commands;

  MitsubishiRemoteData({
    required this.id,
    required this.displayName,
    required this.isDiscrete,
    required this.tempRange,
    required this.modes,
    required this.fans,
    required this.hasSwing,
    required this.commands,
  });

  factory MitsubishiRemoteData.fromJson(String id, Map<String, dynamic> json) {
    final Map<String, dynamic> rawCmds = json['commands'] as Map<String, dynamic>? ?? {};
    final Map<String, List<dynamic>> commands = rawCmds.map(
      (k, v) => MapEntry(k, v is List ? v : [38000, v.toString()]),
    );

    return MitsubishiRemoteData(
      id: id,
      displayName: json['displayName'] as String? ?? '三菱 Mitsubishi $id',
      isDiscrete: json['isDiscrete'] as bool? ?? false,
      tempRange: (json['tempRange'] as List<dynamic>?)?.map((e) => e as int).toList() ?? [16, 30],
      modes: (json['modes'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? ['C', 'H'],
      fans: (json['fans'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? ['1', '2', '3', 'A'],
      hasSwing: json['hasSwing'] as bool? ?? true,
      commands: commands,
    );
  }

  IrSignal? getSignal(String key) {
    final cmd = commands[key];
    if (cmd == null || cmd.length < 2) return null;
    final freq = cmd[0] is int ? cmd[0] as int : int.tryParse(cmd[0].toString()) ?? 38000;
    final mf = cmd[1].toString();
    return IrSignal.raw(frequency: freq, mainframe: mf);
  }
}
