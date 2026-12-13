class OpenRouteStatus {
  final int batteryPercent;
  final bool gpsLocked;
  final int satellites;
  final int storageFreeMb;
  final String firmware;
  final bool recording;

  const OpenRouteStatus({
    this.batteryPercent = 0,
    this.gpsLocked = false,
    this.satellites = 0,
    this.storageFreeMb = 0,
    this.firmware = '--',
    this.recording = false,
  });

  factory OpenRouteStatus.fromJson(Map<String, dynamic> json) {
    return OpenRouteStatus(
      batteryPercent: _asInt(json['battery']),
      gpsLocked: json['gps_locked'] == true,
      satellites: _asInt(json['satellites']),
      storageFreeMb: _asInt(json['storage_free_mb']),
      firmware: json['firmware']?.toString() ?? '--',
      recording: json['recording'] == true,
    );
  }

  OpenRouteStatus copyWith({
    int? batteryPercent,
    bool? gpsLocked,
    int? satellites,
    int? storageFreeMb,
    String? firmware,
    bool? recording,
  }) {
    return OpenRouteStatus(
      batteryPercent: batteryPercent ?? this.batteryPercent,
      gpsLocked: gpsLocked ?? this.gpsLocked,
      satellites: satellites ?? this.satellites,
      storageFreeMb: storageFreeMb ?? this.storageFreeMb,
      firmware: firmware ?? this.firmware,
      recording: recording ?? this.recording,
    );
  }
}

class OpenRouteTelemetry {
  final double speedMph;
  final double distanceMiles;

  const OpenRouteTelemetry({
    this.speedMph = 0,
    this.distanceMiles = 0,
  });

  factory OpenRouteTelemetry.fromJson(Map<String, dynamic> json) {
    return OpenRouteTelemetry(
      speedMph: _asDouble(json['speed_mph']),
      distanceMiles: _asDouble(json['distance_mi']),
    );
  }
}

int _asInt(dynamic value) {
  if (value is int) return value;
  if (value is double) return value.round();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}
