import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ac_ir_remote/l10n/app_localizations.dart';
import 'package:ac_ir_remote/models/remote_model.dart';
import 'package:ac_ir_remote/services/protocols/panasonic_protocol.dart';
import 'package:ac_ir_remote/services/remote_repository.dart';
import 'package:ac_ir_remote/services/protocols/ac_ir_encoder.dart';
import 'package:ac_ir_remote/services/protocols/daikin_protocol.dart';
import 'package:ac_ir_remote/services/protocols/gree_protocol.dart';
import 'package:ac_ir_remote/services/protocols/haier_protocol.dart';
import 'package:ac_ir_remote/services/protocols/lg_protocol.dart';
import 'package:ac_ir_remote/services/protocols/midea_coolix_protocol.dart';
import 'package:ac_ir_remote/services/protocols/mitsubishi_protocol.dart';
import 'package:ac_ir_remote/services/protocols/protocol_registry.dart';
import 'package:ac_ir_remote/services/protocols/samsung_protocol.dart';
import 'package:ac_ir_remote/services/protocols/sharp_hitachi_tcl.dart';
import 'package:ac_ir_remote/ui/brand_picker_sheet.dart';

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

  test('AcBrand enum parses all registered brand ids correctly', () {
    expect(AcBrand.fromId('panasonic'), AcBrand.panasonic);
    expect(AcBrand.fromId('daikin'), AcBrand.daikin);
    expect(AcBrand.fromId('mitsubishi'), AcBrand.mitsubishi);
    expect(AcBrand.fromId('midea'), AcBrand.midea);
    expect(AcBrand.fromId('gree'), AcBrand.gree);
    expect(AcBrand.fromId('lg'), AcBrand.lg);
    expect(AcBrand.fromId('haier'), AcBrand.haier);
    expect(AcBrand.fromId('samsung'), AcBrand.samsung);
    expect(AcBrand.fromId('sharp'), AcBrand.sharp);
    expect(AcBrand.fromId('hitachi'), AcBrand.hitachi);
    expect(AcBrand.fromId('tcl'), AcBrand.tcl);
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
    panasonicState.temp = 22;
    expect(panasonicState.temp, 22);
    expect(mitsubishiState.temp, 26);
  });

  group('ProtocolRegistry & IR encoders', () {
    final sampleState = AcDeviceState(
      isPowerOn: true,
      mode: AcMode.cool,
      fan: 1,
      temp: 24,
      swing: AcSwing.auto,
    );

    test('Every registered encoder emits even raw pattern or valid Pronto Hex', () {
      for (final encoder in ProtocolRegistry.all) {
        final signal = encoder.encode(sampleState, powerOverride: true);
        if (signal.kind == IrSignalKind.raw) {
          expect(signal.pattern, isNotNull, reason: '${encoder.id} missing pattern');
          expect(signal.pattern!.length % 2, 0, reason: '${encoder.id} pattern must be even length');
          expect(signal.pattern!.isNotEmpty, isTrue, reason: '${encoder.id} pattern empty');
        } else {
          final tokens = signal.prontoHex!.trim().split(RegExp(r'\s+'));
          expect(tokens.length, greaterThan(4), reason: '${encoder.id} Pronto too short');
          expect((tokens.length - 4) % 2, 0, reason: '${encoder.id} Pronto burst pairs must be even');
        }
      }
    });

    test('Daikin ARC433, 152, and 216 checksums match sum & 0xFF', () {
      final arc433 = DaikinArc433Encoder().buildFrames(sampleState);
      expect(arc433.length, 3);
      for (final f in arc433) {
        expect(f.last, AcIrEncoder.sumChecksum(f));
      }

      final d152 = Daikin152Encoder().buildFrame(sampleState);
      expect(d152.length, 19);
      expect(d152.last, AcIrEncoder.sumChecksum(d152));

      final d216 = Daikin216Encoder().buildFrames(sampleState);
      expect(d216.length, 2);
      for (final f in d216) {
        expect(f.last, AcIrEncoder.sumChecksum(f));
      }
    });

    test('Panasonic 19B, 27B, and 32B checksums are valid', () {
      final p19 = Panasonic19ByteEncoder().buildFrame(sampleState);
      expect(p19.length, 19);
      expect(p19.last, AcIrEncoder.sumChecksum(p19));

      final p27 = Panasonic27ByteEncoder().buildFrames(sampleState);
      expect(p27.length, 2);
      expect(p27[0].length, 8);
      expect(p27[1].length, 19);
      expect(p27[1].last, AcIrEncoder.sumChecksum(p27[1]));

      final p32 = Panasonic32BitEncoder().buildFrame(sampleState);
      expect(p32.length, 4);
      expect(p32.last, AcIrEncoder.sumChecksum(p32));
    });

    test('Mitsubishi 112-bit encodes Byte7 = 31 - temp and valid checksums', () {
      final m112 = Mitsubishi112Encoder().buildFrame(sampleState);
      expect(m112.length, 14);
      expect(m112[7], 31 - 24);
      expect(m112.last, AcIrEncoder.sumChecksum(m112));

      final m136 = Mitsubishi136Encoder().buildFrame(sampleState);
      expect(m136.length, 17);
      expect(m136.last, AcIrEncoder.sumChecksum(m136));
    });

    test('Coolix complement bytes and Midea 48-bit checksum are valid', () {
      final coolix = Coolix24Encoder().buildFrame(sampleState);
      expect(coolix.length, 6);
      expect(coolix[3], (~coolix[0]) & 0xFF);
      expect(coolix[4], (~coolix[1]) & 0xFF);
      expect(coolix[5], (~coolix[2]) & 0xFF);

      final midea48 = Midea48Encoder().buildFrame(sampleState);
      expect(midea48.length, 6);
      expect(midea48.last, AcIrEncoder.sumChecksum(midea48));
    });

    test('Gree, LG, Haier, Samsung, Sharp, Hitachi, TCL checksums are valid', () {
      final gree = GreeYacEncoder().buildFrame(sampleState);
      expect(gree.length, 8);
      final expectedGreeCks = GreeYacEncoder.computeChecksum(
        mode: 1,
        power: true,
        tempOffset: 24 - 16,
        b4: gree[4],
      );
      expect((gree[7] >> 4) & 0x0F, expectedGreeCks);

      final lgNibbles = Lg28BitEncoder().buildNibbles(sampleState);
      expect(lgNibbles.length, 7);
      expect(lgNibbles[6], (lgNibbles[2] + lgNibbles[3] + lgNibbles[4] + lgNibbles[5]) & 0x0F);

      final haier = HaierYrw02Encoder().buildFrame(sampleState);
      expect(haier.length, 14);
      expect(haier.last, AcIrEncoder.sumChecksum(haier));

      final samsungNormal = SamsungAcEncoder().buildSections(sampleState);
      expect(samsungNormal.length, 2);
      final samsungPower = SamsungAcEncoder().buildSections(sampleState, powerOverride: true);
      expect(samsungPower.length, 3);
      for (final section in samsungPower) {
        expect((section[1] >> 4) & 0x0F, SamsungAcEncoder.computeSectionChecksum(section));
      }

      final sharp = SharpAcEncoder().buildFrame(sampleState);
      expect(sharp.length, 13);
      expect((sharp[12] >> 4) & 0x0F, SharpAcEncoder.computeChecksum(sharp));

      final hitachi = HitachiAcEncoder().buildFrame(sampleState);
      expect(hitachi.length, 13);
      expect(hitachi.last, AcIrEncoder.sumChecksum(hitachi));

      final tcl = TclAcEncoder().buildFrame(sampleState);
      expect(tcl.length, 14);
      expect(tcl.last, AcIrEncoder.sumChecksum(tcl));
    });
  });

  group('AppStrings locale seeder & brand search', () {
    test('All 3 Malaysian languages seed non-empty labels for brands, modes, and swings', () {
      for (final lang in AppLanguage.values) {
        final s = AppStrings(lang);
        expect(s.tr('picker_title'), isNotEmpty);
        expect(s.tr('auto_match_btn'), isNotEmpty);
        expect(s.quickRooms, isNotEmpty);
        for (final brand in AcBrand.values) {
          expect(s.brandName(brand), isNotEmpty);
          expect(s.brandShortName(brand), isNotEmpty);
          expect(s.defaultRoom(brand), isNotEmpty);
        }
        for (final mode in AcMode.values) {
          expect(s.modeLabel(mode), isNotEmpty);
        }
        for (final swing in AcSwing.values) {
          expect(s.swingLabel(swing), isNotEmpty);
        }
      }
    });

    test('matchesBrandQuery matches English, Chinese, room alias, and OEM keywords', () {
      expect(AppStrings.matchesBrandQuery(AcBrand.daikin, '大金'), isTrue);
      expect(AppStrings.matchesBrandQuery(AcBrand.daikin, 'DAIK'), isTrue);
      expect(AppStrings.matchesBrandQuery(AcBrand.midea, 'toshiba'), isTrue);
      expect(AppStrings.matchesBrandQuery(AcBrand.midea, 'carrier'), isTrue);
      expect(AppStrings.matchesBrandQuery(AcBrand.panasonic, 'national'), isTrue);
      expect(AppStrings.matchesBrandQuery(AcBrand.gree, '客厅', customRoom: '客厅'), isTrue);
      expect(AppStrings.matchesBrandQuery(AcBrand.lg, 'samsung'), isFalse);
    });
  });

  group('Protocol boundary & power-off cases', () {
    test('Coolix, LG, and Samsung emit valid power-off frames and clamp out-of-range temps', () {
      final lowState = AcDeviceState(
        isPowerOn: true,
        mode: AcMode.cool,
        fan: 0,
        temp: 5,
        swing: AcSwing.auto,
      );
      final highState = AcDeviceState(
        isPowerOn: true,
        mode: AcMode.heat,
        fan: 2,
        temp: 50,
        swing: AcSwing.mid,
      );

      final coolixOff = Coolix24Encoder().buildFrame(lowState, powerOverride: false);
      expect(coolixOff, const [0xB2, 0x7B, 0xE0, 0x4D, 0x84, 0x1F]);

      final lgOff = Lg28BitEncoder().buildNibbles(lowState, powerOverride: false);
      expect(lgOff, const [0x8, 0x8, 0xC, 0x0, 0x0, 0x5, 0x1]);

      final samsungOff = SamsungAcEncoder().buildSections(highState, powerOverride: false);
      expect(samsungOff.length, 3);
      expect(samsungOff[2].last, 0xC0);

      final daikinLow = DaikinArc433Encoder().buildFrames(lowState)[2];
      expect(daikinLow[6], 18 * 2);
      final daikinHigh = DaikinArc433Encoder().buildFrames(highState)[2];
      expect(daikinHigh[6], 32 * 2);
    });

    test('Encoders expose accurate capability flags for fan temp and swing', () {
      final p19 = Panasonic19ByteEncoder();
      expect(p19.supportsTempInFanMode, isFalse);
      expect(p19.supportedSwings, AcSwing.values);

      final p27 = Panasonic27ByteEncoder();
      expect(p27.supportsTempInFanMode, isFalse);
      expect(p27.supportedSwings, AcSwing.values);

      final p32 = Panasonic32BitEncoder();
      expect(p32.supportsSwing, isFalse);

      final daikin = DaikinArc433Encoder();
      expect(daikin.supportsTempInFanMode, isTrue);
      expect(daikin.supportedSwings, const [AcSwing.auto, AcSwing.mid]);
    });
  });

  group('RemoteRepository', () {
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
    });

    test('Leaves uncustomized room empty for dynamic i18n and clamps temp/fan bounds', () async {
      final repo = RemoteRepository();
      await repo.init();

      expect(repo.getStateFor(AcBrand.panasonic).customRoom, isEmpty);
      expect(repo.getStateFor(AcBrand.daikin).customRoom, isEmpty);

      await repo.setTemp(99);
      expect(repo.currentTemp, repo.maxTemp);
      await repo.setTemp(-10);
      expect(repo.currentTemp, repo.minTemp);

      await repo.setFan(99);
      expect(repo.currentFan, repo.availableFanCount - 1);
      await repo.setFan(-5);
      expect(repo.currentFan, 0);

      expect(() => repo.panasonicRemotes.clear(), throwsUnsupportedError);
    });

    test('Static Panasonic remote with empty powerOff returns null signal', () async {
      final repo = RemoteRepository();
      await repo.init();

      final signal = repo.getSignalForRemote(
        'non_existent_id',
        AcDeviceState(
          isPowerOn: false,
          mode: AcMode.cool,
          fan: 0,
          temp: 24,
          swing: AcSwing.auto,
        ),
        powerOverride: false,
      );
      expect(signal, isNull);
    });
  });

  group('BrandPickerSheet widget tests', () {
    testWidgets('Renders all brands and filters by OEM alias', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await AppLocaleController.instance.setLanguage(AppLanguage.en);

      final repo = RemoteRepository();
      await tester.runAsync(() => repo.init());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BrandPickerSheet(repository: repo),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('11/11'), findsOneWidget);
      expect(find.text('Panasonic'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'toshiba');
      await tester.pumpAndSettle();

      expect(find.text('1/11'), findsOneWidget);
      expect(find.text('Midea'), findsOneWidget);
      expect(find.text('Panasonic'), findsNothing);
    });
  });
}
