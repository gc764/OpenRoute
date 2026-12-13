import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import 'ride_recorder.dart';
import '../config/ble_config.dart';
import '../models/openroute_data.dart';

class BleService extends ChangeNotifier {
  final recorder = RideRecorder.instance;
  bool busy = false;
  BleService() { recorder.addListener(_rideChanged); }
  void _rideChanged() => notifyListeners();
  BluetoothDevice? _device;
  BluetoothCharacteristic? _statusCharacteristic;
  BluetoothCharacteristic? _telemetryCharacteristic;
  BluetoothCharacteristic? _controlCharacteristic;

  StreamSubscription<List<ScanResult>>? _scanSubscription;
  StreamSubscription<BluetoothConnectionState>? _connectionSubscription;
  Timer? _demoTimer;

  List<ScanResult> _scanResults = [];
  OpenRouteStatus _status = const OpenRouteStatus();
  OpenRouteTelemetry _telemetry = const OpenRouteTelemetry();

  bool _isScanning = false;
  bool _isConnecting = false;
  bool _isConnected = false;
  bool _isDemoMode = false;

  String? _message;
  String? _error;

  double _demoDistanceMiles = 4.28;
  int _demoTick = 0;

  List<ScanResult> get scanResults => List.unmodifiable(_scanResults);
  OpenRouteStatus get status => _isDemoMode ? _status : _status.copyWith(recording: recorder.active);
  OpenRouteTelemetry get telemetry => _isDemoMode ? _telemetry : OpenRouteTelemetry(speedMph: recorder.speed, distanceMiles: recorder.meters/1609.344);

  bool get isScanning => _isScanning;
  bool get isConnecting => _isConnecting;
  bool get isConnected => _isConnected;
  bool get isDemoMode => _isDemoMode;

  String? get message => _message;
  String? get error => _error;

  String get connectedDeviceName {
    if (_isDemoMode) return 'OpenRoute Demo';
    final name = _device?.platformName ?? '';
    return name.isEmpty ? BleConfig.deviceName : name;
  }

  Future<bool> requestPermissions() async {
    try {
      if (kIsWeb) {
        return true;
      }

      if (defaultTargetPlatform == TargetPlatform.android) {
        final result = await [
          Permission.bluetoothScan,
          Permission.bluetoothConnect,
        ].request();

        final denied = result.values.any(
          (status) => status.isDenied || status.isPermanentlyDenied,
        );

        if (denied) {
          _setError(
            'Bluetooth permission is required. Enable Nearby Devices '
            'permission in system settings.',
          );
          return false;
        }
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final status = await Permission.bluetooth.request();
        if (!status.isGranted && !status.isLimited) {
          _setError(
            'Bluetooth permission is required to connect to OpenRoute.',
          );
          return false;
        }
      }

      return true;
    } catch (e) {
      _setError('Permission request failed: $e');
      return false;
    }
  }

