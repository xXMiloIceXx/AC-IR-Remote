import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/remote_model.dart';
import 'panasonic_protocol.dart';

class RemoteRepository {
  static const String _prefSelectedBrand = 'selected_brand_id';
  static const String _prefSelectedPanasonic = 'selected_panasonic_id';
  static const String _prefSelectedMitsubishi = 'selected_mitsubishi_id';

  AcBrand _currentBrand = AcBrand.panasonic;
  final Map<String, RemoteData> _panasonicRemotes = {};
  final Map<String, MitsubishiRemoteData> _mitsubishiRemotes = {};

  String _currentPanasonicId = 'remote_10';
  String _currentMitsubishiId = 'AC1';

  // Independent device states for each brand
  final Map<AcBrand, AcDeviceState> _deviceStates = {
    AcBrand.panasonic: AcDeviceState(
      isPowerOn: true,
      mode: AcMode.cool,
      fan: 0,
      temp: 24,
      swing: AcSwing.auto,
      customRoom: '客厅',
    ),
    AcBrand.mitsubishi: AcDeviceState(
      isPowerOn: false,
      mode: AcMode.cool,
      fan: 0,
      temp: 26,
      swing: AcSwing.auto,
      customRoom: '主卧',
    ),
  };

  AcBrand get currentBrand => _currentBrand;
  Map<String, RemoteData> get panasonicRemotes => _panasonicRemotes;
  Map<String, MitsubishiRemoteData> get mitsubishiRemotes => _mitsubishiRemotes;

  String get currentRemoteId => _currentBrand == AcBrand.panasonic
      ? _currentPanasonicId
      : _currentMitsubishiId;

  String get currentModelDisplayName {
    if (_currentBrand == AcBrand.panasonic) {
      final r = _panasonicRemotes[_currentPanasonicId];
      final isTen = _currentPanasonicId == 'remote_10';
      return '${r?.displayName ?? _currentPanasonicId}${isTen ? ' ★ (完整支持)' : ''}';
    } else {
      final r = _mitsubishiRemotes[_currentMitsubishiId];
      return r?.displayName ?? _currentMitsubishiId;
    }
  }

  RemoteData? get currentPanasonicRemote => _panasonicRemotes[_currentPanasonicId];
  MitsubishiRemoteData? get currentMitsubishiRemote => _mitsubishiRemotes[_currentMitsubishiId];

  // Active brand's state getters
  AcDeviceState get currentState => _deviceStates[_currentBrand]!;
  bool get isPowerOn => currentState.isPowerOn;
  AcMode get currentMode => currentState.mode;
  int get currentFan => currentState.fan;
  int get currentTemp => currentState.temp;
  AcSwing get currentSwing => currentState.swing;
  String get currentRoom => currentState.customRoom.isNotEmpty
      ? currentState.customRoom
      : _currentBrand.defaultRoomName;

  AcDeviceState getStateFor(AcBrand brand) => _deviceStates[brand]!;
  bool isPowerOnFor(AcBrand brand) => _deviceStates[brand]!.isPowerOn;

  String getStatusSummaryFor(AcBrand brand) {
    final s = _deviceStates[brand]!;
    if (s.isPowerOn) {
      return '● 运行中 ${s.temp}°C ${s.mode.labelZh}';
    } else {
      return '○ 待机关机 OFF';
    }
  }

  bool get isDiscreteModel {
    if (_currentBrand == AcBrand.mitsubishi) {
      return currentMitsubishiRemote?.isDiscrete ?? false;
    }
    return false;
  }

  int get maxTemp {
    if (_currentBrand == AcBrand.panasonic) {
      return currentPanasonicRemote?.maxTemp ?? 30;
    } else {
      return currentMitsubishiRemote?.tempRange.lastOrNull ?? 30;
    }
  }

  int get minTemp {
    if (_currentBrand == AcBrand.mitsubishi) {
      return currentMitsubishiRemote?.tempRange.firstOrNull ?? 16;
    }
    return 16;
  }

  bool get supportsSwing {
    if (_currentBrand == AcBrand.panasonic) {
      return _currentPanasonicId == 'remote_10';
    } else {
      return currentMitsubishiRemote?.hasSwing ?? false;
    }
  }

