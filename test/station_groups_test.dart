import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radiozeit/data/model/radio.dart';
import 'package:radiozeit/data/model/station_groups.dart';
import 'package:radiozeit/features/radio_list/radio_list.dart';
import 'package:radiozeit/features/radio_list/radio_list_item.dart';
import 'package:radiozeit/features/radio_list/widget/radio_list_group.dart';
import 'package:radiozeit/l10n/app_localizations.dart';

AppRadio station(String prefix, String name,
    {List<Object> members = const [], bool? listSeparately, bool? membersExpanded}) {
  return AppRadio.fromJson({
    'id': prefix,
    'prefix': prefix,
    'provider': name,
    'members': members,
    if (listSeparately != null) 'listSeparately': listSeparately,
    if (membersExpanded != null) 'membersExpanded': membersExpanded,
  });
}

Map<String, Object?> member(String? prefix, String name) =>
    {'prefix': prefix, 'name': name, 'epgPrefix': prefix ?? ''};

// The shape the live API returns: two aggregated stations sharing members,
// guests without a station, and stations that broadcast on their own.
List<AppRadio> liveLike() => [
      station('alex', 'ALEX Radio'),
      station('frbb-berlin', 'FRBB Berlin', members: [
        member('piradio', 'Pi Radio'),
        member('frrapo', 'Freies Radio Potsdam - frrapó'),
        member(null, 'Radio PAX'),
        member('colaboradio', 'Colaboradio'),
      ]),
      station('frrapo', 'Freies Radio Potsdam - frrapó'),
      station('piradio', 'Pi Radio'),
      station('colaboradio', 'Colaboradio'),
      station('rkb', 'Radiokombinat Brandenburg', members: [
        member('frrapo', 'Freies Radio Potsdam - frrapó'),
        member('ginseng', 'Radio Ginseng'),
      ]),
      station('ginseng', 'Radio Ginseng'),
      station('wearebornfree', 'We are born free'),
    ];