  Future<void> scan() async {
    _clearMessages();
    if (!await requestPermissions()) return;

    try {
      _scanResults = [];
      _isScanning = true;
      notifyListeners();

      await _scanSubscription?.cancel();
      _scanSubscription = FlutterBluePlus.scanResults.listen((results) {
        final filtered = <String, ScanResult>{};

        for (final result in results) {
          final name = result.device.platformName.isNotEmpty
              ? result.device.platformName
              : result.advertisementData.advName;

          if (name.trim().isNotEmpty) {
            filtered[result.device.remoteId.str] = result;
          }
        }

        _scanResults = filtered.values.toList()
          ..sort((a, b) {
            final aName = _displayName(a).toLowerCase();
            final bName = _displayName(b).toLowerCase();

            final aOpenRoute = aName.contains('openroute') ? 0 : 1;
            final bOpenRoute = bName.contains('openroute') ? 0 : 1;

            if (aOpenRoute != bOpenRoute) {
              return aOpenRoute.compareTo(bOpenRoute);
            }
            return b.rssi.compareTo(a.rssi);
          });

        notifyListeners();
      });

      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 8), webOptionalServices: [BleConfig.serviceUuid],);
      await FlutterBluePlus.isScanning.where((value) => value == false).first;
    } catch (e) {
      _setError('BLE scan failed: $e');
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  String displayName(ScanResult result) => _displayName(result);

  String _displayName(ScanResult result) {
    final platformName = result.device.platformName.trim();
    if (platformName.isNotEmpty) return platformName;

    final advertisedName = result.advertisementData.advName.trim();
    if (advertisedName.isNotEmpty) return advertisedName;

    return 'Unnamed BLE device';
  }

  Future<void> connect(ScanResult result) async {
    _clearMessages();
    _isConnecting = true;
    notifyListeners();

    try {
      exitDemoMode(notify: false);

      if (FlutterBluePlus.isScanningNow) {
        await FlutterBluePlus.stopScan();
      }

      final device = result.device;
      _device = device;

      await _connectionSubscription?.cancel();
      _connectionSubscription = device.connectionState.listen((state) {
        final connected = state == BluetoothConnectionState.connected;
        _isConnected = connected;
        recorder.linked = connected;

        if (state == BluetoothConnectionState.disconnected) {
          _statusCharacteristic = null;
          _telemetryCharacteristic = null;
          _controlCharacteristic = null;
          _status = const OpenRouteStatus();
          _telemetry = const OpenRouteTelemetry();
        }

        notifyListeners();
      });

      await device.connect(
        license: License.nonprofit,
        timeout: const Duration(seconds: 15),
        autoConnect: false,
      );

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await device.requestMtu(247);
      }
      final services = await device.discoverServices();
      final service =
          services.where((s) => s.uuid == BleConfig.serviceUuid).firstOrNull;

      if (service == null) {
        throw Exception(
          'Connected, but the OpenRoute GATT service was not found. '
          'Expected ${BleConfig.serviceUuid}.',
        );
      }

      for (final characteristic in service.characteristics) {
        if (characteristic.uuid == BleConfig.statusCharacteristicUuid) {
          _statusCharacteristic = characteristic;
        } else if (characteristic.uuid ==
            BleConfig.telemetryCharacteristicUuid) {
          _telemetryCharacteristic = characteristic;
        } else if (characteristic.uuid ==
            BleConfig.controlCharacteristicUuid) {
          _controlCharacteristic = characteristic;
        }
      }

      if (_statusCharacteristic == null ||
          _telemetryCharacteristic == null ||
          _controlCharacteristic == null) {
        throw Exception(
          'OpenRoute service is missing one or more required characteristics.',
        );
      }

      await _subscribeStatus();
      await _subscribeTelemetry();

      _isConnected = true;
      _message = 'Connected to ${_displayName(result)}';
    } catch (e) {
      _setError('Connection failed: $e');
      try {
        await _device?.disconnect();
      } catch (_) {}
    } finally {
      _isConnecting = false;
      notifyListeners();
    }
  }

  Future<void> _subscribeStatus() async {
    final characteristic = _statusCharacteristic!;

    final subscription = characteristic.onValueReceived.listen((value) {
      _handleStatus(value);
    });
    _device?.cancelWhenDisconnected(subscription);

    if (characteristic.properties.notify ||
        characteristic.properties.indicate) {
      await characteristic.setNotifyValue(true);
    }

    if (characteristic.properties.read) {
      final initial = await characteristic.read();
      _handleStatus(initial);
    }
  }

  Future<void> _subscribeTelemetry() async {
    final characteristic = _telemetryCharacteristic!;

    final subscription = characteristic.onValueReceived.listen((value) {
      _handleTelemetry(value);
    });
    _device?.cancelWhenDisconnected(subscription);

    if (characteristic.properties.notify ||
        characteristic.properties.indicate) {
      await characteristic.setNotifyValue(true);
    }
  }

  void _handleStatus(List<int> bytes) {
    try {
      final decoded = utf8.decode(bytes);
      final map = jsonDecode(decoded) as Map<String, dynamic>;
      _status = OpenRouteStatus.fromJson(map);
      _error = null;
      notifyListeners();
    } catch (e) {
      _setError('Bad status packet: $e');
    }
  }

  void _handleTelemetry(List<int> bytes) {
    try {
      final decoded = utf8.decode(bytes);
      final map = jsonDecode(decoded) as Map<String, dynamic>;
      _telemetry = OpenRouteTelemetry.fromJson(map);
      _error = null;
      notifyListeners();
    } catch (e) {
      _setError('Bad telemetry packet: $e');
    }
  }

  void enterDemoMode() {
    if (recorder.active || busy) return;
    _clearMessages();
    _demoTimer?.cancel();

    _isDemoMode = true;
    _isConnected = true;
    _isConnecting = false;
    _demoDistanceMiles = 4.28;
    _demoTick = 0;

    _status = const OpenRouteStatus(
      batteryPercent: 87,
      gpsLocked: true,
      satellites: 11,
      storageFreeMb: 21452,
      firmware: '0.1.0-demo',
      recording: false,
    );

    _telemetry = const OpenRouteTelemetry(
      speedMph: 0.0,
      distanceMiles: 4.28,
    );

    _message = 'Demo Mode active — simulated OpenRoute device';
    notifyListeners();

    _demoTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _demoTick++;

      if (_status.recording) {
        const speeds = [16.8, 17.2, 17.6, 18.0, 17.7, 17.3, 16.9, 17.5];
        final speed = speeds[_demoTick % speeds.length];

        _demoDistanceMiles += speed / 3600.0;

        _telemetry = OpenRouteTelemetry(
          speedMph: speed,
          distanceMiles: _demoDistanceMiles,
        );
      } else {
        _telemetry = OpenRouteTelemetry(
          speedMph: 0.0,
          distanceMiles: _demoDistanceMiles,
        );
      }

      notifyListeners();
    });
  }

  void exitDemoMode({bool notify = true}) {
    _demoTimer?.cancel();
    _demoTimer = null;
    _isDemoMode = false;
    _isConnected = false;
    _status = const OpenRouteStatus();
    _telemetry = const OpenRouteTelemetry();
    _message = null;
    _error = null;

    if (notify) notifyListeners();
  }

  Future<void> toggleRide() async {
    if (busy || (!_isConnected && !recorder.active)) return;

    if (_isDemoMode) {
      final newRecording = !_status.recording;
      _status = _status.copyWith(recording: newRecording);
      _message = newRecording ? 'Demo ride started' : 'Demo ride stopped';
      _error = null;
      notifyListeners();
      return;
    }

    busy = true;
    _clearMessages(); notifyListeners();
    try {
      if (recorder.active) {
        String? note;
        try { await _commandAndConfirm(false); }
        catch (e) { note = 'ESP32 stop not confirmed: $e'; }
        await recorder.finish(note: note);
        _message = note == null ? 'Measured ride saved. Open Rides.' : 'Phone ride saved. $note';
      } else {
        final initial = await recorder.prepare();
        await _commandAndConfirm(true);
        recorder.linked = _isConnected;
        recorder.begin(initial);
        _message = 'Recording phone GPS; ESP32 timer confirmed.';
      }
    } catch (e) { _setError('Ride operation failed: $e'); }
    finally { busy = false; notifyListeners(); }
  }

  Future<void> _commandAndConfirm(bool start) async {
    final control = _controlCharacteristic;
    final status = _statusCharacteristic;
    if (!_isConnected || control == null || status == null) throw Exception('ESP32 disconnected');
    await control.write(utf8.encode(jsonEncode({'cmd':start?'start_ride':'stop_ride'})), withoutResponse:false);
    for (int i=0;i<12;i++) {
      await Future<void>.delayed(const Duration(milliseconds:250));
      final value = OpenRouteStatus.fromJson(jsonDecode(utf8.decode(await status.read())) as Map<String,dynamic>);
      _status = value;
      if (value.recording == start) return;
    }
    throw Exception('ESP32 did not confirm command');
  }

  Future<void> disconnect() async {
    if (_isDemoMode) {
      exitDemoMode();
      return;
    }

    try {
      await _device?.disconnect();
    } catch (e) {
      _setError('Disconnect failed: $e');
    } finally {
      _isConnected = false;
      _device = null;
      notifyListeners();
    }
  }

  void _clearMessages() {
    _message = null;
    _error = null;
  }

  void _setError(String value) {
    _error = value;
    _message = null;
    notifyListeners();
  }

  @override
  void dispose() {
    recorder.removeListener(_rideChanged);
    _demoTimer?.cancel();
    _scanSubscription?.cancel();
    _connectionSubscription?.cancel();
    _device?.disconnect();
    super.dispose();
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    if (!iterator.moveNext()) return null;
    return iterator.current;
  }
}
