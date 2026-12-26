import 'dart:math' as math;

const irisLand = [
  '...............................................................................',
  '...........................................................................x...',
  '................................................x..........................x...',
  '.................................................x.........................xx..',
  '.........................................xxx...............................xx..',
  '.............xxx....................xxxxxxxx...............................xx..',
  '.............xxxx..................xxxxxxxxx...............................xxx.',
  '.............xxxxx..x...............xxxxxxxx...............................xxx.',
  '.............xxxxx..x................xxxxxx................................xxx.',
  '.............xxxxx..x..................xx..................................xxxx',
  '............xxxxxxx.......................x...............................xxxxx',
  '............xxxxxxx......................x...............................xxxxxx',
  '............xxxxxxxx............x.xx.....................................xxxxxx',
  '............xxxxxxxx...........xx..x......................................xxxxx',
  '.......xxxxxxxxxxxxxx................x....................................xxxx.',
  '......xxxxxxxxxxxxx........x....xx...x.........................................',
  '......xxxxxxxxxxxxxxxx....xxx..xxx...x..............................xxx........',
  '......xxxxxxxxxxxxxxxx....xxxxxxxxx...............................xxx..........',
  '.......xxxxxxxxxxxxxxx.xxxxxxxxxxxxxx............................xxxx..........',
  '.......xxxxxxxxxx.xxxxxxxxxxxxxxxxxxx............................xxxxxxx.......',
  '........xxxx......xxxxxxxxxxxxxxxxxxx...........................xxxxxxxxxx.....',
  '........xx....x.xxxxxxxxxxxxxxxxxxxxx.x........................xxxxxxxxxxxx....',
  '........xxx..xxxxxxxxxxxxxxxxxxxxxxxxxxx.x.....................xxxxxxxxxxxxx...',
  '.........xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx......................xxxxxxxxxxxxxxx.',
  '........xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx.....................xxxxxxxxxxxxxxx..',
  '........x...xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx...............xxxxxxxxxxxx......',
  '...........xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx......xxxx.xxxxxxxxxxxxx.......',
  'x...........xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx...xxxxxxxxxxxxxxxxx.........',
  'xxx..........xxxxxx..xxxxxxxxxxxxxxxxxxxxxxxxxxx.......xxxxxxxxxxx.............',
  'xxxx.....................xxxxxxxxxxxxxx........................................',
];

const irisCountries = <String, (double, double)>{
  'HK': (114.2, 22.3),
  'TW': (121.5, 25),
  'JP': (139.7, 35.7),
  'SG': (103.8, 1.3),
  'PH': (121.0, 14.6),
  'KR': (127, 37.6),
  'US': (-98.5, 39.8),
  'CA': (-106.3, 56.1),
  'GB': (-1.5, 52.8),
  'DE': (10.4, 51.1),
  'FR': (2.2, 46.6),
  'NL': (5.3, 52.1),
  'AU': (133.8, -25.3),
  'IN': (78.9, 21.1),
  'RU': (60.0, 58.0),
  'MY': (101.9, 4.2),
  'TH': (100.9, 15.8),
  'VN': (106.7, 14.1),
  'BR': (-51.9, -14.2),
};

const _deg = math.pi / 180;

enum GlobeDensity {
  sparse(3200),
  standard(5400),
  dense(7800);

  const GlobeDensity(this.count);
  final int count;
  List<GlobeDot> get dots => _samples.putIfAbsent(this, () => _sample(count));
}

final _samples = <GlobeDensity, List<GlobeDot>>{};
typedef GlobeDot = ({double x, double y, double z, bool land});
typedef GlobeKey = ({
  double longitude,
  double latitude,
  GlobeDensity density,
  int pixels,
  int ink,
});

GlobeDot globePoint(double longitude, double latitude, {bool land = true}) {
  final lat = latitude * _deg;
  final lon = longitude * _deg;
  return (
    x: math.cos(lat) * math.sin(lon),
    y: math.sin(lat),
    z: math.cos(lat) * math.cos(lon),
    land: land,
  );
}

List<GlobeDot> _sample(int count) {
  final result = <GlobeDot>[];
  final angle = 180 * (3 - math.sqrt(5));
  for (var i = 0; i < count; i++) {
    final lon = (i * angle + 42) % 360 - 42;
    final lat = math.asin(1 - (2 * i + 1) / count) / _deg;
    final j = ((lat + 52) / 4.3).round();
    final k = ((lon + 40) / 4.4).round();
    final land =
        j >= 0 &&
        j < irisLand.length &&
        k >= 0 &&
        k < irisLand[j].length &&
        irisLand[j][k] == 'x';
    if (land || i % 5 == 0) result.add(globePoint(lon, lat, land: land));
  }
  return List.unmodifiable(result);
}

class GlobeView {
  GlobeView(double longitude, double latitude)
    : _sl = math.sin(longitude * _deg),
      _cl = math.cos(longitude * _deg),
      _st = math.sin(latitude * _deg),
      _ct = math.cos(latitude * _deg);
  final double _sl, _cl, _st, _ct;

  ({double x, double y, double z})? visible(GlobeDot point) {
    final depth = point.x * _sl + point.z * _cl;
    final z = depth * _ct + point.y * _st;
    if (z <= 0) return null;
    return (
      x: point.x * _cl - point.z * _sl,
      y: depth * _st - point.y * _ct,
      z: z,
    );
  }

  ({double x, double y, double z}) project(GlobeDot point) {
    final depth = point.x * _sl + point.z * _cl;
    return (
      x: point.x * _cl - point.z * _sl,
      y: depth * _st - point.y * _ct,
      z: depth * _ct + point.y * _st,
    );
  }
}

enum Orbit {
  singapore(.1, 1),
  tokyo(.16, 2),
  hongKong(.045, 1),
  taipei(.08, 2),
  standard(.09, 1);

  const Orbit(this.lift, this.lights);
  final double lift;
  final int lights;
  static Orbit forRegion(String? code) => switch (code?.trim().toUpperCase()) {
    'SG' => singapore,
    'JP' => tokyo,
    'HK' => hongKong,
    'TW' => taipei,
    _ => standard,
  };
}

final localAnchor = globePoint(121.5, 31.2);

List<GlobeDot> globeRoute(String? region, bool global) {
  final end = irisCountries[region];
  if (end == null) return const [];
  final a = localAnchor;
  final b = globePoint(end.$1, end.$2);
  final omega = math.acos((a.x * b.x + a.y * b.y + a.z * b.z).clamp(-1, 1));
  final sine = math.sin(omega);
  final lift = Orbit.forRegion(region).lift * (global ? 1.38 : 1);
  GlobeDot at(double t) {
    final scale = (1 + lift * math.sin(math.pi * t)) / sine;
    final u = math.sin((1 - t) * omega) * scale,
        v = math.sin(t * omega) * scale;
    return (
      x: a.x * u + b.x * v,
      y: a.y * u + b.y * v,
      z: a.z * u + b.z * v,
      land: false,
    );
  }

  return [for (var i = 0; i <= 44; i++) at(i / 44)];
}

double longitudeDelta(double from, double to) => (to - from + 180) % 360 - 180;

(double, double) orbitFocus(String region) {
  final (lon, lat) = irisCountries[region]!;
  return (
    121.5 + longitudeDelta(121.5, lon) * .58,
    ((lat + 31.2) * .5 - 2).clamp(-42.0, 52.0),
  );
}
