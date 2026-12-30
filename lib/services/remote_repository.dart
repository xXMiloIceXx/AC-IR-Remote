import 'dart:convert';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/remote_model.dart';
import 'protocols/ac_ir_encoder.dart';
import 'protocols/protocol_registry.dart';

class RemoteRepository {
  static const String _prefSelectedBrand = 'selected_brand_id';

  AcBrand _currentBrand = AcBrand.panasonic;
  final Map<String, RemoteData> _panasonicFallbackRemotes = {};
  final Map<AcBrand, String> _selectedRemoteIds = {};
  final Map<AcBrand, AcDeviceState> _deviceStates = {};

  AcBrand get currentBrand => _currentBrand;

  Map<String, RemoteData> get panasonicRemotes =>
      Map.unmodifiable(_panasonicFallbackRemotes);

  String get currentRemoteId {
    return _selectedRemoteIds[_currentBrand] ??
        ProtocolRegistry.defaultIdForBrand(_currentBrand);
  }

  AcIrEncoder? get currentEncoder => ProtocolRegistry.getById(currentRemoteId);

  RemoteData? get currentPanasonicRemote =>
      _currentBrand == AcBrand.panasonic
          ? _panasonicFallbackRemotes[currentRemoteId]
          : null;

  List<({String id, String displayName})> getModelsForBrand(AcBrand brand) {
    final models = <({String id, String displayName})>[
      for (final encoder in ProtocolRegistry.encodersForBrand(brand))
        (id: encoder.id, displayName: encoder.displayName),
    ];

    if (brand == AcBrand.panasonic) {
      for (final entry in _panasonicFallbackRemotes.entries) {
        if (models.any((m) => m.id == entry.key)) continue;
        models.add((
          id: entry.key,
          displayName: '${entry.value.displayName} (静态库)',
        ));
      }
    }

    return models;
  }

  String get currentModelDisplayName {
    final encoder = currentEncoder;
    if (encoder != null) return encoder.displayName;
    final fallback = _panasonicFallbackRemotes[currentRemoteId];
    return fallback?.displayName ?? currentRemoteId;
  }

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

  List<AcMode> get supportedModes =>
      currentEncoder?.supportedModes ?? AcMode.values;

  bool get supportsTempInFanMode =>
      currentEncoder?.supportsTempInFanMode ?? false;

  List<AcSwing> get supportedSwings =>
      currentEncoder?.supportedSwings ?? const [AcSwing.auto, AcSwing.mid];

  int get minTemp => currentEncoder?.minTemp ?? 16;

  int get maxTemp {
    final encoder = currentEncoder;
    if (encoder != null) return encoder.maxTemp;
    return currentPanasonicRemote?.maxTemp ?? 30;
  }

  bool get supportsSwing {
    final encoder = currentEncoder;
    if (encoder != null) return encoder.supportsSwing;
    return false;
  }

  int get availableFanCount {
    final encoder = currentEncoder;
    if (encoder != null) return encoder.availableFanCount;
    return currentPanasonicRemote?.fanSpeeds ?? 3;
  }

  String _prefKeyForBrand(AcBrand brand) => 'selected_${brand.id}_id';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final brandId = prefs.getString(_prefSelectedBrand) ?? 'panasonic';
    _currentBrand = AcBrand.fromId(brandId);

    // Load Panasonic fallback JSON (cleaned: remote_1 & remote_4 removed)
    try {
      final jsonStr = await rootBundle.loadString('assets/all_remotes.json');
      final decoded = kIsWeb
          ? json.decode(jsonStr)
          : await Isolate.run(() => json.decode(jsonStr));
      if (decoded is Map<String, dynamic>) {
        decoded.forEach((id, content) {
          if (content is Map<String, dynamic>) {
            _panasonicFallbackRemotes[id] = RemoteData.fromJson(id, content);
          }
        });
      }
    } catch (e) {
      debugPrint('[RemoteRepository] Failed to load assets/all_remotes.json: $e');
    }