  int get availableFanCount {
    if (_currentBrand == AcBrand.panasonic) {
      return _currentPanasonicId == 'remote_10' ? 4 : (currentPanasonicRemote?.fanSpeeds ?? 3);
    } else {
      if (isDiscreteModel) return 4;
      final fans = currentMitsubishiRemote?.fans ?? ['1', '2', '3', 'A'];
      return fans.length;
    }
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final brandId = prefs.getString(_prefSelectedBrand) ?? 'panasonic';
    _currentBrand = AcBrand.fromId(brandId);
    _currentPanasonicId = prefs.getString(_prefSelectedPanasonic) ?? 'remote_10';
    _currentMitsubishiId = prefs.getString(_prefSelectedMitsubishi) ?? 'AC1';

    // Restore independent device states
    for (final brand in AcBrand.values) {
      final prefix = brand.id;
      final defaultPower = brand == AcBrand.panasonic ? true : false;
      final defaultTemp = brand == AcBrand.panasonic ? 24 : 26;
      final defaultRoom = brand == AcBrand.panasonic ? '客厅' : '主卧';

      final power = prefs.getBool('${prefix}_power') ?? defaultPower;
      final modeId = prefs.getInt('${prefix}_mode') ?? 0;
      final fan = prefs.getInt('${prefix}_fan') ?? 0;
      final temp = prefs.getInt('${prefix}_temp') ?? defaultTemp;
      final swingIdx = prefs.getInt('${prefix}_swing') ?? 0;
      final room = prefs.getString('${prefix}_room') ?? defaultRoom;

      _deviceStates[brand] = AcDeviceState(
        isPowerOn: power,
        mode: AcMode.fromId(modeId),
        fan: fan,
        temp: temp,
        swing: AcSwing.values[swingIdx.clamp(0, AcSwing.values.length - 1)],
        customRoom: room,
      );
    }

    // 1. Load Panasonic Database
    try {
      final jsonStr = await rootBundle.loadString('assets/all_remotes.json');
      final Map<String, dynamic> data = json.decode(jsonStr) as Map<String, dynamic>;
      data.forEach((id, content) {
        if (content is Map<String, dynamic>) {
          _panasonicRemotes[id] = RemoteData.fromJson(id, content);
        }
      });
    } catch (_) {}

    // 2. Load Mitsubishi Database
    try {
      final jsonStr = await rootBundle.loadString('assets/mitsubishi_remotes.json');
      final Map<String, dynamic> data = json.decode(jsonStr) as Map<String, dynamic>;
      data.forEach((id, content) {
        if (content is Map<String, dynamic>) {
          _mitsubishiRemotes[id] = MitsubishiRemoteData.fromJson(id, content);
        }
      });
    } catch (_) {}

    if (!_panasonicRemotes.containsKey(_currentPanasonicId)) {
      _currentPanasonicId = _panasonicRemotes.keys.firstOrNull ?? 'remote_10';
    }
    if (!_mitsubishiRemotes.containsKey(_currentMitsubishiId)) {
      _currentMitsubishiId = _mitsubishiRemotes.keys.firstOrNull ?? 'AC1';
    }
  }

