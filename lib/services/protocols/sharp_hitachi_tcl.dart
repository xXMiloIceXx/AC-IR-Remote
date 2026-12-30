import '../../models/remote_model.dart';
import 'ac_ir_encoder.dart';

/// Sharp AC 13-byte protocol with nibble XOR checksum in byte 12.
class SharpAcEncoder extends AcIrEncoder {
  static const int _hdrMark = 3800;
  static const int _hdrSpace = 1900;
  static const int _bitMark = 470;
  static const int _oneSpace = 1400;
  static const int _zeroSpace = 470;

  @override
  String get id => 'sharp_ac';

  @override
  AcBrand get brand => AcBrand.sharp;

  @override
  String get displayName => '夏普 Sharp (13字节通用 ★)';

  static int computeChecksum(List<int> frame) {
    int x = 0;
    for (int i = 0; i < 12; i++) {
      x ^= frame[i];
    }
    x ^= (frame[12] & 0x0F);
    return ((x ^ (x >> 4)) & 0x0F);
  }

  List<int> buildFrame(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    final temp = state.temp.clamp(minTemp, maxTemp);
    final mode = switch (state.mode) {
      AcMode.auto => 0,
      AcMode.heat => 1,
      AcMode.cool => 2,
      AcMode.dry => 3,
      AcMode.fan => 2,
    };
    final fan = switch (state.fan) {
      0 => 4,
      1 => 3,
      2 => 5,
      _ => 2,
    };

    final frame = <int>[
      0xAA,
      0x5A,
      0xCF,
      0x10,
      ((temp - 15) & 0x0F) | 0xC0,
      power ? 0x11 : 0x21,
      (mode & 0x03) | ((fan & 0x07) << 4),
      0x00,
      state.swing == AcSwing.auto ? 0x0F : 0x01,
      0x00,
      0x00,
      0x00,
      0x01,
    ];
    final cks = computeChecksum(frame);
    frame[12] = (cks << 4) | (frame[12] & 0x0F);
    return frame;
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final frame = buildFrame(state, powerOverride: powerOverride);
    final pulses = <int>[_hdrMark, _hdrSpace];
    AcIrEncoder.appendBytesLsb(
      pulses,
      frame,
      bitMark: _bitMark,
      oneSpace: _oneSpace,
      zeroSpace: _zeroSpace,
    );
    pulses.add(_bitMark);
    pulses.add(35000);
    return IrSignal.raw(frequency: 38000, pattern: AcIrEncoder.ensureEvenPattern(pulses));
  }
}

/// Hitachi AC 13-byte protocol with trailing sum checksum.
class HitachiAcEncoder extends AcIrEncoder {
  static const int _hdrMark = 3300;
  static const int _hdrSpace = 1700;
  static const int _bitMark = 400;
  static const int _oneSpace = 1250;
  static const int _zeroSpace = 500;

  @override
  String get id => 'hitachi_ac';

  @override
  AcBrand get brand => AcBrand.hitachi;

  @override
  String get displayName => '日立 Hitachi (13字节通用 ★)';

  @override
  int get maxTemp => 32;

  List<int> buildFrame(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    final temp = state.temp.clamp(minTemp, maxTemp);
    final mode = switch (state.mode) {
      AcMode.fan => 1,
      AcMode.cool => 3,
      AcMode.dry => 5,
      AcMode.heat => 6,
      AcMode.auto => 7,
    };
    final fan = switch (state.fan) {
      0 => 2,
      1 => 3,
      2 => 4,
      _ => 1,
    };

    final frame = <int>[
      0x80,
      0x08,
      0x0C,
      0x02,
      0xFD,
      ((temp & 0x3F) << 2),
      0x00,
      0x00,
      power ? 0xF1 : 0xE1,
      ((mode & 0x0F) | ((fan & 0x0F) << 4)),
      state.swing == AcSwing.auto ? 0x01 : 0x00,
      0x00,
      0x00,
    ];
    frame[12] = AcIrEncoder.sumChecksum(frame);
    return frame;
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final frame = buildFrame(state, powerOverride: powerOverride);
    final pulses = <int>[_hdrMark, _hdrSpace];
    AcIrEncoder.appendBytesMsb(
      pulses,
      frame,
      bitMark: _bitMark,
      oneSpace: _oneSpace,
      zeroSpace: _zeroSpace,
    );
    pulses.add(_bitMark);
    pulses.add(35000);
    return IrSignal.raw(frequency: 38000, pattern: AcIrEncoder.ensureEvenPattern(pulses));
  }
}

/// TCL / Daewoo 14-byte (112-bit) protocol with trailing sum checksum.
class TclAcEncoder extends AcIrEncoder {
  static const int _hdrMark = 3000;
  static const int _hdrSpace = 1650;
  static const int _bitMark = 500;
  static const int _oneSpace = 1050;
  static const int _zeroSpace = 325;

  @override
  String get id => 'tcl_ac';

  @override
  AcBrand get brand => AcBrand.tcl;

  @override
  String get displayName => 'TCL / Daewoo (14字节通用 ★)';

  @override
  int get maxTemp => 31;

  List<int> buildFrame(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    final temp = state.temp.clamp(minTemp, maxTemp);
    final mode = switch (state.mode) {
      AcMode.heat => 1,
      AcMode.dry => 2,
      AcMode.cool => 3,
      AcMode.fan => 7,
      AcMode.auto => 8,
    };
    final fan = switch (state.fan) {
      0 => 2,
      1 => 3,
      2 => 5,
      _ => 0,
    };

    final frame = <int>[
      0x23,
      0xCB,
      0x26,
      0x01,
      0x00,
      power ? 0x24 : 0x20,
      mode & 0x0F,
      (31 - temp) & 0x0F,
      (fan & 0x07) | (state.swing == AcSwing.auto ? 0x38 : 0x00),
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
    ];
    frame[13] = AcIrEncoder.sumChecksum(frame);
    return frame;
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final frame = buildFrame(state, powerOverride: powerOverride);
    final pulses = <int>[_hdrMark, _hdrSpace];
    AcIrEncoder.appendBytesLsb(
      pulses,
      frame,
      bitMark: _bitMark,
      oneSpace: _oneSpace,
      zeroSpace: _zeroSpace,
    );
    pulses.add(_bitMark);
    pulses.add(35000);
    return IrSignal.raw(frequency: 38000, pattern: AcIrEncoder.ensureEvenPattern(pulses));
  }
}
