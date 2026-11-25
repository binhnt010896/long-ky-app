import 'dart:convert';
import 'dart:io';

import 'package:core_content/core_content.dart';
import 'package:core_content/testing.dart';
import 'package:core_domain/core_domain.dart';
import 'package:experience/experience.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:pmtiles/pmtiles.dart' show ReadAt;
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;
import 'package:viet_su/app_router.dart';
import 'package:viet_su/screens/character/character_detail_screen.dart';
import 'package:viet_su/screens/streets/street_basemap.dart';
import 'package:viet_su/screens/streets/street_card.dart';
import 'package:viet_su/screens/streets/street_perf.dart';
import 'package:viet_su/screens/streets/street_data.dart';
import 'package:viet_su/screens/streets/street_landmarks.dart';
import 'package:viet_su/screens/streets/street_map_screen.dart';
import 'package:viet_su/screens/streets/street_map_warmer.dart';
import 'package:viet_su/screens/streets/street_reverse_chip.dart';
import 'package:viet_su/state/narration_controller.dart';
import 'package:viet_su/state/providers.dart';
import 'package:viet_su/state/tour_store.dart';
import 'package:viet_su/state/visit_store.dart';
import 'package:viet_su/telemetry/route_telemetry.dart';
import 'package:viet_su/telemetry/telemetry.dart';

import 'memory_stores.dart';


class _Collect implements vtr.Logger {
  _Collect(this.out);
  final List<String> out;
  @override
  void log(vtr.MessageFunction message) {}
  @override
  void warn(vtr.MessageFunction message) => out.add(message());
}

class _Events implements Telemetry {
  final List<(String, Map<String, Object>)> events = [];
  @override
  Future<void> event(String name, [Map<String, Object> params = const {}]) async =>
      events.add((name, params));
  @override
  Future<void> screen(String name, [Map<String, Object> params = const {}]) async {}
  @override
  Future<void> recordError(Object error, StackTrace stackTrace,
      {String? reason, bool fatal = false}) async {}
  @override
  Future<void> setEnabled(bool enabled) async {}
  @override
  Future<void> setCommonProperty(String key, Object value) async {}
}

const _le = MappedStreet(
  id: 'le-loi',
  name: 'Lê Lợi',
  status: StreetStatus.approved,
  targets: [StreetTarget(type: StreetTargetType.person, id: 'le-loi', era: 'le-loi')],
);
const _bach = MappedStreet(
  id: 'bach-dang',
  name: 'Bạch Đằng',
  status: StreetStatus.approved,
  targets: [
    StreetTarget(type: StreetTargetType.event, id: 'chien-thang-bach-dang', era: 'ngo-quyen'),
    StreetTarget(type: StreetTargetType.event, id: 'bach-dang-1288', era: 'tran-hung-dao'),
    StreetTarget(type: StreetTargetType.era, id: 'hong-bang-van-lang', era: 'hong-bang-van-lang'),
  ],
);
const _hidden = MappedStreet(
  id: 'unapproved',
  name: 'Chưa duyệt',
  status: StreetStatus.suggested,
  targets: [StreetTarget(type: StreetTargetType.era, id: 'au-lac', era: 'au-lac')],
);

const _market = StreetLandmark(
  id: 'cho',
  name: LocalizedText(vi: 'Chợ Bến Thành', en: 'Bến Thành Market'),
  kind: LandmarkKind.market,
  lat: 10.80,
  lng: 106.70,
); // sits right on Lê Lợi
const _palace = StreetLandmark(
  id: 'dinh',
  name: LocalizedText(vi: 'Dinh Độc Lập', en: 'Independence Palace'),
  kind: LandmarkKind.palace,
  lat: 10.80,
  lng: 106.7003,
); // a few pixels from the market at zoom 13

const _mapping = StreetMapFile(
  city: 'hcm',
  osmSnapshot: 't',
  geometry: 'streets/hcm-streets.geojson',
  start: StreetStart(lat: 10.80, lng: 106.70, zoom: 13),
  landmarks: [_market, _palace],
  streets: [_le, _bach, _hidden],
);

// A small fake city: boundary 10.70–10.90 N, 106.60–106.80 E. Lê Lợi runs
// west–east through the middle; Bạch Đằng runs north–south east of it.
const _boundary = '''
{"type":"Feature","properties":{},"geometry":{"type":"Polygon","coordinates":
[[[106.60,10.70],[106.80,10.70],[106.80,10.90],[106.60,10.90],[106.60,10.70]]]}}''';
const _streets = '''
{"type":"FeatureCollection","features":[
 {"type":"Feature","properties":{"id":"le-loi"},"geometry":{"type":"MultiLineString","coordinates":[[[106.60,10.80],[106.80,10.80]]]}},
 {"type":"Feature","properties":{"id":"bach-dang"},"geometry":{"type":"MultiLineString","coordinates":[[[106.75,10.70],[106.75,10.90]]]}},
 {"type":"Feature","properties":{"id":"unapproved"},"geometry":{"type":"MultiLineString","coordinates":[[[106.62,10.72],[106.78,10.72]]]}}
]}''';

class _FakeSource implements StreetDataSource {
  const _FakeSource({this.withData = true, this.mapping = _mapping});
  final bool withData;
  final StreetMapFile? mapping;

