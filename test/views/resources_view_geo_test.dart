import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/views/resources.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' hide context;

import '../helpers/app_paths.dart';
import '../helpers/test_app.dart';
import '../helpers/test_database_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory home;

  setUpAll(() async {
    home = Directory.systemTemp.createTempSync('flclash-resources-geo-');
    await useAppPaths(home);
  });

  tearDownAll(() {
    if (home.existsSync()) home.deleteSync(recursive: true);
  });

  Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      if (finder.evaluate().isNotEmpty) {
        return;
      }
    }
    fail('timed out waiting for $finder');
  }

  testWidgets('displays Concord default geoip.metadb and GeoSite.dat info', (
    tester,
  ) async {
    const size = Size(1000, 1000);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mmdb = File(join(home.path, 'geoip.metadb'))
      ..writeAsBytesSync(List.filled(1024, 1))
      ..setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
    final geosite = File(join(home.path, 'GeoSite.dat'))
      ..writeAsBytesSync(List.filled(2048, 2))
      ..setLastModifiedSync(DateTime.now().subtract(const Duration(days: 4)));
    addTearDown(() {
      if (mmdb.existsSync()) mmdb.deleteSync();
      if (geosite.existsSync()) geosite.deleteSync();
    });

    final container = ProviderContainer(
      overrides: [
        iconSetsProvider.overrideWith(() => TestIconSets(const [])),
        clashProvidersProvider.overrideWith(() => TestClashProviders(const [])),
        scriptsProvider.overrideWith(() => TestScripts(const [])),
        mitmModulesProvider.overrideWith(() => TestMitmModules(const [])),
      ],
    );
    addTearDown(container.dispose);
    container.read(viewSizeProvider.notifier).update((_) => size);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const TestApp(child: ResourcesView()),
      ),
    );
    final l10n = currentAppLocalizations;
    await pumpUntilFound(tester, find.text(1024.traffic.show));
    await pumpUntilFound(tester, find.text(2048.traffic.show));

    expect(find.text(l10n.daysAgo(2)), findsOneWidget);
    expect(find.text(l10n.daysAgo(4)), findsOneWidget);
    expect(tester.takeException(), null);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
