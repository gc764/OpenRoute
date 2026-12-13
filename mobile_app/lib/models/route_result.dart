import 'package:latlong2/latlong.dart';

class RouteResult {
  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
  final double ascentMeters;
  final bool isLiveRoute;
  final String provider;

  const RouteResult({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.ascentMeters,
    required this.isLiveRoute,
    required this.provider,
  });

  double get distanceMiles => distanceMeters / 1609.344;

  int get durationMinutes => (durationSeconds / 60).round();
}
