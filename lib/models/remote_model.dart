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