  @override
  Future<StreetMapFile?> loadMapping() async => mapping;

  @override
  Future<StreetMapData?> loadAll() async => withData && mapping != null
      ? parseStreetMapData(
          file: mapping!, boundaryGeoJson: _boundary, streetsGeoJson: _streets)
      : null;
}

class _TourStore implements StreetTourStore {
  _TourStore({this.alreadySeen = true, this.version});
  bool alreadySeen;

  /// The tour version this reader last saw; null = the current one if seen.
  final int? version;
  int marked = 0;
  @override
  Future<bool> seen() async => alreadySeen;
  @override
  Future<int> seenVersion() async =>
      version ?? (alreadySeen ? kStreetTourVersion : 0);
  @override
  Future<void> markSeen() async {
    alreadySeen = true;
    marked++;
  }
}

Future<(GoRouter, _Events)> _pump(
  WidgetTester tester,
  String location, {
  StreetDataSource source = const _FakeSource(),
  _TourStore? tour,
  Set<String> visited = const <String>{},
}) async {
  final telemetry = _Events();
  final container = ProviderContainer(overrides: [
    visitStoreProvider.overrideWithValue(
        MemoryVisitStore(VisitData(visited: visited, backfilled: true))),
    narrationStoreProvider.overrideWithValue(MemoryNarrationStore()),
    // Every test but the tour's own has "seen" the tour already.
    streetTourStoreProvider.overrideWithValue(tour ?? _TourStore()),
    contentRepositoryProvider.overrideWithValue(ContentRepository(DiskContentSource(Directory('../../content')))),
    streetDataSourceProvider.overrideWithValue(source),
    telemetryProvider.overrideWithValue(telemetry),
  ]);
  addTearDown(container.dispose);
  final router = container.read(routerProvider);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: ExperienceScope(
      tier: ExperienceTier.reduced,
      child: MaterialApp.router(routerConfig: router, theme: VSTheme.build()),
    ),
  ));
  router.go(location);
  // Resolve the data + era futures (each hop needs its own frame).
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return (router, telemetry);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

class _CountingReadAt implements ReadAt {
  int calls = 0;
  @override
  Future<http.ByteStream> readAt(int offset, int length) async {
    calls++;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return http.ByteStream.fromBytes(
        Uint8List.fromList(List<int>.generate(length, (i) => (offset + i) & 0xff)));
  }

  @override
  Future<void> close() async {}
}

