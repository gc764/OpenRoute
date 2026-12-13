import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RideRecorder extends ChangeNotifier {
  static final instance = RideRecorder();
  final clock = Stopwatch();
  final rides = <Map<String, dynamic>>[];
  final samples = <Map<String, dynamic>>[];
  StreamSubscription<Position>? _sub;
  Timer? _ticker;
  Position? _previous;
  DateTime? started;
  double meters = 0, speed = 0, maxSpeed = 0;
  bool active = false, linked = false, fresh = false;
  String? warning;
  DateTime? _lastFix;
  Future<void>? _loading;
  Future<void> load() => _loading ??= _load();
  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('openroute_measured_rides_v1');
    if (raw != null) rides.addAll((jsonDecode(raw) as List).cast<Map<String,dynamic>>());
    notifyListeners();
  }
  Future<Position> prepare() async {
    await load();
    if (!await Geolocator.isLocationServiceEnabled()) throw Exception('Turn on phone Location.');
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw Exception('Allow precise location in Android app settings.');
    }
    final p = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, timeLimit: Duration(seconds: 40)));
    if (!_valid(p)) throw Exception('GPS accuracy insufficient. Go outdoors and retry.');
    return p;
  }
  bool _valid(Position p) => !p.isMocked && p.accuracy.isFinite && p.accuracy > 0 && p.accuracy <= 25 && DateTime.now().difference(p.timestamp).abs() <= const Duration(seconds: 10);
  void begin(Position initial) {
    samples.clear(); meters = 0; speed = 0; maxSpeed = 0; warning = null;
    _previous = null; _lastFix = null; started = DateTime.now().toUtc();
    clock.reset(); clock.start(); active = true; fresh = false;
    _sample(initial);
    _sub = Geolocator.getPositionStream(locationSettings: AndroidSettings(accuracy: LocationAccuracy.best, distanceFilter: 0, intervalDuration: Duration(seconds: 1))).listen(_sample, onError: (Object e) { warning = 'GPS stream error: $e'; fresh = false; _previous = null; notifyListeners(); });
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      fresh = _lastFix != null && DateTime.now().difference(_lastFix!) <= const Duration(seconds: 5);
      if (!fresh) { speed = 0; _previous = null; }
      notifyListeners();
    });
    notifyListeners();
  }
  void _sample(Position p) {
    if (!active || !_valid(p)) return;
    if (_lastFix != null && !p.timestamp.isAfter(_lastFix!)) return;
    _lastFix = p.timestamp; fresh = true;
    final double? v = p.speed.isFinite && p.speed >= 0 && p.speed <= 30 ? p.speed : null;
    speed = (v ?? 0.0) * 2.236936;
    if (speed > maxSpeed) maxSpeed = speed;
    final prev = _previous;
    if (prev == null) { _previous = p; }
    else {
      final dt = p.timestamp.difference(prev.timestamp).inMilliseconds / 1000;
      final d = Geolocator.distanceBetween(prev.latitude, prev.longitude, p.latitude, p.longitude);
      if (dt > 10 || (dt > 0 && d / dt > 30)) { _previous = p; }
      else if (dt > 0 && d >= 3 && (v == null || v >= 0.5)) { meters += d; _previous = p; }
    }
    samples.add({'utc':p.timestamp.toUtc().toIso8601String(),'elapsed_ms':clock.elapsedMilliseconds,'latitude':p.latitude,'longitude':p.longitude,'accuracy_m':p.accuracy,'altitude_m':p.altitude.isFinite?p.altitude:null,'speed_mph':v==null?null:speed,'distance_mi':meters/1609.344,'ble_connected':linked});
    notifyListeners();
  }
  Future<void> finish({String? note}) async {
    if (!active) return;
    active = false; clock.stop(); _ticker?.cancel(); await _sub?.cancel(); _sub = null;
    final ride = <String,dynamic>{'start':started!.toIso8601String(),'end':DateTime.now().toUtc().toIso8601String(),'seconds':clock.elapsedMilliseconds/1000,'distance_mi':meters/1609.344,'max_mph':maxSpeed,'samples':List<Map<String,dynamic>>.from(samples),'note':note ?? warning ?? ''};
    rides.insert(0,ride); speed = 0; fresh = false; notifyListeners();
    await persist();
  }
  Future<void> persist() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString('openroute_measured_rides_v1',jsonEncode(rides))) throw Exception('Storage write failed; retry saving before closing the app.');
  }
  String csv(Map<String,dynamic> ride) {
    const keys = ['utc','elapsed_ms','latitude','longitude','accuracy_m','altitude_m','speed_mph','distance_mi','ble_connected'];
    return [keys.join(','), ...(ride['samples'] as List).map((s)=>keys.map((k)=>s[k]?.toString()??'').join(','))].join('\n');
  }
}
