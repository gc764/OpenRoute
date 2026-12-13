import 'package:latlong2/latlong.dart';

import '../models/campus_location.dart';

class RutgersLocations {
  static const LatLng mapCenter = LatLng(40.5017, -74.4450);

  static const List<CampusLocation> all = [
    CampusLocation(
      id: 'college_ave',
      name: 'College Ave Student Center',
      campus: 'College Avenue',
      address: '126 College Avenue, New Brunswick, NJ',
      point: LatLng(40.50264, -74.45217),
    ),
    CampusLocation(
      id: 'busch',
      name: 'Busch Student Center',
      campus: 'Busch',
      address: '604 Bartholomew Road, Piscataway, NJ',
      point: LatLng(40.52334, -74.45877),
    ),
    CampusLocation(
      id: 'livingston',
      name: 'Livingston Student Center',
      campus: 'Livingston',
      address: '84 Joyce Kilmer Avenue, Piscataway, NJ',
      point: LatLng(40.52357, -74.43721),
    ),
    CampusLocation(
      id: 'douglass',
      name: 'Douglass Student Center',
      campus: 'Douglass',
      address: '100 George Street, New Brunswick, NJ',
      point: LatLng(40.48470, -74.43664),
    ),
    CampusLocation(
      id: 'cook',
      name: 'Cook Student Center',
      campus: 'Cook',
      address: '59 Biel Road, New Brunswick, NJ',
      point: LatLng(40.47913, -74.43131),
    ),
  ];
}
