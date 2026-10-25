import 'package:flutter_test/flutter_test.dart';
import 'package:panasonic_ir_remote/models/remote_model.dart';

void main() {
  test('RemoteData correctly looks up Panasonic Pronto codes', () {
    final remote = RemoteData(
      id: 'remote_10',
      displayName: 'Panasonic 型号 #10',
      fanSpeeds: 3,
      maxTemp: 30,
      hasMode4: true,
      powerOn: '0000 0073 ...',
      powerOff: '0000 0073 ...',
      codes: {
        '0_0_24': '0000 0073 mock cool 24',
        '1_1_22': '0000 0073 mock heat 22',
        '2_0_-1': '0000 0073 mock fan',
      },
    );

    expect(remote.getIrCode(mode: 0, fan: 0, temp: 24), '0000 0073 mock cool 24');
    expect(remote.getIrCode(mode: 1, fan: 1, temp: 22), '0000 0073 mock heat 22');
    expect(remote.getIrCode(mode: 2, fan: 0, temp: -1), '0000 0073 mock fan');
    expect(remote.getIrCode(mode: 0, fan: 0, temp: 18), isNull);
  });

  test('MitsubishiRemoteData correctly parses and retrieves raw signals', () {
    final mitsubishi = MitsubishiRemoteData(
      id: 'AC4',
      displayName: '三菱 Mitsubishi AC4',
      isDiscrete: false,
      tempRange: [16, 30],
      modes: ['C', 'H'],
      fans: ['1', '2', '3', 'A'],
      hasSwing: true,
      commands: {
        'PowerOn': [38167, '3354, 1664, 416, 1248'],
        'PowerOff': [38167, '3354, 1664, 416, 416'],
        '24_S_A_C': [38167, '3354, 1664, 416, 1248, 416, 416'],
      },
    );

    final signalOn = mitsubishi.getSignal('PowerOn');
    expect(signalOn, isNotNull);
    expect(signalOn!.kind, IrSignalKind.raw);
    expect(signalOn.frequency, 38167);
    expect(signalOn.mainframe, '3354, 1664, 416, 1248');

    final signalState = mitsubishi.getSignal('24_S_A_C');
    expect(signalState, isNotNull);
    expect(signalState!.frequency, 38167);

    expect(mitsubishi.getSignal('NON_EXISTENT'), isNull);
  });

  test('AcBrand enum parses brand ids correctly', () {
    expect(AcBrand.fromId('panasonic'), AcBrand.panasonic);
    expect(AcBrand.fromId('mitsubishi'), AcBrand.mitsubishi);
    expect(AcBrand.fromId('unknown'), AcBrand.panasonic);
  });

  test('AcDeviceState maintains independent state per air conditioner', () {
    final panasonicState = AcDeviceState(
      isPowerOn: true,
      mode: AcMode.cool,
      fan: 1,
      temp: 24,
      swing: AcSwing.auto,
      customRoom: '客厅',
    );

    final mitsubishiState = AcDeviceState(
      isPowerOn: false,
      mode: AcMode.heat,
      fan: 0,
      temp: 26,
      swing: AcSwing.mid,
      customRoom: '主卧',
    );

    expect(panasonicState.isPowerOn, isTrue);
    expect(mitsubishiState.isPowerOn, isFalse);
    expect(panasonicState.temp, 24);
    expect(mitsubishiState.temp, 26);

    // Modifying panasonic does not mutate mitsubishi
    panasonicState.temp = 22;
    expect(panasonicState.temp, 22);
    expect(mitsubishiState.temp, 26);
  });
}
