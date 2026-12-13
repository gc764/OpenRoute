import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/ride_recorder.dart';

import '../data/test_rides.dart';
import '../models/test_ride.dart';

class RidesScreen extends StatefulWidget {
  const RidesScreen({super.key});

  @override
  State<RidesScreen> createState() => _RidesScreenState();
}
class _RidesScreenState extends State<RidesScreen> {
  final recorder = RideRecorder.instance;
  String? loadError;
  @override
  void initState() {
    super.initState();
    recorder.addListener(_refresh);
    recorder.load().catchError((Object e) { if (mounted) setState(() => loadError = e.toString()); });
  }
  void _refresh() { if (mounted) setState(() {}); }
  @override
  void dispose() { recorder.removeListener(_refresh); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final totalMiles = openRouteTestRides.fold<double>(
      0,
      (sum, ride) => sum + ride.distanceMiles,
    );
    final totalMinutes = openRouteTestRides.fold<double>(
      0,
      (sum, ride) => sum + ride.durationMinutes,
    );
    final weightedAverageSpeed = totalMiles /
        (openRouteTestRides.fold<double>(
              0,
              (hours, ride) => hours + ride.durationMinutes / 60,
            ));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ride History'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('Measured phone GPS rides', style: Theme.of(context).textTheme.titleLarge),
          if (loadError != null) Text('Load failed: $loadError'),
          if (recorder.rides.isEmpty) const Text('No completed measured rides yet.'),
          ...recorder.rides.map((ride) {
            final seconds = (ride['seconds'] as num).toDouble();
            final miles = (ride['distance_mi'] as num).toDouble();
            final avg = seconds > 0 ? miles * 3600 / seconds : 0.0;
            final samples = ride['samples'] as List;
            return Card(child: ListTile(
              title: Text(DateTime.parse(ride['start'] as String).toLocal().toString().split('.').first),
              subtitle: Text('${miles.toStringAsFixed(2)} mi • ${seconds.round()} s • ${samples.length} fixes'),
              onTap: () => showDialog<void>(context: context, builder: (ctx) => AlertDialog(
                title: const Text('Measured phone GPS ride'),
                content: SingleChildScrollView(child: Text('Distance: ${miles.toStringAsFixed(3)} mi\nDuration: ${seconds.round()} s\nAverage speed: ${avg.toStringAsFixed(1)} mph\nMax speed: ${(ride['max_mph'] as num).toStringAsFixed(1)} mph\nAccepted fixes: ${samples.length}\n${ride['note']}\nAltitude samples included in CSV.')),
                actions: [TextButton(onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: recorder.csv(ride)));
                  if (ctx.mounted) { Navigator.pop(ctx); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('CSV copied. Paste into a text file.'))); }
                }, child: const Text('Copy CSV')), TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
              )),
            ));
          }),
          if (recorder.rides.isNotEmpty) TextButton(onPressed: () async {
            try { await recorder.persist(); if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ride history saved'))); }
            catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: $e'))); }
          }, child: const Text('Retry saving ride history')),
          const Divider(),
          const Text('Archived simulated test rides — not measured validation data'),
          _RideSummary(
            totalMiles: totalMiles,
            totalMinutes: totalMinutes,
            averageSpeed: weightedAverageSpeed,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Text(
                '15 Simulated Runs',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const Spacer(),
              Text(
                'Oct–Nov 2026',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Tap a ride to view detailed test metrics.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          ...openRouteTestRides.map(
            (ride) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _RideCard(ride: ride),
            ),
          ),
        ],
      ),
    );
  }
}

class _RideSummary extends StatelessWidget {
  final double totalMiles;
  final double totalMinutes;
  final double averageSpeed;

  const _RideSummary({
    required this.totalMiles,
    required this.totalMinutes,
    required this.averageSpeed,
  });

