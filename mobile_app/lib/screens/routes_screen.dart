import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/rutgers_locations.dart';
import '../models/campus_location.dart';
import '../models/route_result.dart';
import '../services/routing_service.dart';

class RoutesScreen extends StatefulWidget {
  const RoutesScreen({super.key});

  @override
  State<RoutesScreen> createState() => _RoutesScreenState();
}

class _RoutesScreenState extends State<RoutesScreen> {
  final MapController _mapController = MapController();
  final RoutingService _routingService = RoutingService();

  CampusLocation _start = RutgersLocations.all[0];
  CampusLocation _destination = RutgersLocations.all[1];

  RouteResult? _route;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _routingService.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _findRoute() async {
    if (_start.id == _destination.id) {
      setState(() => _error = 'Choose two different campus locations.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final route = await _routingService.bestBikeRoute(
      start: _start,
      end: _destination,
    );

    if (!mounted) return;

    setState(() {
      _route = route;
      _loading = false;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || route.points.length < 2) return;
      final bounds = LatLngBounds.fromPoints(route.points);
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.fromLTRB(40, 40, 40, 180),
          maxZoom: 16,
        ),
      );
    });
  }

  void _swap() {
    setState(() {
      final oldStart = _start;
      _start = _destination;
      _destination = oldStart;
      _route = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final route = _route;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Rutgers Bike Routes')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Column(
              children: [
                _LocationSelector(
                  label: 'Start',
                  value: _start,
                  icon: Icons.trip_origin,
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _start = value;
                      _route = null;
                    });
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _LocationSelector(
                        label: 'Destination',
                        value: _destination,
                        icon: Icons.location_on,
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() {
                            _destination = value;
                            _route = null;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Swap start and destination',
                      onPressed: _swap,
                      icon: const Icon(Icons.swap_vert),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _loading ? null : _findRoute,
                    icon: _loading
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.directions_bike),
                    label: Text(
                      _loading ? 'Finding route…' : 'Find Best Bike Route',
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: TextStyle(color: scheme.error)),
                ],
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: const MapOptions(
                    initialCenter: RutgersLocations.mapCenter,
                    initialZoom: 13.4,
                    minZoom: 12,
                    maxZoom: 19,
                    keepAlive: true,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'edu.rutgers.openroute.capstone',
                    ),
                    if (route != null)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: route.points,
                            strokeWidth: 6,
                            color: scheme.primary,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: RutgersLocations.all.map((location) {
                        final isStart = location.id == _start.id;
                        final isDestination = location.id == _destination.id;

                        return Marker(
                          width: 46,
                          height: 46,
                          point: location.point,
                          child: Tooltip(
                            message: '${location.name}\n${location.address}',
                            child: Icon(
                              isStart
                                  ? Icons.trip_origin
                                  : isDestination
                                      ? Icons.location_on
                                      : Icons.circle,
                              size: isStart || isDestination ? 38 : 16,
                              color: isStart
                                  ? Colors.blue
                                  : isDestination
                                      ? Colors.red
                                      : Colors.black87,
                            ),
                          ),
                        );
                      }).toList(growable: false),
                    ),
                  ],
                ),
                Positioned(
                  right: 8,
                  bottom: route == null ? 8 : 132,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ),
                if (route != null)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: _RouteSummaryCard(
                      route: route,
                      start: _start,
                      destination: _destination,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationSelector extends StatelessWidget {
  final String label;
  final CampusLocation value;
  final IconData icon;
  final ValueChanged<CampusLocation?> onChanged;

  const _LocationSelector({
    required this.label,
    required this.value,
    required this.icon,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<CampusLocation>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
      ),
      items: RutgersLocations.all.map((location) {
        return DropdownMenuItem(
          value: location,
          child: Text(
            '${location.campus} — ${location.name}',
            overflow: TextOverflow.ellipsis,
          ),
        );
      }).toList(growable: false),
      onChanged: onChanged,
    );
  }
}

class _RouteSummaryCard extends StatelessWidget {
  final RouteResult route;
  final CampusLocation start;
  final CampusLocation destination;

  const _RouteSummaryCard({
    required this.route,
    required this.start,
    required this.destination,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  route.isLiveRoute
                      ? Icons.verified
                      : Icons.warning_amber_rounded,
                  color: route.isLiveRoute ? Colors.green : Colors.orange,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    route.isLiveRoute
                        ? 'Recommended cycling route'
                        : 'Preview only — routing service unavailable',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _RouteMetric(
                  label: 'Distance',
                  value: '${route.distanceMiles.toStringAsFixed(1)} mi',
                ),
                _RouteMetric(
                  label: 'Est. time',
                  value: '${route.durationMinutes} min',
                ),
                _RouteMetric(
                  label: 'Climb',
                  value: route.ascentMeters > 0
                      ? '${route.ascentMeters.round()} m'
                      : '--',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              route.isLiveRoute
                  ? '${start.campus} → ${destination.campus} • ${route.provider}'
                  : 'Connect to the internet and retry for a real bicycle route.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 3),
            Text(
              'Route quality depends on OpenStreetMap access and road data. '
              'Always verify current campus and road conditions.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _RouteMetric extends StatelessWidget {
  final String label;
  final String value;

  const _RouteMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
