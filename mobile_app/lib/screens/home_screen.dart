import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../services/ble_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final BleService ble;

  @override
  void initState() {
    super.initState();
    ble = BleService();
  }

  @override
  void dispose() {
    ble.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ble,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('OpenRoute'),
            actions: [
              if (ble.isConnected)
                IconButton(
                  tooltip: 'Disconnect',
                  onPressed: ble.disconnect,
                  icon: const Icon(Icons.bluetooth_disabled),
                ),
            ],
          ),
          body: SafeArea(
            child: (ble.isConnected || ble.recorder.active)
                ? _ConnectedDashboard(ble: ble)
                : _DisconnectedView(ble: ble),
          ),
        );
      },
    );
  }
}

class _DisconnectedView extends StatelessWidget {
  final BleService ble;

  const _DisconnectedView({required this.ble});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: ble.scan,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 28),
          const Icon(Icons.directions_bike, size: 72),
          const SizedBox(height: 16),
          Text(
            'Connect your OpenRoute',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            'Turn on the cycling computer, then scan for nearby BLE devices.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: ble.isScanning ? null : ble.scan,
            icon: ble.isScanning
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.bluetooth_searching),
            label: Text(ble.isScanning ? 'Scanning…' : 'Scan for devices'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: ble.enterDemoMode,
            icon: const Icon(Icons.play_circle_outline),
            label: const Text('Open Demo Mode'),
          ),
          const SizedBox(height: 16),
          if (ble.error != null) _MessageCard(text: ble.error!, isError: true),
          if (ble.message != null) _MessageCard(text: ble.message!),
          if (ble.scanResults.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'Nearby devices',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            ...ble.scanResults.map(
              (result) => _DeviceTile(
                result: result,
                ble: ble,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  final ScanResult result;
  final BleService ble;

  const _DeviceTile({
    required this.result,
    required this.ble,
  });

  @override
  Widget build(BuildContext context) {
    final name = ble.displayName(result);
    final isOpenRoute = name.toLowerCase().contains('openroute');

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          child: Icon(
            isOpenRoute ? Icons.directions_bike : Icons.bluetooth,
          ),
        ),
        title: Text(
          name,
          style: TextStyle(
            fontWeight: isOpenRoute ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        subtitle: Text('RSSI ${result.rssi} dBm'),
        trailing: ble.isConnecting
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : FilledButton.tonal(
                onPressed: () => ble.connect(result),
                child: const Text('Connect'),
              ),
      ),
    );
  }
}

class _ConnectedDashboard extends StatelessWidget {
  final BleService ble;

  const _ConnectedDashboard({required this.ble});

  @override
  Widget build(BuildContext context) {
    final status = ble.status;
    final telemetry = ble.telemetry;

    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 25,
                  child: Icon(Icons.directions_bike),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ble.connectedDeviceName,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.circle, size: 10),
                          const SizedBox(width: 6),
                          Text(ble.isDemoMode ? 'Demo Mode' : (ble.isConnected ? 'Connected' : 'BLE disconnected')),
                        ],
                      ),
                    ],
                  ),
                ),
                Text(status.batteryPercent < 0 ? 'N/A' : '${status.batteryPercent}%'),
                const SizedBox(width: 5),
                const Icon(Icons.battery_std),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _SectionTitle(title: 'Device'),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.75,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: [
            _StatCard(
              icon: Icons.gps_fixed,
              label: 'Phone GPS',
              value: ble.isDemoMode ? 'Simulated' : (ble.recorder.fresh ? 'Valid fix' : 'No recent fix'),
            ),
            _StatCard(
              icon: Icons.satellite_alt,
              label: 'Satellites',
              value: ble.isDemoMode ? '${status.satellites}' : 'N/A',
            ),
            _StatCard(
              icon: Icons.sd_storage,
              label: 'Free storage',
              value: _storageLabel(status.storageFreeMb),
            ),
            _StatCard(
              icon: Icons.memory,
              label: 'Firmware',
              value: status.firmware,
            ),
          ],
        ),
        const SizedBox(height: 20),
        _SectionTitle(title: status.recording ? 'Current ride' : 'Ride'),
        if (!ble.isDemoMode) ...[
          Text('Phone GPS • elapsed ${ble.recorder.clock.elapsed.toString().split('.').first} • ${ble.recorder.samples.length} valid samples'),
          if (ble.recorder.warning != null) Text(ble.recorder.warning!),
          if (ble.recorder.active && !ble.recorder.fresh) const Text('GPS unavailable — distance paused'),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 22,
              horizontal: 18,
            ),
            child: Row(
              children: [
                Expanded(
                  child: _BigMetric(
                    value: !ble.isDemoMode && !ble.recorder.fresh ? '--' : telemetry.speedMph.toStringAsFixed(1),
                    unit: 'mph',
                    label: 'Speed',
                  ),
                ),
                Container(
                  height: 64,
                  width: 1,
                  color: Theme.of(context).dividerColor,
                ),
                Expanded(
                  child: _BigMetric(
                    value: telemetry.distanceMiles.toStringAsFixed(2),
                    unit: 'mi',
                    label: 'Distance',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 58,
          child: FilledButton.icon(
            onPressed: ble.busy ? null : ble.toggleRide,
            icon: Icon(
              status.recording ? Icons.stop_circle : Icons.play_circle_fill,
            ),
            label: Text(
              status.recording ? 'STOP RIDE' : 'START RIDE',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        if (ble.error != null) ...[
          const SizedBox(height: 14),
          _MessageCard(text: ble.error!, isError: true),
        ],
        if (ble.message != null) ...[
          const SizedBox(height: 14),
          _MessageCard(text: ble.message!),
        ],
        const SizedBox(height: 16),
        Text(
          'Real rides use phone GPS. Keep this app visible and screen awake.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  static String _storageLabel(int mb) {
    if (mb >= 1024) {
      return '${(mb / 1024).toStringAsFixed(1)} GB';
    }
    return '$mb MB';
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 3, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            Icon(icon),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BigMetric extends StatelessWidget {
  final String value;
  final String unit;
  final String label;

  const _BigMetric({
    required this.value,
    required this.unit,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        FittedBox(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(unit),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  final String text;
  final bool isError;

  const _MessageCard({
    required this.text,
    this.isError = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.info_outline,
              color: isError ? scheme.error : scheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}