    // Initialize selected remote ID & independent device state per brand
    for (final brand in AcBrand.values) {
      final defaultId = ProtocolRegistry.defaultIdForBrand(brand);
      final savedId = prefs.getString(_prefKeyForBrand(brand));
      final validModels = getModelsForBrand(brand).map((m) => m.id).toSet();
      _selectedRemoteIds[brand] =
          (savedId != null && validModels.contains(savedId)) ? savedId : defaultId;

      final encoder = ProtocolRegistry.getById(_selectedRemoteIds[brand]!);
      final brandMin = encoder?.minTemp ?? 16;
      final brandMax = encoder?.maxTemp ?? 30;
      final maxFanIndex = ((encoder?.availableFanCount ?? 3) - 1).clamp(0, 10);

      final prefix = brand.id;
      final defaultPower = brand == AcBrand.panasonic;
      final defaultTemp = 24.clamp(brandMin, brandMax);

      final power = prefs.getBool('${prefix}_power') ?? defaultPower;
      final modeId = prefs.getInt('${prefix}_mode') ?? 0;
      final fan = (prefs.getInt('${prefix}_fan') ?? 0).clamp(0, maxFanIndex);
      final temp = (prefs.getInt('${prefix}_temp') ?? defaultTemp)
          .clamp(brandMin, brandMax);
      final swingIdx = prefs.getInt('${prefix}_swing') ?? 0;
      // Leave uncustomized room empty so UI can resolve localized AppStrings.defaultRoom(brand)
      final room = prefs.getString('${prefix}_room') ?? '';

      _deviceStates[brand] = AcDeviceState(
        isPowerOn: power,
        mode: AcMode.fromId(modeId),
        fan: fan,
        temp: temp,
        swing: AcSwing.values[swingIdx.clamp(0, AcSwing.values.length - 1)],
        customRoom: room,
      );
    }
  }

  Future<void> selectBrand(AcBrand brand) async {
    _currentBrand = brand;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefSelectedBrand, brand.id);
  }

  Future<void> selectRemote(String remoteId) async {
    final validModels = getModelsForBrand(_currentBrand).map((m) => m.id).toSet();
    if (!validModels.contains(remoteId)) return;

    _selectedRemoteIds[_currentBrand] = remoteId;
    currentState.temp = currentState.temp.clamp(minTemp, maxTemp);
    final maxFanIndex = (availableFanCount - 1).clamp(0, 10);
    currentState.fan = currentState.fan.clamp(0, maxFanIndex);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKeyForBrand(_currentBrand), remoteId);
    await prefs.setInt('${_currentBrand.id}_temp', currentState.temp);
    await prefs.setInt('${_currentBrand.id}_fan', currentState.fan);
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
    final maxFanIndex = (availableFanCount - 1).clamp(0, 10);
    currentState.fan = fan.clamp(0, maxFanIndex);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${_currentBrand.id}_fan', currentState.fan);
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

  /// Build an IR signal for any registered encoder or Panasonic fallback ID.
  IrSignal? getSignalForRemote(
    String remoteId,
    AcDeviceState state, {
    bool? powerOverride,
  }) {
    final encoder = ProtocolRegistry.getById(remoteId);
    if (encoder != null) {
      return encoder.encode(state, powerOverride: powerOverride);
    }

    // Panasonic static JSON fallback
    final remote = _panasonicFallbackRemotes[remoteId];
    if (remote == null) return null;

    final effectivePower = powerOverride ?? state.isPowerOn;
    if (!effectivePower) {
      return remote.powerOff.isNotEmpty
          ? IrSignal.pronto(remote.powerOff)
          : null;
    }
    if (powerOverride == true && remote.powerOn.isNotEmpty) {
      return IrSignal.pronto(remote.powerOn);
    }

    int tempVal = state.temp;
    if (state.mode == AcMode.fan || state.mode == AcMode.dry) {
      tempVal = -1;
    }

    String? code = remote.getIrCode(
      mode: state.mode.id,
      fan: state.fan,
      temp: tempVal,
    );
    code ??= remote.getIrCode(mode: state.mode.id, fan: -1, temp: tempVal) ??
        remote.getIrCode(mode: state.mode.id, fan: 0, temp: tempVal);

    return code != null ? IrSignal.pronto(code) : null;
  }

  /// Get IR Signal (Pronto Hex or Raw) for current brand/model/state.
  IrSignal? getCurrentIrSignal({bool? powerOverride}) {
    return getSignalForRemote(
      currentRemoteId,
      currentState,
      powerOverride: powerOverride,
    );
  }
}