  Future<void> selectBrand(AcBrand brand) async {
    _currentBrand = brand;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefSelectedBrand, brand.id);
  }

  Future<void> selectRemote(String remoteId) async {
    final prefs = await SharedPreferences.getInstance();
    if (_currentBrand == AcBrand.panasonic) {
      if (_panasonicRemotes.containsKey(remoteId)) {
        _currentPanasonicId = remoteId;
        await prefs.setString(_prefSelectedPanasonic, remoteId);
      }
    } else {
      if (_mitsubishiRemotes.containsKey(remoteId)) {
        _currentMitsubishiId = remoteId;
        await prefs.setString(_prefSelectedMitsubishi, remoteId);
      }
    }
  }

  Future<void> setPower(bool on) async {
    currentState.isPowerOn = on;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${_currentBrand.id}_power', on);
  }

  Future<void> setMode(AcMode mode) async {
    currentState.mode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${_currentBrand.id}_mode', mode.id);
  }

  Future<void> setFan(int fan) async {
    currentState.fan = fan;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${_currentBrand.id}_fan', fan);
  }

  Future<void> setTemp(int temp) async {
    currentState.temp = temp.clamp(minTemp, maxTemp);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${_currentBrand.id}_temp', currentState.temp);
  }

  Future<void> setSwing(AcSwing swing) async {
    currentState.swing = swing;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${_currentBrand.id}_swing', AcSwing.values.indexOf(swing));
  }

  Future<void> setRoomName(String room) async {
    currentState.customRoom = room;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${_currentBrand.id}_room', room);
  }

  /// Get IR Signal (Pronto Hex or Raw) for current state
  IrSignal? getCurrentIrSignal({bool? powerOverride, String? actionKey}) {
    final effectivePower = powerOverride ?? isPowerOn;
    final s = currentState;

    // --- PANASONIC ---
    if (_currentBrand == AcBrand.panasonic) {
      if (_currentPanasonicId == 'remote_10') {
        final pronto = PanasonicProtocol.buildProntoHex(
          power: effectivePower,
          modeId: s.mode.id,
          temp: s.temp,
          fanIndex: s.fan,
          swing: s.swing,
        );
        return IrSignal.pronto(pronto);
      }

      final remote = currentPanasonicRemote;
      if (remote == null) return null;

      if (!effectivePower) {
        return IrSignal.pronto(remote.powerOff);
      }
      if (powerOverride == true && remote.powerOn.isNotEmpty) {
        return IrSignal.pronto(remote.powerOn);
      }

      int modeVal = s.mode.id;
      int fanVal = s.fan;
      int tempVal = s.temp;

      if (modeVal == AcMode.fan.id || modeVal == AcMode.dry.id) {
        tempVal = -1;
      }

      String? code = remote.getIrCode(mode: modeVal, fan: fanVal, temp: tempVal);
      code ??= remote.getIrCode(mode: modeVal, fan: -1, temp: tempVal) ??
            remote.getIrCode(mode: modeVal, fan: 0, temp: tempVal);

      return code != null ? IrSignal.pronto(code) : null;
    }

    // --- MITSUBISHI ---
    final mRemote = currentMitsubishiRemote;
    if (mRemote == null) return null;

    if (actionKey != null) {
      return mRemote.getSignal(actionKey);
    }

    if (!effectivePower) {
      return mRemote.getSignal('PowerOff');
    }

    // If turning on with explicit power button press
    if (powerOverride == true && mRemote.commands.containsKey('PowerOn')) {
      return mRemote.getSignal('PowerOn');
    }

    // Discrete models: AC1, AC3
    if (mRemote.isDiscrete) {
      final tempKey = 'T_${s.temp}';
      return mRemote.getSignal(tempKey) ?? mRemote.getSignal('PowerOn');
    }

    // State models: AC2, AC4 - AC21
    final swingCode = (s.swing == AcSwing.auto && mRemote.hasSwing) ? 'S' : 'F';
    String fanCode;
    switch (s.fan) {
      case 0:
        fanCode = '1';
        break;
      case 1:
        fanCode = '2';
        break;
      case 2:
        fanCode = mRemote.fans.contains('3') ? '3' : '2';
        break;
      default:
        fanCode = 'A';
    }

    final modeCode = s.mode == AcMode.heat ? 'H' : 'C';
    final stateKey = '${s.temp}_${swingCode}_${fanCode}_$modeCode';

    var signal = mRemote.getSignal(stateKey);
    if (signal != null) return signal;

    // Fallback: try fixed swing
    if (swingCode == 'S') {
      signal = mRemote.getSignal('${s.temp}_F_${fanCode}_$modeCode');
      if (signal != null) return signal;
    }

    // Fallback: try Auto fan
    signal = mRemote.getSignal('${s.temp}_F_A_$modeCode');
    if (signal != null) return signal;

    // Fallback: PowerOn
    return mRemote.getSignal('PowerOn');
  }

  /// Get discrete action command signal for discrete models (AC1, AC3)
  IrSignal? getDiscreteFanSignal(int fanIndex) {
    if (_currentBrand != AcBrand.mitsubishi) return null;
    final mRemote = currentMitsubishiRemote;
    if (mRemote == null) return null;

    final key = switch (fanIndex) {
      0 => 'FAN_LOW',
      1 => 'FAN_MED',
      2 => 'FAN_HIGH',
      _ => 'FAN_AUTO',
    };
    return mRemote.getSignal(key);
  }
}
