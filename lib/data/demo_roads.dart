import 'package:latlong2/latlong.dart';

import '../models/road_flood.dart';

// DEMO ONLY: the flood class of every road here is random, NOT survey data and not a real
// flood. The geometry and names are real: 12 named roads around the sample map centre (Rattanakosin,
// Bangkok), each simplified to at most 8 vertices.
// Road geometry and names (c) OpenStreetMap contributors, ODbL: https://www.openstreetmap.org/copyright
// One-off public Overpass API query on 2026-11-23 (roads only, no user data).
abstract final class DemoRoads {
  static const List<RoadSegment> segments = [
    RoadSegment(
      id: 'demo-road-1',
      name: 'Ratchadamnoen Klang Avenue',
      nameTh: 'ถนนราชดำเนินกลาง',
      points: [
        LatLng(13.755917, 100.505188),
        LatLng(13.755907, 100.505037),
        LatLng(13.755934, 100.504783),
        LatLng(13.756429, 100.502419),
        LatLng(13.756440, 100.502110),
      ],
    ), // OSM way 162639456, primary
    RoadSegment(
      id: 'demo-road-2',
      name: 'Phra Sumen Road',
      nameTh: 'ถนนพระสุเมรุ',
      points: [LatLng(13.759405, 100.502484), LatLng(13.761122, 100.499860)],
    ), // OSM way 156420650, secondary
    RoadSegment(
      id: 'demo-road-3',
      name: 'Tanao Road',
      nameTh: 'ถนนตะนาว',
      points: [
        LatLng(13.755545, 100.498727),
        LatLng(13.754123, 100.498529),
        LatLng(13.752871, 100.498380),
        LatLng(13.751472, 100.498188),
      ],
    ), // OSM way 123950254, tertiary
    RoadSegment(
      id: 'demo-road-4',
      name: 'Ratchadamnoen Nok Avenue',
      nameTh: 'ถนนราชดำเนินนอก',
      points: [
        LatLng(13.756376, 100.505784),
        LatLng(13.756619, 100.505844),
        LatLng(13.760049, 100.507469),
      ],
    ), // OSM way 152825551, secondary
    RoadSegment(
      id: 'demo-road-5',
      name: 'Maha Chai Road',
      nameTh: 'ถนนมหาไชย',
      points: [
        LatLng(13.749178, 100.503783),
        LatLng(13.749794, 100.503911),
        LatLng(13.752136, 100.504522),
      ],
    ), // OSM way 709211465, primary
    RoadSegment(
      id: 'demo-road-6',
      name: 'Wisut Kasat Road',
      nameTh: 'ถนนวิสุทธิกษัตริย์',
      points: [
        LatLng(13.762497, 100.504374),
        LatLng(13.761926, 100.504719),
        LatLng(13.761722, 100.504864),
        LatLng(13.761448, 100.505102),
        LatLng(13.761222, 100.505348),
        LatLng(13.760935, 100.505742),
        LatLng(13.760745, 100.506062),
        LatLng(13.760162, 100.507313),
      ],
    ), // OSM way 176762386, secondary
    RoadSegment(
      id: 'demo-road-7',
      name: 'Lan Luang Road',
      nameTh: 'ถนนหลานหลวง',
      points: [LatLng(13.756437, 100.509542), LatLng(13.756364, 100.506159)],
    ), // OSM way 157690704, primary
    RoadSegment(
      id: 'demo-road-8',
      name: 'Ti Thong Road',
      nameTh: 'ถนนตีทอง',
      points: [
        LatLng(13.748204, 100.499967),
        LatLng(13.750650, 100.500332),
        LatLng(13.751737, 100.500473),
      ],
    ), // OSM way 868929305, secondary
    RoadSegment(
      id: 'demo-road-9',
      name: 'Rachini Road',
      nameTh: 'ถนนราชินี',
      points: [
        LatLng(13.753203, 100.495762),
        LatLng(13.754096, 100.495564),
        LatLng(13.754305, 100.495501),
        LatLng(13.754784, 100.495391),
        LatLng(13.755393, 100.495277),
        LatLng(13.756518, 100.495006),
        LatLng(13.756861, 100.494910),
        LatLng(13.756972, 100.494841),
      ],
    ), // OSM way 162639450, tertiary
    RoadSegment(
      id: 'demo-road-10',
      name: 'Nakhon Sawan Road',
      nameTh: 'ถนนนครสวรรค์',
      points: [
        LatLng(13.756611, 100.506330),
        LatLng(13.757018, 100.507183),
        LatLng(13.758019, 100.509125),
      ],
    ), // OSM way 32111769, primary
    RoadSegment(
      id: 'demo-road-11',
      name: 'Chakrabongse Road',
      nameTh: 'ถนนจักรพงษ์',
      points: [
        LatLng(13.762175, 100.498254),
        LatLng(13.761916, 100.498022),
        LatLng(13.761389, 100.497394),
        LatLng(13.760004, 100.495881),
        LatLng(13.759558, 100.495465),
        LatLng(13.759275, 100.495236),
        LatLng(13.759082, 100.495112),
        LatLng(13.758921, 100.495034),
      ],
    ), // OSM way 24790118, secondary
    RoadSegment(
      id: 'demo-road-12',
      name: 'Bamrung Mueang Road',
      nameTh: 'ถนนบำรุงเมือง',
      points: [
        LatLng(13.752166, 100.505454),
        LatLng(13.752091, 100.506563),
        LatLng(13.751919, 100.508634),
      ],
    ), // OSM way 628452267, primary
  ];
}