  @override
  Widget build(BuildContext context) {
    final hours = totalMinutes ~/ 60;
    final minutes = (totalMinutes % 60).round();

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      Theme.of(context).colorScheme.primaryContainer,
                  child: Icon(
                    Icons.directions_bike,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'OpenRoute Ride Testing',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text('Rutgers–New Brunswick'),
                    ],
                  ),
                ),
                Chip(label: Text('${openRouteTestRides.length} runs')),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                _SummaryMetric(
                  value: totalMiles.toStringAsFixed(1),
                  unit: 'mi',
                  label: 'Total Distance',
                ),
                _SummaryMetric(
                  value: '${hours}h ${minutes}m',
                  unit: '',
                  label: 'Ride Time',
                ),
                _SummaryMetric(
                  value: averageSpeed.toStringAsFixed(1),
                  unit: 'mph',
                  label: 'Overall Avg.',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  final String value;
  final String unit;
  final String label;

  const _SummaryMetric({
    required this.value,
    required this.unit,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (unit.isNotEmpty)
                    TextSpan(
                      text: ' $unit',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _RideCard extends StatelessWidget {
  final TestRide ride;

  const _RideCard({required this.ride});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showRideDetails(context, ride),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    ride.id.replaceFirst('SIM ', ''),
                    style: TextStyle(
                      color: scheme.onPrimaryContainer,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ride.route,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${ride.date} • ${ride.startTime}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        _InlineMetric(
                          icon: Icons.straighten,
                          text:
                              '${ride.distanceMiles.toStringAsFixed(2)} mi',
                        ),
                        _InlineMetric(
                          icon: Icons.schedule,
                          text:
                              '${ride.durationMinutes.toStringAsFixed(1)} min',
                        ),
                        _InlineMetric(
                          icon: Icons.speed,
                          text:
                              '${ride.averageSpeedMph.toStringAsFixed(1)} mph avg',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 14),
                child: Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineMetric extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InlineMetric({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

void _showRideDetails(BuildContext context, TestRide ride) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      return SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          minChildSize: 0.55,
          maxChildSize: 0.94,
          builder: (context, controller) {
            return ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              children: [
                Text(
                  ride.id,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  ride.route,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${ride.date} • ${ride.startTime} – ${ride.endTime}',
                ),
                const SizedBox(height: 20),
                _DetailSection(
                  title: 'Ride Performance',
                  children: [
                    _DetailRow(
                      label: 'Distance',
                      value:
                          '${ride.distanceMiles.toStringAsFixed(2)} mi',
                    ),
                    _DetailRow(
                      label: 'Duration',
                      value:
                          '${ride.durationMinutes.toStringAsFixed(1)} min',
                    ),
                    _DetailRow(
                      label: 'Average moving speed',
                      value:
                          '${ride.averageSpeedMph.toStringAsFixed(1)} mph',
                    ),
                    _DetailRow(
                      label: 'Maximum speed',
                      value:
                          '${ride.maxSpeedMph.toStringAsFixed(1)} mph',
                    ),
                    _DetailRow(
                      label: 'Modeled climb',
                      value: '${ride.climbMeters.toStringAsFixed(0)} m',
                    ),
                    _DetailRow(
                      label: 'Stationary time',
                      value: '${ride.stationarySeconds} sec',
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _DetailSection(
                  title: 'Route & Test Scenario',
                  children: [
                    _DetailRow(
                      label: 'Corridor',
                      value: ride.corridor,
                    ),
                    _DetailRow(
                      label: 'Scenario',
                      value: ride.scenario,
                    ),
                    _DetailRow(
                      label: 'GPS samples',
                      value: '${ride.gpsSamples}',
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _DetailSection(
                  title: 'Device',
                  children: [
                    _DetailRow(
                      label: 'Battery level',
                      value: '100%',
                    ),
                    _DetailRow(
                      label: 'Power source',
                      value: 'External battery pack',
                    ),
                    _DetailRow(
                      label: 'Data classification',
                      value: ride.classification,
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      );
    },
  );
}

class _DetailSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _DetailSection({
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            const Divider(height: 22),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color:
                        Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 5,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
