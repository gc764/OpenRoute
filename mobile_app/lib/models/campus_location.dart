import 'package:latlong2/latlong.dart';

class CampusLocation {
  final String id;
  final String name;
  final String campus;
  final String address;
  final LatLng point;

  const CampusLocation({
    required this.id,
    required this.name,
    required this.campus,
    required this.address,
    required this.point,
  });

  @override
  String toString() => name;
}
