import 'package:flutter_test/flutter_test.dart';
import 'package:panasonic_ir_remote/models/remote_model.dart';

void main() {
  test('RemoteData correctly looks up IR codes', () {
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
}
