import '../../models/remote_model.dart';
import 'ac_ir_encoder.dart';

/// Mitsubishi Heavy / Electric 112-bit (14-byte) protocol.
/// Byte 7 encodes temperature as (31 - temp) & 0x0F.
class Mitsubishi112Encoder extends AcIrEncoder {
  static const int _hdrMark = 3450;
  static const int _hdrSpace = 1700;
  static const int _bitMark = 450;
  static const int _oneSpace = 1250;
  static const int _zeroSpace = 420;

  @override
  String get id => 'mitsubishi_112';

  @override
  AcBrand get brand => AcBrand.mitsubishi;

  @override
  String get displayName => '三菱 Mitsubishi 112-bit (14字节通用 ★)';

  @override
  int get maxTemp => 31;

  List<int> buildFrame(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    final temp = state.temp.clamp(minTemp, maxTemp);
    final mode = switch (state.mode) {
      AcMode.auto => 0x00,
      AcMode.heat => 0x08,
      AcMode.dry => 0x10,
      AcMode.cool => 0x18,
      AcMode.fan => 0x10,
    };
    final fan = switch (state.fan) {
      0 => 0x02,
      1 => 0x03,
      2 => 0x05,
      _ => 0x00,
    };
    final swing = state.swing == AcSwing.auto ? 0x38 : 0x00;

    final frame = <int>[
      0x23, 0xCB, 0x26, 0x01, 0x00,
      power ? 0x24 : 0x20,
      mode & 0xFF,
      (31 - temp) & 0x0F,
      (fan | swing) & 0xFF,
      0x00, 0x00, 0x00, 0x00,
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

/// Mitsubishi 136-bit (17-byte) protocol for newer inverter units.
class Mitsubishi136Encoder extends AcIrEncoder {
  static const int _hdrMark = 3324;
  static const int _hdrSpace = 1662;
  static const int _bitMark = 416;
  static const int _oneSpace = 1248;
  static const int _zeroSpace = 416;

  @override
  String get id => 'mitsubishi_136';

  @override
  AcBrand get brand => AcBrand.mitsubishi;

  @override
  String get displayName => '三菱 Mitsubishi 136-bit (17字节新款)';

  @override
  int get minTemp => 17;

  @override
  int get maxTemp => 30;

  List<int> buildFrame(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    final temp = state.temp.clamp(minTemp, maxTemp);
    final mode = switch (state.mode) {
      AcMode.fan => 0x00,
      AcMode.cool => 0x01,
      AcMode.heat => 0x02,
      AcMode.auto => 0x03,
      AcMode.dry => 0x05,
    };
    final fan = switch (state.fan) {
      0 => 0x00,
      1 => 0x01,
      2 => 0x02,
      _ => 0x00,
    };
    final swing = state.swing == AcSwing.auto ? 0x0C : 0x00;

    final frame = <int>[
      0x23, 0xCB, 0x26, 0x21, 0x00,
      power ? 0x40 : 0x00,
      (((temp - 17) & 0x0F) << 4) | (mode & 0x0F),
      ((fan & 0x03) << 1) | swing,
      0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
      0x00,
    ];
    frame[16] = AcIrEncoder.sumChecksum(frame);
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
