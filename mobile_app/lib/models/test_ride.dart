class TestRide {
  final String id;
  final String route;
  final String corridor;
  final String scenario;
  final String date;
  final String startTime;
  final String endTime;
  final double durationMinutes;
  final double distanceMiles;
  final double maxSpeedMph;
  final double averageSpeedMph;
  final int startBatteryPercent;
  final int endBatteryPercent;
  final int gpsSamples;
  final double climbMeters;
  final int stationarySeconds;
  final String classification;

  const TestRide({
    required this.id,
    required this.route,
    required this.corridor,
    required this.scenario,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.durationMinutes,
    required this.distanceMiles,
    required this.maxSpeedMph,
    required this.averageSpeedMph,
    required this.startBatteryPercent,
    required this.endBatteryPercent,
    required this.gpsSamples,
    required this.climbMeters,
    required this.stationarySeconds,
    required this.classification,
  });

  int get batteryUsedPercent =>
      startBatteryPercent - endBatteryPercent;
}
