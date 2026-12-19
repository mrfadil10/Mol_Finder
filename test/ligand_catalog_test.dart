import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swifty_protein/models/ligand_entry.dart';
import 'package:swifty_protein/models/molecule.dart';
import 'package:swifty_protein/providers/auth_provider.dart';
import 'package:swifty_protein/providers/ligand_list_provider.dart';
import 'package:swifty_protein/views/ligand_list/ligand_list_view.dart';
import 'package:swifty_protein/views/ligand_list/widgets/ligand_tile.dart';
import 'package:swifty_protein/views/ligand_list/widgets/structure_thumbnail.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final raw = File('assets/ligand_catalog.json').readAsStringSync();
  final catalog = [
    for (final j in jsonDecode(raw) as List)
      LigandEntry.fromJson(j as Map<String, dynamic>),
  ];
  LigandEntry entry(String id) => catalog.firstWhere((e) => e.id == id);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('bundled catalog', () {
    test('covers the ID list, without duplicates', () {
      final ids = File('tool/ligand_ids.txt')
          .readAsLinesSync()
          .map((l) => l.trim().toUpperCase())
          .where((l) => l.isNotEmpty)
          .toSet();
      expect(catalog.map((e) => e.id).toSet(), ids);
      expect(catalog.length, ids.length);
    });

    test('every drawing is well formed', () {
      var drawn = 0;
      for (final e in catalog) {
        final d = e.depiction;
        if (d == null) continue;
        drawn++;
        expect(d.xy.length, 2 * d.atomCount, reason: e.id);
        expect(d.bonds.length % 3, 0, reason: e.id);
        for (var b = 0; b < d.bondCount; b++) {
          expect(d.bonds[3 * b], lessThan(d.atomCount), reason: e.id);
          expect(d.bonds[3 * b + 1], lessThan(d.atomCount), reason: e.id);
          expect(d.bonds[3 * b + 2], inInclusiveRange(1, 3), reason: e.id);
        }
      }
      expect(drawn, greaterThan(catalog.length * 0.95));
    });

    test('ATP: name, formula, and a heavy-atom drawing in Kekulé form', () {
      final atp = entry('ATP');
      expect(atp.name, "Adenosine-5'-triphosphate");
      expect(atp.formula, 'C10 H16 N5 O13 P3');
      expect(atp.weight, closeTo(507.18, 0.01));
      final d = atp.depiction!;
      // 10 C + 5 N + 13 O + 3 P heavy atoms.
      expect(d.atomCount, 31);
      expect(d.elements.where((e) => e == 'P').length, 3);
      // Adenine drawn with alternating double bonds, plus P=O.
      final doubles = [
        for (var b = 0; b < d.bondCount; b++)
          if (d.bonds[3 * b + 2] == 2) b,
      ];
      expect(doubles.length, greaterThanOrEqualTo(3 + 4));
    });

    test('PDB capitals become sentence case, keeping symbols', () {
      expect(entry('HEM').name, 'Protoporphyrin IX containing Fe');
      expect(entry('GOL').name, 'Glycerol');
      expect(entry('ZN').name, 'Zinc ion');
    });
  });

  group('search', () {
    test('ranks exact ID, then ID prefix, then names', () {
      final p = LigandListProvider(catalogJson: raw);
      return Future(() async {
        await p.ready;
        p.setSearchQuery('hem');
        expect(p.visible.first.id, 'HEM');
        p.setSearchQuery('glycerol');
        expect(p.visible.first.id, 'GOL');
        p.setSearchQuery('heme'); // a synonym, not the PDB name
        expect(p.visible.map((e) => e.id), contains('HEM'));
        p.setSearchQuery('C10H16N5O13P3'); // formula, spaces optional
        expect(p.visible.first.id, 'ATP');
        p.setSearchQuery('zzzz-nothing');
        expect(p.visible, isEmpty);
      });
    });
  });

  group('favorites and recents', () {
    test('persist across restarts; recents are newest first', () async {
      final p = LigandListProvider(catalogJson: raw);
      await p.ready;
      await p.toggleFavorite('HEM');
      await p.toggleFavorite('ATP');
      await p.toggleFavorite('ATP');
      for (final id in ['GOL', 'ATP', 'GOL']) {
        await p.loadMolecule(
          id,
          fetch: (id) async => Molecule(id: id, atoms: [], bonds: []),
        );
      }

      final again = LigandListProvider(catalogJson: raw);
      await again.ready;
      expect(again.favorites, {'HEM'});
      expect(again.recents, ['GOL', 'ATP']);
      again.setFilter(LigandFilter.recent);
      expect(again.visible.map((e) => e.id), ['GOL', 'ATP']);
      again.setFilter(LigandFilter.favorites);
      expect(again.visible.map((e) => e.id), ['HEM']);
    });

    test('a failed download is not recorded as viewed', () async {
      final p = LigandListProvider(catalogJson: raw);
      await p.ready;
      final m = await p.loadMolecule(
        'ATP',
        fetch: (_) async => throw StateError('offline'),
      );
      expect(m, isNull);
      expect(p.errorMessage, isNotNull);
      expect(p.recents, isEmpty);
    });
  });

  testWidgets('list shows names, thumbnails and toggles favorites', (
    tester,
  ) async {
    // Created outside the fake-async zone: the catalog is parsed in a
    // real isolate.
    final provider = (await tester.runAsync(() async {
      final p = LigandListProvider(catalogJson: raw);
      await p.ready;
      return p;
    }))!;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider.value(value: provider),
        ],
        child: const MaterialApp(home: LigandListView()),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'ATP');
    await tester.pump();
    expect(find.text("Adenosine-5'-triphosphate"), findsOneWidget);
    expect(find.textContaining('C10 H16 N5 O13 P3'), findsOneWidget);
    expect(find.byType(StructureThumbnail), findsWidgets);

    await tester.tap(find.byTooltip('Add ATP to favorites'));
    await tester.pump();
    expect(provider.isFavorite('ATP'), isTrue);
    await tester.tap(find.text('Favorites (1)'));
    await tester.pump();
    expect(find.byType(LigandTile), findsOneWidget);

    await tester.tap(find.byTooltip('Remove ATP from favorites'));
    await tester.pump();
    expect(
      find.text('Tap the star on a ligand to keep it here.'),
      findsNothing,
    );
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(
      find.text('Tap the star on a ligand to keep it here.'),
      findsOneWidget,
    );
  });
}
