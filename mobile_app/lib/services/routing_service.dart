import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/campus_location.dart';
import '../models/route_result.dart';

class RoutingService {
  final http.Client _client;

  RoutingService({http.Client? client}) : _client = client ?? http.Client();

  Future<RouteResult> bestBikeRoute({
    required CampusLocation start,
    required CampusLocation end,
  }) async {
    try {
      final lonlats =
          '${start.point.longitude},${start.point.latitude}|'
          '${end.point.longitude},${end.point.latitude}';

      final uri = Uri.https(
        'brouter.de',
        '/brouter',
        {
          'lonlats': lonlats,
          'profile': 'trekking',
          'alternativeidx': '0',
          'format': 'geojson',
          'timode': '1',
          'profile:avoid_unsafe': '1',
        },
      );

      final response = await _client.get(uri).timeout(
            const Duration(seconds: 15),
          );

      if (response.statusCode != 200) {
        throw Exception('Routing server returned ${response.statusCode}.');
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final features = json['features'] as List<dynamic>?;

      if (features == null || features.isEmpty) {
        throw Exception('Routing server returned no route.');
      }

      final feature = features.first as Map<String, dynamic>;
      final geometry = feature['geometry'] as Map<String, dynamic>;
      final coordinates = geometry['coordinates'] as List<dynamic>;
      final properties =
          (feature['properties'] as Map<String, dynamic>?) ?? const {};

      final points = coordinates.map((raw) {
        final coordinate = raw as List<dynamic>;
        final lon = (coordinate[0] as num).toDouble();
        final lat = (coordinate[1] as num).toDouble();
        return LatLng(lat, lon);
      }).toList(growable: false);

      if (points.length < 2) {
        throw Exception('Routing geometry was incomplete.');
      }

      final distanceMeters =
          double.tryParse(properties['track-length']?.toString() ?? '') ??
              _pathDistance(points);

      final durationSeconds =
          double.tryParse(properties['total-time']?.toString() ?? '') ??
              _estimateSeconds(distanceMeters);

      final ascentMeters =
          double.tryParse(properties['filtered ascend']?.toString() ?? '') ??
              0.0;

      return RouteResult(
        points: points,
        distanceMeters: distanceMeters,
        durationSeconds: durationSeconds,
        ascentMeters: ascentMeters,
        isLiveRoute: true,
        provider: 'BRouter + OpenStreetMap',
      );
    } catch (_) {
      return _previewRoute(start, end);
    }
  }

  RouteResult _previewRoute(
    CampusLocation start,
    CampusLocation end,
  ) {
    final distance = const Distance();
    final meters = distance(start.point, end.point);

    return RouteResult(
      points: [start.point, end.point],
      distanceMeters: meters,
      durationSeconds: _estimateSeconds(meters),
      ascentMeters: 0,
      isLiveRoute: false,
      provider: 'Straight-line preview',
    );
  }

  double _pathDistance(List<LatLng> points) {
    final distance = const Distance();
    var total = 0.0;

    for (var i = 1; i < points.length; i++) {
      total += distance(points[i - 1], points[i]);
    }

    return total;
  }

  double _estimateSeconds(double meters) {
    const metersPerSecond = 5.36; // roughly 12 mph
    return meters / metersPerSecond;
  }

  void dispose() => _client.close();
}
