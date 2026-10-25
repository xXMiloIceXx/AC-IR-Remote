import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/remote_model.dart';
import 'panasonic_protocol.dart';

class RemoteRepository {
  static const String _prefSelectedBrand = 'selected_brand_id';
  static const String _prefSelectedPanasonic = 'selected_panasonic_id';
  static const String _prefSelectedMitsubishi = 'selected_mitsubishi_id';
  static const String _prefPower = 'ac_power_state';
  static const String _prefMode = 'ac_mode';
  static const String _prefFan = 'ac_fan';
  static const String _prefTemp = 'ac_temp';
  static const String _prefSwing = 'ac_swing';

  AcBrand _currentBrand = AcBrand.panasonic;
  final Map<String, RemoteData> _panasonicRemotes = {};
  final Map<String, MitsubishiRemoteData> _mitsubishiRemotes = {};

  String _currentPanasonicId = 'remote_10';
  String _currentMitsubishiId = 'AC1';

  bool _isPowerOn = true;
  AcMode _currentMode = AcMode.cool;
  int _currentFan = 0; // 0: 1档, 1: 2档, 2: 3档, 3: Auto
  int _currentTemp = 24;
  AcSwing _currentSwing = AcSwing.auto;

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

  bool get isPowerOn => _isPowerOn;
  AcMode get currentMode => _currentMode;
  int get currentFan => _currentFan;
  int get currentTemp => _currentTemp;
  AcSwing get currentSwing => _currentSwing;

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

    _isPowerOn = prefs.getBool(_prefPower) ?? true;
    _currentMode = AcMode.fromId(prefs.getInt(_prefMode) ?? 0);
    _currentFan = prefs.getInt(_prefFan) ?? 0;
    _currentTemp = prefs.getInt(_prefTemp) ?? 24;
    final swingIdx = prefs.getInt(_prefSwing) ?? 0;
    _currentSwing = AcSwing.values[swingIdx.clamp(0, AcSwing.values.length - 1)];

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
    _isPowerOn = on;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefPower, on);
  }

  Future<void> setMode(AcMode mode) async {
    _currentMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefMode, mode.id);
  }

  Future<void> setFan(int fan) async {
    _currentFan = fan;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefFan, fan);
  }

  Future<void> setTemp(int temp) async {
    _currentTemp = temp.clamp(minTemp, maxTemp);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefTemp, _currentTemp);
  }

  Future<void> setSwing(AcSwing swing) async {
    _currentSwing = swing;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefSwing, AcSwing.values.indexOf(swing));
  }

  /// Get IR Signal (Pronto Hex or Raw) for current state
  IrSignal? getCurrentIrSignal({bool? powerOverride, String? actionKey}) {
    final effectivePower = powerOverride ?? _isPowerOn;

    // --- PANASONIC ---
    if (_currentBrand == AcBrand.panasonic) {
      if (_currentPanasonicId == 'remote_10') {
        final pronto = PanasonicProtocol.buildProntoHex(
          power: effectivePower,
          modeId: _currentMode.id,
          temp: _currentTemp,
          fanIndex: _currentFan,
          swing: _currentSwing,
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

      int modeVal = _currentMode.id;
      int fanVal = _currentFan;
      int tempVal = _currentTemp;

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
      // Return temp command or PowerOn
      final tempKey = 'T_$_currentTemp';
      return mRemote.getSignal(tempKey) ?? mRemote.getSignal('PowerOn');
    }

    // State models: AC2, AC4 - AC21
    final swingCode = (_currentSwing == AcSwing.auto && mRemote.hasSwing) ? 'S' : 'F';
    String fanCode;
    switch (_currentFan) {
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

    final modeCode = _currentMode == AcMode.heat ? 'H' : 'C';
    final stateKey = '${_currentTemp}_${swingCode}_${fanCode}_$modeCode';

    var signal = mRemote.getSignal(stateKey);
    if (signal != null) return signal;

    // Fallback: try fixed swing
    if (swingCode == 'S') {
      signal = mRemote.getSignal('${_currentTemp}_F_${fanCode}_$modeCode');
      if (signal != null) return signal;
    }

    // Fallback: try Auto fan
    signal = mRemote.getSignal('${_currentTemp}_F_A_$modeCode');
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