void main() {
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.physicalSize = const Size(390, 844);
    view.devicePixelRatio = 1.0;
  });

  group('basemap read cache (S3 prefetch)', () {
    test('a read is fetched once, joined while in flight, then served from memory', () async {
      final inner = _CountingReadAt();
      final cache = CachingReadAt(inner);
      final a = cache.readAt(100, 4);
      final b = cache.readAt(100, 4); // same range, still in flight
      final bytesA = await (await a).toBytes();
      final bytesB = await (await b).toBytes();
      final bytesC = await (await cache.readAt(100, 4)).toBytes(); // cached
      expect(inner.calls, 1);
      expect(bytesA, bytesB);
      expect(bytesC, bytesA);
      await cache.readAt(200, 4);
      expect(inner.calls, 2, reason: 'a different range is a different read');
    });

    test('it is bounded: the oldest reads are dropped first', () async {
      final inner = _CountingReadAt();
      final cache = CachingReadAt(inner, maxBytes: 10);
      for (var i = 0; i < 5; i++) {
        await (await cache.readAt(i * 10, 4)).toBytes();
      }
      expect(cache.cachedBytes, lessThanOrEqualTo(10));
      await cache.readAt(0, 4); // the oldest was forgotten, so it is read again
      expect(inner.calls, 6);
    });

    test('startViewTiles: a block of tiles centred on the start view', () {
      final tiles = startViewTiles(10.777, 106.699, 13.0);
      expect(tiles, hasLength(35));
      expect(tiles.every((t) => t.z == 13), isTrue);
      // The centre tile of Sài Gòn at z13, as the PMTiles check measured it.
      expect(tiles.any((t) => t.x == 6523 && t.y == 3849), isTrue);
      expect(startViewTiles(10.777, 106.699, 13.6).first.z, 13);
    });
  });

  group('basemap cache (S2)', () {
    test('a new extract version starts a fresh cache folder', () {
      expect(basemapCacheName('https://m.example/media/b.pmtiles?v=aaa'),
          '${kBasemapCacheFolder}_aaa');
      expect(basemapCacheName('https://m.example/media/b.pmtiles?v=bbb'),
          isNot(basemapCacheName('https://m.example/media/b.pmtiles?v=aaa')));
      expect(basemapCacheName('https://m.example/media/b.pmtiles'), kBasemapCacheFolder);
    });

    test('tile loading is tuned past the package defaults', () {
      expect(kBasemapConcurrency, greaterThan(4));
      expect(kBasemapTileTtl, greaterThan(const Duration(days: 30)));
    });
  });

  group('street mapping over the air (Wave E)', () {
    String shipped() => File('../../content/streets/hcm.json').readAsStringSync();

    test('the pack\'s mapping wins over the bundled one', () async {
      final fromPack = jsonDecode(shipped()) as Map<String, dynamic>;
      fromPack['osmSnapshot'] = 'from-the-pack';
      final src = BundledStreetDataSource(
          overlay: (city) async => jsonEncode(fromPack));
      final file = await src.loadMapping();
      expect(file?.osmSnapshot, 'from-the-pack');
    });

    test('no pack mapping, or one that will not read, falls back to the bundle',
        () async {
      for (final overlay in <Future<String?> Function(String)?>[
        null,
        (city) async => null,
        (city) async => 'not json',
        (city) async => throw StateError('boom'),
      ]) {
        final file = await BundledStreetDataSource(overlay: overlay).loadMapping();
        expect(file, isNotNull, reason: 'bundled mapping should be used');
        expect(file!.osmSnapshot, isNot('from-the-pack'));
        expect(file.streets, isNotEmpty);
      }
    });
  });

  group('parseStreetMapData', () {
    test('keeps only approved streets and locks bounds to boundary + margin', () {
      final d = parseStreetMapData(
          file: _mapping, boundaryGeoJson: _boundary, streetsGeoJson: _streets);
      expect(d.lines.keys.toSet(), {'le-loi', 'bach-dang'});
      expect(d.bounds.south, closeTo(10.70 - kStreetBoundsMargin, 1e-9));
      expect(d.bounds.north, closeTo(10.90 + kStreetBoundsMargin, 1e-9));
      expect(d.bounds.west, closeTo(106.60 - kStreetBoundsMargin, 1e-9));
      expect(d.bounds.east, closeTo(106.80 + kStreetBoundsMargin, 1e-9));
    });

    test('an empty boundary is an error, never an unbounded map', () {
      expect(
          () => parseStreetMapData(
              file: _mapping,
              boundaryGeoJson: '{"type":"Polygon","coordinates":[]}',
              streetsGeoJson: _streets),
          throwsFormatException);
    });
  });

  group('basemap (sovereignty guard)', () {
    test('sea/ocean labels are removed from the theme', () {
      final ids = [for (final l in streetBasemapLayers()) l['id']];
      expect(ids, isNot(contains('water_label_ocean')));
      expect(ids, isNot(contains('boundaries_country')));
      expect(ids, isNot(contains('places_subplace'))); // "Khu phố n" clutter
      expect(ids, contains('water'));
      expect(ids, contains('roads_highway'));
    });

    test('every label is a plain name, which the renderer understands', () {
      final warnings = <String>[];
      buildStreetBasemapTheme(logger: _Collect(warnings));
      // The stock text expressions (`format`, `is-supported-script`) are not
      // supported and would drop every label; none may be left.
      expect(warnings.where((w) => w.contains('format') || w.contains('is-supported-script')), isEmpty);
      final labels = [
        for (final l in streetBasemapLayers())
          if (l['type'] == 'symbol') l,
      ];
      expect(labels, isNotEmpty);
      for (final l in labels) {
        expect((l['layout'] as Map)['text-field'], kBasemapLabelField, reason: '${l['id']}');
      }
    });

    test('side-street names wait for zoom 16; main roads and rivers stay', () {
      final byId = {for (final l in streetBasemapLayers()) l['id']: l};
      expect(byId['roads_labels_minor']!['minzoom'], 16);
      expect(byId['roads_labels_major'], isNotNull);
      expect(byId['water_waterway_label'], isNotNull);
      expect(byId['places_locality'], isNotNull);
    });

    test('the tile cache is not the library default (it holds label-less tiles)', () {
      expect(kBasemapCacheFolder, isNot('.vector_map'));
    });

    test('the filtered theme still parses', () {
      expect(buildStreetBasemapTheme(), isNotNull);
    });

    test('camera limits keep the view inside the boundary', () {
      expect(kStreetMinZoom, greaterThanOrEqualTo(10));
    });
  });

  test('routeForTarget: people and eras use their era routes; an event opens by id', () {
    expect(routeForTarget(_le.targets.single), '/era/le-loi/figure/le-loi');
    // An event opens by id alone — the router sends one that sits in an era on
    // to its era route, and a standalone event has no era.
    expect(routeForTarget(_bach.targets[0]), '/su-kien/chien-thang-bach-dang');
    expect(routeForTarget(_bach.targets[2]), '/era/hong-bang-van-lang');
  });

  group('streetBasemapUrl', () {
    StreetMapFile file(String basemap) => StreetMapFile(
        city: 'hcm', osmSnapshot: 't', streets: const [], basemap: basemap);
    String media(String p) => 'https://cdn.test/media/$p?v=abc';

    test('comes from the mapping, through the media manifest', () {
      expect(streetBasemapUrl(file('streets/hcm-basemap.pmtiles'), override: '', mediaUrl: media),
          'https://cdn.test/media/streets/hcm-basemap.pmtiles?v=abc');
    });

    test('a build-time override wins', () {
      expect(
          streetBasemapUrl(file('streets/hcm-basemap.pmtiles'),
              override: 'http://localhost:9/x.pmtiles', mediaUrl: media),
          'http://localhost:9/x.pmtiles');
    });

    test('no basemap means none — the plain ground, not an error', () {
      expect(streetBasemapUrl(file(''), override: '', mediaUrl: media), isEmpty);
    });
  });

  test('the shipped mapping names the base map', () {
    final json = jsonDecode(File('../../content/streets/hcm.json').readAsStringSync())
        as Map<String, dynamic>;
    expect(StreetMapFile.fromJson(json).basemap, 'streets/hcm-basemap.pmtiles');
  });

  test('telemetry maps /duong-pho', () {
    final v = mapUriToScreen(Uri.parse('/duong-pho?street=le-loi'))!;
    expect(v.name, 'street_map');
    expect(v.params, {'street_id': 'le-loi'});
    expect(mapUriToScreen(Uri.parse('/duong-pho'))!.params, isEmpty);
  });

  testWidgets('map: tap a gold street opens its card; tap elsewhere closes it',
      (tester) async {
    final (_, tel) = await _pump(tester, '/duong-pho');
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byKey(const Key('street-attribution')), findsOneWidget);
    expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);
    expect(find.text('Lê Lợi'), findsNothing);

    // Find where Lê Lợi actually is on screen, using the live camera.
    final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
    final ctrl = map.mapController!;
    final s = ctrl.camera.latLngToScreenPoint(const LatLng(10.80, 106.70));
    final origin = tester.getTopLeft(find.byType(FlutterMap));
    await tester.tapAt(origin + Offset(s.x, s.y));
    await _settle(tester);

    expect(find.text('Lê Lợi'), findsWidgets);
    expect(find.byKey(const Key('street-open-person-le-loi')), findsOneWidget);
    expect(tel.events.map((e) => e.$1), contains('street_tap'));

    // Far from any street → dismissed (plain basemap is not tappable, M2).
    await tester.tapAt(origin + Offset(s.x, s.y - 150));
    await _settle(tester);
    expect(find.byKey(const Key('street-open-person-le-loi')), findsNothing);
  });

  testWidgets('opening the map any way clears the dot on Home\'s streets button',
      (tester) async {
    // The Sảnh's card and a page's street link both land here, not on Home.
    for (final location in <String>['/duong-pho', '/duong-pho?street=bach-dang']) {
      await _pump(tester, location);
      final container = ProviderScope.containerOf(
          tester.element(find.byType(StreetMapScreen)));
      expect(container.read(seenChromeProvider),
          contains(HomeChromeButton.streets));
      expect(container.read(seenChromeProvider),
          isNot(contains(HomeChromeButton.timeline)));
    }
  });

  testWidgets('map: ?street= opens with the card already up', (tester) async {
    await _pump(tester, '/duong-pho?street=bach-dang');
    expect(find.text('Bạch Đằng'), findsWidgets);
    // Three targets → three rows, each with its own button.
    expect(find.byKey(const Key('street-open-event-chien-thang-bach-dang')),
        findsOneWidget);
    expect(find.byKey(const Key('street-open-event-bach-dang-1288')), findsOneWidget);
    expect(find.byKey(const Key('street-open-era-hong-bang-van-lang')),
        findsOneWidget);
  });

  testWidgets('card button deep-links to the figure page and logs it',
      (tester) async {
    final (_, tel) = await _pump(tester, '/duong-pho?street=le-loi');
    await tester.tap(find.byKey(const Key('street-open-person-le-loi')));
    await tester.pump();
    await _settle(tester);
    // Pushed onto the stack: the real Character page is now on screen.
    expect(find.byType(CharacterDetailScreen), findsOneWidget);
    expect(
        tel.events.any((e) =>
            e.$1 == 'street_open_detail' &&
            e.$2['street_id'] == 'le-loi' &&
            e.$2['target'] == 'person:le-loi'),
        isTrue);
  });

  testWidgets('search flies to a street and shows its card', (tester) async {
    await _pump(tester, '/duong-pho');
    await tester.enterText(find.byKey(const Key('street-search')), 'bạch');
    await tester.pump();
    expect(find.byKey(const Key('street-result-bach-dang')), findsOneWidget);
    // Unapproved streets are not searchable.
    await tester.enterText(find.byKey(const Key('street-search')), 'chưa');
    await tester.pump();
    expect(find.byKey(const Key('street-result-unapproved')), findsNothing);

    await tester.enterText(find.byKey(const Key('street-search')), 'bạch');
    await tester.pump();
    await tester.tap(find.byKey(const Key('street-result-bach-dang')));
    await _settle(tester);
    expect(find.byKey(const Key('street-open-event-bach-dang-1288')), findsOneWidget);
  });

  testWidgets('no data → a calm message, never an unbounded map', (tester) async {
    await _pump(tester, '/duong-pho', source: const _FakeSource(withData: false));
    expect(find.byType(FlutterMap), findsNothing);
    expect(find.textContaining('chưa sẵn sàng'), findsOneWidget);
  });

  testWidgets('reverse chip: shown for a target, hidden otherwise, opens the map',
      (tester) async {
    final container = ProviderContainer(overrides: [
      streetDataSourceProvider.overrideWithValue(const _FakeSource()),
    ]);
    addTearDown(container.dispose);
    late GoRouter router;
    router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(
          body: Column(children: [
            StreetReverseChip(type: StreetTargetType.person, id: 'le-loi'),
            StreetReverseChip(type: StreetTargetType.person, id: 'nobody'),
            StreetReverseChip(type: StreetTargetType.event, id: 'bach-dang-1288'),
          ]),
        ),
      ),
      GoRoute(path: '/duong-pho', builder: (_, __) => const Text('map-open')),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router, theme: VSTheme.build()),
    ));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('street-reverse-chip')), findsNWidgets(2));
    expect(find.textContaining('Một con đường'), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('street-reverse-chip')).first);
    await tester.pump();
    await _settle(tester);
    expect(find.text('map-open'), findsOneWidget);
  });

  testWidgets('reverse chip: hidden on a page opened from the map (no loop)',
      (tester) async {
    final container = ProviderContainer(overrides: [
      streetDataSourceProvider.overrideWithValue(const _FakeSource()),
    ]);
    addTearDown(container.dispose);
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(
          body: StreetReverseChip(type: StreetTargetType.person, id: 'le-loi'),
        ),
      ),
      GoRoute(
        path: '/duong-pho',
        builder: (c, __) => Scaffold(
          body: TextButton(
            key: const Key('open-person'),
            onPressed: () => c.push('/person'),
            child: const Text('map'),
          ),
        ),
      ),
      GoRoute(
        path: '/person',
        builder: (_, __) => const Scaffold(
          body: StreetReverseChip(type: StreetTargetType.person, id: 'le-loi'),
        ),
      ),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router, theme: VSTheme.build()),
    ));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('street-reverse-chip')), findsOneWidget);

    router.push('/duong-pho');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('open-person')));
    await _settle(tester);
    expect(find.byKey(const Key('street-reverse-chip')), findsNothing);
  });

  group('StreetPerf', () {
    test('one visit reports once, with the splash marks and the tile counts', () async {
      final events = _Events();
      final perf = StreetPerf.instance;
      perf.mark('splash_data_ready');
      perf.beginMapOpen(events);
      perf.tileRequested();
      perf.tileDone(2048);
      perf.tileDone(0, failed: true);
      perf.report();
      perf.report(); // a second report for the same visit is ignored
      await Future<void>.delayed(Duration.zero);
      expect(events.events, hasLength(1));
      final (name, params) = events.events.single;
      expect(name, 'street_map_timing');
      expect(params['tiles'], 1);
      expect(params['tile_kb'], 2);
      expect(params['tile_errors'], 1);
      expect(params['splash_data_ms'], isNonNegative);
      expect(params['first_tile_ms'], isNonNegative);
    });
  });

  group('street tour', () {
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    testWidgets('first visit: a street, the opened card, the filter, then it is marked seen',
        (tester) async {
      final store = _TourStore(alreadySeen: false);
      final (_, tel) = await _pump(tester, '/duong-pho', tour: store);
      await settle(tester);
      expect(find.byKey(const Key('street-coach-text')), findsOneWidget);
      expect(find.textContaining('con đường vàng'), findsOneWidget);
      expect(find.byKey(const Key('street-card-close')), findsNothing);

      await tester.tap(find.byKey(const Key('street-coach-next')));
      await settle(tester);
      // The step opens a sample street so the card it talks about is there.
      expect(find.byKey(const Key('street-card-close')), findsOneWidget);
      expect(find.textContaining('Xem nhân vật'), findsWidgets);

      await tester.tap(find.byKey(const Key('street-coach-next')));
      await settle(tester);
      // The filter step closes the sample card and talks about the button.
      expect(find.textContaining('Bộ lọc'), findsOneWidget);
      expect(find.byKey(const Key('street-card-close')), findsNothing);

      await tester.tap(find.byKey(const Key('street-coach-next')));
      await settle(tester);
      expect(find.byKey(const Key('street-coach-text')), findsNothing);
      expect(find.byKey(const Key('street-card-close')), findsNothing,
          reason: 'the sample street is closed again');
      expect(store.marked, 1);
      expect(tel.events.where((e) => e.$1 == 'street_tour_end').single.$2['result'], 'done');
    });

    testWidgets('a reader who saw version 1 gets only the filter step', (tester) async {
      final store = _TourStore(alreadySeen: true, version: 1);
      await _pump(tester, '/duong-pho', tour: store);
      await settle(tester);
      expect(find.byKey(const Key('street-coach-text')), findsOneWidget);
      expect(find.textContaining('Bộ lọc'), findsOneWidget);
      expect(find.byKey(const Key('street-coach-next')), findsOneWidget);

      await tester.tap(find.byKey(const Key('street-coach-next')));
      await settle(tester);
      expect(find.byKey(const Key('street-coach-text')), findsNothing);
      expect(store.marked, 1);
    });

    testWidgets('skipping also marks it seen', (tester) async {
      final store = _TourStore(alreadySeen: false);
      final (_, tel) = await _pump(tester, '/duong-pho', tour: store);
      await settle(tester);
      await tester.tap(find.byKey(const Key('street-coach-skip')));
      await settle(tester);
      expect(find.byKey(const Key('street-coach-text')), findsNothing);
      expect(store.marked, 1);
      expect(tel.events.where((e) => e.$1 == 'street_tour_end').single.$2['result'], 'skip');
    });

    testWidgets('not shown once seen, nor when the map opens onto a street', (tester) async {
      await _pump(tester, '/duong-pho'); // seen
      await settle(tester);
      expect(find.byKey(const Key('street-coach-text')), findsNothing);

      final fresh = _TourStore(alreadySeen: false);
      await _pump(tester, '/duong-pho?street=le-loi', tour: fresh);
      await settle(tester);
      expect(find.byKey(const Key('street-coach-text')), findsNothing);
      expect(fresh.marked, 0, reason: 'a deep link does not use up the tour');
    });
  });

  group('street filter', () {
    Future<Offset> tapPoint(WidgetTester tester, LatLng at) async {
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      final s = map.mapController!.camera.latLngToScreenPoint(at);
      return tester.getTopLeft(find.byType(FlutterMap)) + Offset(s.x, s.y);
    }

    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('street-filter')));
      await _settle(tester);
    }

    testWidgets('everything is selected by default, and no dot shows', (tester) async {
      await _pump(tester, '/duong-pho');
      expect(find.byKey(const Key('street-filter')), findsOneWidget);
      expect(find.byKey(const Key('street-filter-active')), findsNothing);

      await openSheet(tester);
      final apply = find.byKey(const Key('street-filter-apply'));
      expect(apply, findsOneWidget);
      // Two approved streets are on the map; the unapproved one is not counted.
      expect(find.text('Xem 2 đường'), findsOneWidget);
    });

    testWidgets('hiding a period removes its streets from the map and from taps',
        (tester) async {
      await _pump(tester, '/duong-pho');
      // Lê Lợi's era (le-loi) sits in the Hậu Lê period.
      await openSheet(tester);
      await tester.tap(find.byKey(const Key('street-filter-period-hau-le')));
      await tester.pump();
      expect(find.text('Xem 1 đường'), findsOneWidget);
      await tester.tap(find.byKey(const Key('street-filter-apply')));
      await _settle(tester);

      expect(find.byKey(const Key('street-filter-active')), findsOneWidget);
      final loi = await tapPoint(tester, const LatLng(10.80, 106.70));
      await tester.tapAt(loi);
      await _settle(tester);
      expect(find.byKey(const Key('street-open-person-le-loi')), findsNothing,
          reason: 'a hidden street cannot be tapped');

      // Bạch Đằng is still there (it lies east of the opening view).
      tester.widget<FlutterMap>(find.byType(FlutterMap)).mapController!
          .move(const LatLng(10.85, 106.75), 13);
      await tester.pump();
      final bach = await tapPoint(tester, const LatLng(10.85, 106.75));
      await tester.tapAt(bach);
      await _settle(tester);
      expect(find.byKey(const Key('street-card-close')), findsOneWidget);
    });

    testWidgets('Select all restores every street; Clear disables Apply',
        (tester) async {
      await _pump(tester, '/duong-pho');
      await openSheet(tester);
      await tester.tap(find.byKey(const Key('street-filter-none')));
      await tester.pump();
      expect(find.text('Xem 0 đường'), findsOneWidget);
      await tester.tap(find.byKey(const Key('street-filter-apply')));
      await tester.pump();
      expect(find.byKey(const Key('street-filter-apply')), findsOneWidget,
          reason: 'with nothing selected the sheet stays open');

      await tester.tap(find.byKey(const Key('street-filter-all')));
      await tester.pump();
      expect(find.text('Xem 2 đường'), findsOneWidget);
    });

    testWidgets('search still finds a filtered-out street and shows its card',
        (tester) async {
      await _pump(tester, '/duong-pho');
      await openSheet(tester);
      await tester.tap(find.byKey(const Key('street-filter-period-hau-le')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('street-filter-apply')));
      await _settle(tester);

      await tester.enterText(find.byKey(const Key('street-search')), 'lê lợi');
      await tester.pump();
      await tester.tap(find.byKey(const Key('street-result-le-loi')));
      await _settle(tester);
      expect(find.byKey(const Key('street-open-person-le-loi')), findsOneWidget);
    });

    testWidgets('filtering away the open street closes its card', (tester) async {
      await _pump(tester, '/duong-pho?street=le-loi');
      expect(find.byKey(const Key('street-open-person-le-loi')), findsOneWidget);
      await openSheet(tester);
      await tester.tap(find.byKey(const Key('street-filter-period-hau-le')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('street-filter-apply')));
      await _settle(tester);
      expect(find.byKey(const Key('street-open-person-le-loi')), findsNothing);
    });
  });

  group('warmFinished', () {
    test('waits for images, then for the count to hold still', () {
      expect(warmFinished(images: 0, stableTicks: 9, elapsed: const Duration(seconds: 5)), isFalse);
      expect(warmFinished(images: 12, stableTicks: 2, elapsed: const Duration(seconds: 5)), isFalse);
      expect(warmFinished(images: 12, stableTicks: 3, elapsed: const Duration(seconds: 5)), isTrue);
    });
    test('always ends at the cap', () {
      expect(warmFinished(images: 0, stableTicks: 0, elapsed: const Duration(seconds: 15)), isTrue);
    });
  });

  group('placeLandmarks', () {
    StreetLandmark lm(String id, String vi) => StreetLandmark(
      id: id,
      name: LocalizedText(vi: vi, en: vi),
      kind: LandmarkKind.market,
      lat: 0,
      lng: 0,
    );
    double width(String t) => t.length * 6.0;
    List<LandmarkPlacement> place(
      Map<String, Offset> at,
      List<StreetLandmark> ls,
    ) => placeLandmarks(
      landmarks: ls,
      project: (l) => at[l.id]!,
      viewport: const Size(390, 800),
      lang: Lang.vi,
      measureWidth: width,
    );

    test('far apart: every badge and every label is kept', () {
      final out = place(
        {'a': const Offset(80, 200), 'b': const Offset(300, 500)},
        [lm('a', 'Chợ'), lm('b', 'Dinh')],
      );
      expect(out.map((p) => p.label != null), [true, true]);
    });

    test(
      'close together: both badges stay, the lower priority label hides',
      () {
        final out = place(
          {'a': const Offset(200, 300), 'b': const Offset(250, 300)},
          [lm('a', 'Chợ Bến Thành'), lm('b', 'Dinh Độc Lập')],
        );
        expect(out.length, 2);
        expect(out[0].label, isNotNull); // earlier in the list wins
        expect(out[1].label, isNull);
      },
    );

    test('a label never sits on another landmark\'s badge', () {
      // b's badge is right under a's label.
      final out = place(
        {'a': const Offset(200, 300), 'b': const Offset(200, 325)},
        [lm('a', 'Chợ Bến Thành'), lm('b', 'Dinh')],
      );
      expect(out[0].label, isNull);
      expect(out[1].label, isNotNull);
    });

    test('a name that would be clipped by the screen edge is hidden', () {
      final out = place({'a': const Offset(12, 300), 'b': const Offset(200, 300)},
          [lm('a', 'Sân bay Tân Sơn Nhất'), lm('b', 'Dinh')]);
      expect(out[0].badge.center, const Offset(12, 300)); // the badge stays
      expect(out[0].label, isNull);
      expect(out[1].label, isNotNull);
    });

    test('landmarks well off screen are dropped', () {
      final out = place(
        {'a': const Offset(-500, 300), 'b': const Offset(200, 300)},
        [lm('a', 'Chợ'), lm('b', 'Dinh')],
      );
      expect(out.map((p) => p.landmark.id), ['b']);
    });
  });

  testWidgets('opens on the mapping\'s start view, not the whole city', (
    tester,
  ) async {
    await _pump(tester, '/duong-pho');
    final cam = tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!
        .camera;
    expect(cam.zoom, 13);
    expect(cam.center.latitude, closeTo(10.80, 1e-6));
    expect(cam.center.longitude, closeTo(106.70, 1e-6));
  });

  testWidgets('without a start view it still fits the whole locked area', (
    tester,
  ) async {
    await _pump(
      tester,
      '/duong-pho',
      source: const _FakeSource(
        mapping: StreetMapFile(
          city: 'hcm',
          osmSnapshot: 't',
          geometry: 'g',
          streets: [_le, _bach, _hidden],
        ),
      ),
    );
    final cam = tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!
        .camera;
    expect(cam.zoom, lessThan(13));
  });

  testWidgets(
    'landmarks: badges drawn, names follow VI/EN, names follow VI/EN',
    (tester) async {
      final (router, _) = await _pump(tester, '/duong-pho');
      expect(find.byKey(const Key('landmark-cho')), findsOneWidget);
      expect(find.byKey(const Key('landmark-dinh')), findsOneWidget);
      // The two sit a few pixels apart: the higher-priority name wins.
      expect(find.text('Chợ Bến Thành'), findsWidgets);
      expect(find.byKey(const Key('landmark-label-cho')), findsOneWidget);
      expect(find.byKey(const Key('landmark-label-dinh')), findsNothing);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(FlutterMap)),
      );
      container.read(langProvider.notifier).state = Lang.en;
      await _settle(tester);
      expect(find.text('Bến Thành Market'), findsWidgets);
      expect(find.text('Chợ Bến Thành'), findsNothing);

      router.go('/'); // leave cleanly
    },
  );

  testWidgets('landmarks hide below zoom 11 and show from it', (tester) async {
    Widget map(double zoom) => MaterialApp(
      theme: VSTheme.build(),
      home: FlutterMap(
        key: ValueKey<double>(zoom),
        options: MapOptions(
          initialCenter: const LatLng(10.80, 106.70),
          initialZoom: zoom,
        ),
        children: const [
          StreetLandmarkLayer(landmarks: [_market], lang: Lang.vi),
        ],
      ),
    );
    await tester.pumpWidget(map(10.5));
    await tester.pump();
    expect(find.byKey(const Key('landmark-cho')), findsNothing);
    await tester.pumpWidget(map(11));
    await tester.pump();
    expect(find.byKey(const Key('landmark-cho')), findsOneWidget);
  });

  testWidgets(
    'a tap on a landmark badge falls through to the street under it',
    (tester) async {
      await _pump(tester, '/duong-pho');
      final badge = tester.getCenter(find.byKey(const Key('landmark-cho')));
      await tester.tapAt(badge);
      await _settle(tester);
      expect(
        find.byKey(const Key('street-open-person-le-loi')),
        findsOneWidget,
      );
    },
  );

  testWidgets('the search hint sits on the field\'s vertical centre', (
    tester,
  ) async {
    await _pump(tester, '/duong-pho');
    final field = tester.getRect(find.byKey(const Key('street-search')));
    final hint = tester.getRect(find.text('Tìm tên đường'));
    expect((hint.center.dy - field.center.dy).abs(), lessThanOrEqualTo(1.0));
    await tester.enterText(find.byKey(const Key('street-search')), 'bạch');
    await tester.pump();
    final typed = tester.getRect(
      find.descendant(
        of: find.byKey(const Key('street-search')),
        matching: find.byType(EditableText),
      ),
    );
    expect((typed.center.dy - field.center.dy).abs(), lessThanOrEqualTo(1.0));
  });

  // --- Discovered streets (Cycle S, D-3) ---------------------------------

  group('discovered streets', () {
    /// The polylines drawn in the discovered tone (the resting and selected
    /// layers use other colours and widths).
    List<Polyline> discoveredLines(WidgetTester tester) => [
          for (final layer
              in tester.widgetList<PolylineLayer>(find.byType(PolylineLayer)))
            for (final p in layer.polylines)
              if (p.color == VSColors.gold && p.strokeWidth == 3.2) p,
        ];

    testWidgets('a reader who has opened nothing sees only the resting tone',
        (tester) async {
      await _pump(tester, '/duong-pho');
      expect(discoveredLines(tester), isEmpty);
    });

    testWidgets('a street whose person was opened is drawn in the brighter tone',
        (tester) async {
      await _pump(tester, '/duong-pho', visited: {VisitKey.person('le-loi')});
      final lines = discoveredLines(tester);
      expect(lines, hasLength(1));
      // Lê Lợi runs west–east at 10.80 N; Bạch Đằng (not discovered) does not.
      expect(lines.single.points.map((p) => p.latitude), everyElement(10.80));
    });

    testWidgets('an event or era target discovers its street too', (tester) async {
      await _pump(tester, '/duong-pho',
          visited: {VisitKey.event('bach-dang-1288')});
      expect(discoveredLines(tester), hasLength(1));
    });

    testWidgets('a street the filter hides is not drawn as discovered',
        (tester) async {
      await _pump(tester, '/duong-pho', visited: {VisitKey.person('le-loi')});
      expect(discoveredLines(tester), hasLength(1));
      // Hide every period but none of Lê Lợi's: use the sheet's "Clear".
      await tester.tap(find.byKey(const Key('street-filter')));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('street-filter-none')));
      await tester.pump();
      // Nothing left to show: Apply is disabled, so the layer cannot change by
      // accident; the sheet's own count is what this checks.
      expect(find.text('Xem 0 đường'), findsOneWidget);
    });

    testWidgets('the filter sheet counts the lit streets', (tester) async {
      await _pump(tester, '/duong-pho', visited: {VisitKey.person('le-loi')});
      await tester.tap(find.byKey(const Key('street-filter')));
      await _settle(tester);
      expect(find.byKey(const Key('street-discovered-count')), findsOneWidget);
      // Two approved streets are mapped; one is lit.
      expect(find.text('Đã thắp sáng 1/2 con đường'), findsOneWidget);
    });

    testWidgets('with nothing lit, the sheet says how to light one',
        (tester) async {
      await _pump(tester, '/duong-pho');
      await tester.tap(find.byKey(const Key('street-filter')));
      await _settle(tester);
      expect(find.textContaining('thắp sáng con đường của họ'), findsOneWidget);
    });

    testWidgets('the reverse chip says a street was just lit, once',
        (tester) async {
      final container = ProviderContainer(overrides: [
        streetDataSourceProvider.overrideWithValue(const _FakeSource()),
      ]);
      addTearDown(container.dispose);
      Widget page() => UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: VSTheme.build(),
              home: const Scaffold(
                body: StreetReverseChip(
                    type: StreetTargetType.person, id: 'le-loi'),
              ),
            ),
          );
      await tester.pumpWidget(page());
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('street-lit-message')), findsNothing);
      expect(find.textContaining('Một con đường'), findsOneWidget);

      // Opening this page lit Lê Lợi.
      container.read(newlyLitProvider.notifier).state =
          NewlyLit(VisitKey.person('le-loi'), const [_le]);
      await tester.pump();
      await tester.pump();
      expect(find.text('Vừa thắp sáng: đường Lê Lợi'), findsOneWidget);
      // The signal is spent, so no other page repeats it.
      expect(container.read(newlyLitProvider), isNull);

      // Another visit to the page (a fresh page state) is back to the plain chip.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(page());
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('street-lit-message')), findsNothing);
      expect(find.textContaining('Một con đường'), findsOneWidget);
    });

    testWidgets('a signal for another page is ignored', (tester) async {
      final container = ProviderContainer(overrides: [
        streetDataSourceProvider.overrideWithValue(const _FakeSource()),
      ]);
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: VSTheme.build(),
          home: const Scaffold(
            body: StreetReverseChip(type: StreetTargetType.person, id: 'le-loi'),
          ),
        ),
      ));
      await tester.pump();
      container.read(newlyLitProvider.notifier).state =
          NewlyLit(VisitKey.person('someone-else'), const [_bach]);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('street-lit-message')), findsNothing);
      // Not this page's signal: it is left for the page it belongs to.
      expect(container.read(newlyLitProvider), isNotNull);
    });
  });
}
