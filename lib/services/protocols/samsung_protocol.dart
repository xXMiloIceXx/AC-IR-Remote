import '../../models/remote_model.dart';
import 'ac_ir_encoder.dart';

/// Samsung AC protocol: 14-byte normal control frame (2 x 7B) and 21-byte
/// extended frame (3 x 7B) when explicitly toggling power.
class SamsungAcEncoder extends AcIrEncoder {
  static const int _hdrMark = 690;
  static const int _hdrSpace = 17844;
  static const int _secMark = 3000;
  static const int _secSpace = 9000;
  static const int _bitMark = 500;
  static const int _oneSpace = 1500;
  static const int _zeroSpace = 500;
  static const int _secGap = 3000;

  @override
  String get id => 'samsung_ac';

  @override
  AcBrand get brand => AcBrand.samsung;

  @override
  String get displayName => '三星 Samsung (14/21字节智能款 ★)';

  static int computeSectionChecksum(List<int> section) {
    int zeroCount = 0;
    for (int i = 0; i < section.length; i++) {
      int byte = section[i];
      if (i == 1) {
        byte &= 0x0F;
      } else if (i == 2) {
        byte &= 0xF0;
      }
      for (int bit = 0; bit < 8; bit++) {
        if ((byte & (1 << bit)) == 0) {
          zeroCount++;
        }
      }
    }
    return zeroCount & 0x0F;
  }

  List<List<int>> buildSections(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    final temp = state.temp.clamp(minTemp, maxTemp);
    final mode = switch (state.mode) {
      AcMode.auto => 0,
      AcMode.cool => 1,
      AcMode.dry => 2,
      AcMode.fan => 3,
      AcMode.heat => 4,
    };
    final fan = switch (state.fan) {
      0 => 2, // Low
      1 => 4, // Med
      2 => 5, // High
      _ => 0, // Auto
    };

    final section1 = <int>[0x02, 0x92, 0x0F, 0x00, 0x00, 0x00, 0xF0];
    _applySectionChecksum(section1);

    final powerByte = power ? 0xF0 : 0xC0;
    final stateSection = <int>[
      0x01,
      0x02,
      0xFE,
      0x71,
      (((temp - 16) & 0x0F) << 4) | (state.swing == AcSwing.auto ? 0x0A : 0x0F),
      ((mode & 0x07) << 4) | ((fan & 0x07) << 1),
      powerByte,
    ];
    _applySectionChecksum(stateSection);

    if (powerOverride != null) {
      final extSection = <int>[
        0x01,
        0xD2,
        0x0F,
        0x00,
        0x00,
        0x00,
        power ? 0x01 : 0x00,
      ];
      _applySectionChecksum(extSection);
      return [section1, extSection, stateSection];
    }

    return [section1, stateSection];
  }

  void _applySectionChecksum(List<int> section) {
    final cks = computeSectionChecksum(section);
    section[1] = (section[1] & 0x0F) | ((cks & 0x0F) << 4);
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final sections = buildSections(state, powerOverride: powerOverride);
    final pulses = <int>[_hdrMark, _hdrSpace];

    for (int i = 0; i < sections.length; i++) {
      pulses.add(_secMark);
      pulses.add(_secSpace);
      AcIrEncoder.appendBytesLsb(
        pulses,
        sections[i],
        bitMark: _bitMark,
        oneSpace: _oneSpace,
        zeroSpace: _zeroSpace,
      );
      pulses.add(_bitMark);
      pulses.add(i < sections.length - 1 ? _secGap : 35000);
    }

    return IrSignal.raw(frequency: 38000, pattern: AcIrEncoder.ensureEvenPattern(pulses));
  }
}