void main() {
  group('StationGroups', () {
    test('keeps members off the top level, in the given order', () {
      final groups = StationGroups.of(liveLike());
      expect(groups.topLevel.map((r) => r.prefix),
          ['alex', 'frbb-berlin', 'rkb', 'wearebornfree']);
    });

    test('keeps a member flagged listSeparately at the top level too', () {
      final list = liveLike();
      list[list.indexWhere((r) => r.prefix == 'piradio')] =
          station('piradio', 'Pi Radio', listSeparately: true);
      final groups = StationGroups.of(list);
      expect(groups.topLevel.map((r) => r.prefix),
          ['alex', 'frbb-berlin', 'piradio', 'rkb', 'wearebornfree']);
      // Still under its parent, playing the same station.
      final frbb = list.firstWhere((r) => r.prefix == 'frbb-berlin');
      expect(
          groups
              .membersOf(frbb)
              .firstWhere((e) => e.member.prefix == 'piradio')
              .station
              ?.prefix,
          'piradio');
    });

    test('folds when listSeparately is false or missing', () {
      expect(station('piradio', 'Pi Radio').listSeparately, isFalse);
      final list = liveLike();
      list[list.indexWhere((r) => r.prefix == 'piradio')] =
          station('piradio', 'Pi Radio', listSeparately: false);
      expect(StationGroups.of(list).topLevel.map((r) => r.prefix),
          ['alex', 'frbb-berlin', 'rkb', 'wearebornfree']);
    });

    test('keeps a member at the top level when its parent is not listed', () {
      // A location filter that drops FRBB Berlin must not drop Pi Radio too.
      final groups = StationGroups.of([
        station('piradio', 'Pi Radio'),
        station('rkb', 'Radiokombinat Brandenburg',
            members: [member('frrapo', 'Freies Radio Potsdam - frrapó')]),
      ]);
      expect(groups.topLevel.map((r) => r.prefix), ['piradio', 'rkb']);
    });

    test('a station listing itself as a member stays at the top level', () {
      final groups = StationGroups.of([
        station('frbb-berlin', 'FRBB Berlin',
            members: [member('frbb-berlin', 'FRBB Berlin')]),
      ]);
      expect(groups.topLevel, hasLength(1));
      expect(groups.membersOf(groups.topLevel.single).single.station, isNull);
    });

    test('lists members alphabetically, with their stations resolved', () {
      final list = liveLike();
      final groups = StationGroups.of(list);
      final frbb = list.firstWhere((r) => r.prefix == 'frbb-berlin');
      final entries = groups.membersOf(frbb);

      expect(entries.map((e) => e.member.name), [
        'Colaboradio',
        'Freies Radio Potsdam - frrapó',
        'Pi Radio',
        'Radio PAX',
      ]);
      expect(entries.map((e) => e.station?.prefix),
          ['colaboradio', 'frrapo', 'piradio', null]);
    });

    test('a member of two parents shows under both', () {
      final list = liveLike();
      final groups = StationGroups.of(list);
      for (final parent in ['frbb-berlin', 'rkb']) {
        final radio = list.firstWhere((r) => r.prefix == parent);
        expect(groups.membersOf(radio).map((e) => e.station?.prefix),
            contains('frrapo'));
      }
    });
  });

  group('RadioList folding', () {
    Future<void> pump(WidgetTester tester,
        {required bool fold, List<AppRadio>? list}) async {
      // Tall enough that the list builds every row, not just the first few.
      tester.view.physicalSize = const Size(400, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: RadioList(
            list: list ?? liveLike(),
            isLoading: false,
            favorites: const [],
            setFavorite: (_, __) {},
            openRadio: (_) {},
            showNotFoundInfo: false,
            foldMembers: fold,
          ),
        ),
      ));
    }

    testWidgets('shows members only after their parent is opened',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, fold: true);
      expect(find.text('Pi Radio'), findsNothing);
      expect(find.byType(RadioListGroup), findsNWidgets(2));

      await tester.tap(find.bySemanticsLabel('Mitglieder anzeigen').first);
      await tester.pumpAndSettle();

      expect(find.text('Pi Radio'), findsOneWidget);
      expect(find.text('Radio PAX'), findsOneWidget);
      expect(find.bySemanticsLabel('Mitglieder ausblenden'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('opens a group the backend marks membersExpanded',
        (tester) async {
      final semantics = tester.ensureSemantics();
      final list = liveLike();
      final frbb = list.indexWhere((r) => r.prefix == 'frbb-berlin');
      list[frbb] = station('frbb-berlin', 'FRBB Berlin',
          membersExpanded: true,
          members: [
            member('piradio', 'Pi Radio'),
            member(null, 'Radio PAX'),
          ]);
      await pump(tester, fold: true, list: list);

      // FRBB starts open; Radiokombinat, without the flag, stays closed.
      expect(find.text('Pi Radio'), findsOneWidget);
      expect(find.text('Radio PAX'), findsOneWidget);
      expect(find.text('Radio Ginseng'), findsNothing);

      // The listener can still close it.
      await tester.tap(find.bySemanticsLabel('Mitglieder ausblenden'));
      await tester.pumpAndSettle();
      expect(find.text('Pi Radio'), findsNothing);
      semantics.dispose();
    });

    test('membersExpanded defaults to closed', () {
      expect(station('rkb', 'Radiokombinat').membersExpanded, isFalse);
      expect(station('rkb', 'Radiokombinat', membersExpanded: false)
          .membersExpanded, isFalse);
    });

    testWidgets('opening a member plays its own station', (tester) async {
      AppRadio? opened;
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: RadioList(
            list: liveLike(),
            isLoading: false,
            favorites: const [],
            setFavorite: (_, __) {},
            openRadio: (r) => opened = r,
            showNotFoundInfo: false,
            foldMembers: true,
          ),
        ),
      ));
      await tester.tap(find.byIcon(Icons.expand_more).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pi Radio'));
      expect(opened?.prefix, 'piradio');

      // A guest has nothing to play.
      opened = null;
      await tester.tap(find.text('Radio PAX'), warnIfMissed: false);
      expect(opened, isNull);
    });

    testWidgets('without folding every station is its own row',
        (tester) async {
      await pump(tester, fold: false);
      expect(find.byType(RadioListGroup), findsNothing);
      expect(find.byType(RadioListItem), findsNWidgets(liveLike().length));
    });
  });
}
