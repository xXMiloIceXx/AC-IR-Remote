import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/remote_model.dart';
import 'panasonic_protocol.dart';

class RemoteRepository {
  static const String _prefSelectedRemote = 'selected_remote_id';
  static const String _prefPower = 'ac_power_state';
  static const String _prefMode = 'ac_mode';
  static const String _prefFan = 'ac_fan';
  static const String _prefTemp = 'ac_temp';
  static const String _prefSwing = 'ac_swing';

  final Map<String, RemoteData> _remotes = {};
  String _currentRemoteId = 'remote_10';

  bool _isPowerOn = true;
  AcMode _currentMode = AcMode.cool;
  int _currentFan = 0; // 0: 1档, 1: 2档, 2: 3档, 3: Auto
  int _currentTemp = 24;
  AcSwing _currentSwing = AcSwing.auto;

  Map<String, RemoteData> get remotes => _remotes;
  String get currentRemoteId => _currentRemoteId;
  RemoteData? get currentRemote => _remotes[_currentRemoteId];

  bool get isPowerOn => _isPowerOn;
  AcMode get currentMode => _currentMode;
  int get currentFan => _currentFan;
  int get currentTemp => _currentTemp;
  AcSwing get currentSwing => _currentSwing;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _currentRemoteId = prefs.getString(_prefSelectedRemote) ?? 'remote_10';
    _isPowerOn = prefs.getBool(_prefPower) ?? true;
    _currentMode = AcMode.fromId(prefs.getInt(_prefMode) ?? 0);
    _currentFan = prefs.getInt(_prefFan) ?? 0;
    _currentTemp = prefs.getInt(_prefTemp) ?? 24;
    final swingIdx = prefs.getInt(_prefSwing) ?? 0;
    _currentSwing = AcSwing.values[swingIdx.clamp(0, AcSwing.values.length - 1)];

    try {
      final jsonStr = await rootBundle.loadString('assets/all_remotes.json');
      final Map<String, dynamic> data = json.decode(jsonStr) as Map<String, dynamic>;

      data.forEach((id, content) {
        if (content is Map<String, dynamic>) {
          _remotes[id] = RemoteData.fromJson(id, content);
        }
      });
    } catch (e) {
      // Fallback
    }

    if (!_remotes.containsKey(_currentRemoteId)) {
      _currentRemoteId = _remotes.keys.firstOrNull ?? 'remote_10';
    }
  }

  Future<void> selectRemote(String remoteId) async {
    if (_remotes.containsKey(remoteId)) {
      _currentRemoteId = remoteId;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefSelectedRemote, remoteId);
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
    _currentTemp = temp.clamp(16, currentRemote?.maxTemp ?? 30);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefTemp, _currentTemp);
  }

  Future<void> setSwing(AcSwing swing) async {
    _currentSwing = swing;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefSwing, AcSwing.values.indexOf(swing));
  }

  /// Get IR Pronto Hex string for current state
  String? getCurrentIrCode() {
    // 1. For Remote 10: Use dynamic protocol generator for FULL capabilities:
    // - Full temperature control in Dry and Auto modes
    // - Full 4 fan speeds (Speed 1, Speed 2, Speed 3, and Auto Fan)
    // - Full Louver / Swing (自动扫风, 上, 中, 下)
    if (_currentRemoteId == 'remote_10') {
      return PanasonicProtocol.buildProntoHex(
        power: _isPowerOn,
        modeId: _currentMode.id,
        temp: _currentTemp,
        fanIndex: _currentFan,
        swing: _currentSwing,
      );
    }

    // 2. Fallback for other remotes: use pre-stored table
    final remote = currentRemote;
    if (remote == null) return null;

    if (!_isPowerOn) {
      return remote.powerOff;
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

    return code;
  }
}
