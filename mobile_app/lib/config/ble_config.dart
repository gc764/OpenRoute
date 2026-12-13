import 'package:flutter_blue_plus/flutter_blue_plus.dart';

class BleConfig {
  static const String deviceName = 'OpenRoute';

  // OpenRoute custom BLE service.
  static final Guid serviceUuid =
      Guid('5b8d0001-72a6-4a9a-9b25-5c9e4f3d6a10');

  // READ + NOTIFY
  static final Guid statusCharacteristicUuid =
      Guid('5b8d0002-72a6-4a9a-9b25-5c9e4f3d6a10');

  // NOTIFY
  static final Guid telemetryCharacteristicUuid =
      Guid('5b8d0003-72a6-4a9a-9b25-5c9e4f3d6a10');

  // WRITE
  static final Guid controlCharacteristicUuid =
      Guid('5b8d0004-72a6-4a9a-9b25-5c9e4f3d6a10');
}
