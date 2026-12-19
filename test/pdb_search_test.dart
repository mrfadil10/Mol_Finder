import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:swifty_protein/core/services/api_service.dart';
import 'package:swifty_protein/core/services/pdb_search_service.dart';
import 'package:swifty_protein/providers/auth_provider.dart';
import 'package:swifty_protein/views/structure_list/pdb_search_controller.dart';
import 'package:swifty_protein/views/structure_list/structure_list_view.dart';

Map<String, dynamic> entryJson(
  String id, {
  String title = 'A protein',
  int atoms = 1000,
}) => {
  'rcsb_id': id,
  'struct': {'title': title},
  'exptl': [
    {'method': 'X-RAY DIFFRACTION'},
  ],
  'rcsb_entry_info': {
    'resolution_combined': [1.94],
    'deposited_atom_count': atoms,
  },
  'rcsb_accession_info': {'initial_release_date': '1984-03-07T00:00:00Z'},
  'polymer_entities': [
    {
      'rcsb_entity_source_organism': [
        {'scientific_name': 'Homo sapiens'},
        {'scientific_name': 'Homo sapiens'},
      ],
    },
  ],
};

/// A fake RCSB: [hits] answers searches (by text), [entries] the data API.
MockClient fakeRcsb(
  Map<String, List<String>> hits, {
  Map<String, Map<String, dynamic>> entries = const {},
  Duration Function(String query)? delay,
  List<Map<String, dynamic>>? searchLog,
}) => MockClient((request) async {
  final body = jsonDecode(request.body) as Map<String, dynamic>;
  if (request.url.toString() == PdbSearchService.searchUrl) {
    searchLog?.add(body);
    final text = body['query']['nodes'][0]['parameters']['value'] as String;
    if (delay != null) await Future<void>.delayed(delay(text));
    final all = hits[text] ?? const [];
    if (all.isEmpty) return http.Response('', 204);
    final page = body['request_options']['paginate'] as Map;
    final start = page['start'] as int, rows = page['rows'] as int;
    return http.Response(
      jsonEncode({
        'total_count': all.length,
        'result_set': [
          for (final id in all.skip(start).take(rows))
            {'identifier': id, 'score': 1.0},
        ],
      }),
      200,
    );
  }
  final ids = (body['variables']['ids'] as List).cast<String>();
  return http.Response(
    jsonEncode({
      'data': {
        // Deliberately reversed: the service must restore search ranking.
        'entries': [
          for (final id in ids.reversed) entries[id] ?? entryJson(id),
        ],
      },
    }),
    200,
  );
});

void main() {
  group('PdbSearchService', () {
    test('keeps the search ranking and reads summaries', () async {
      final service = PdbSearchService(
        client: fakeRcsb(
          {
            'hemoglobin': ['4HHB', '2HHB', '1A3N'],
          },
          entries: {
            '4HHB': entryJson(
              '4HHB',
              title: 'THE CRYSTAL STRUCTURE OF HUMAN DEOXYHAEMOGLOBIN',
              atoms: 4779,
            ),
          },
        ),
      );
      final page = await service.search('hemoglobin');
      expect(page.totalCount, 3);
      expect(page.entries.map((e) => e.id), ['4HHB', '2HHB', '1A3N']);
      final e = page.entries.first;
      expect(e.title, 'The crystal structure of human deoxyhaemoglobin');
      expect(e.methodLabel, 'X-ray 1.9 Å');
      expect(e.organisms, ['Homo sapiens']);
      expect(e.atomCount, 4779);
      expect(e.releaseYear, 1984);
    });

    test('no hits (HTTP 204) is an empty page, not an error', () async {
      final service = PdbSearchService(client: fakeRcsb({}));
      final page = await service.search('qzxqzx');
      expect(page.totalCount, 0);
      expect(page.entries, isEmpty);
    });

    test('server errors become readable messages', () async {
      final service = PdbSearchService(
        client: MockClient((_) async => http.Response('oops', 503)),
      );
      expect(
        service.search('insulin'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('503'),
          ),
        ),
      );
    });

    test('method labels', () {
      PdbEntrySummary s(String m, double? r) => PdbEntrySummary.fromGraphQl({
        'rcsb_id': '1ABC',
        'exptl': [
          {'method': m},
        ],
        'rcsb_entry_info': {
          'resolution_combined': ?(r == null ? null : [r]),
        },
      });
      expect(s('ELECTRON MICROSCOPY', 3.2).methodLabel, 'Cryo-EM 3.2 Å');
      expect(s('SOLUTION NMR', null).methodLabel, 'NMR');
    });
  });

  group('PdbSearchController', () {
    testWidgets('debounces typing into one request', (tester) async {
      {
        final log = <Map<String, dynamic>>[];
        final c = PdbSearchController(
          service: PdbSearchService(
            client: fakeRcsb({
              'insulin': ['4INS'],
            }, searchLog: log),
          ),
        );
        for (final q in ['i', 'in', 'ins', 'insulin']) {
          c.setQuery(q);
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pump(const Duration(seconds: 1));
        expect(log, hasLength(1));
        expect(c.results.single.id, '4INS');
        expect(c.isLoading, isFalse);
        c.dispose();
      }
    });

    testWidgets('a slow older reply never replaces newer results', (
      tester,
    ) async {
      {
        final c = PdbSearchController(
          service: PdbSearchService(
            client: fakeRcsb(
              {
                'kinase': ['1ATP'],
                'insulin': ['4INS'],
              },
              delay: (q) =>
                  q == 'kinase' ? const Duration(seconds: 3) : Duration.zero,
            ),
          ),
        );
        c.setQuery('kinase');
        await tester.pump(const Duration(milliseconds: 500)); // request sent
        c.setQuery('insulin');
        await tester.pump(const Duration(milliseconds: 500));
        expect(c.results.single.id, '4INS');
        await tester.pump(const Duration(seconds: 5)); // kinase replies
        expect(c.query, 'insulin');
        expect(c.results.single.id, '4INS');
        c.dispose();
      }
    });

    test('loads further pages without duplicates', () async {
      final ids = [
        for (var i = 0; i < 60; i++)
          '${i % 9 + 1}X${i.toString().padLeft(2, '0')}',
      ];
      final c = PdbSearchController(
        service: PdbSearchService(client: fakeRcsb({'lysozyme': ids})),
      );
      c
        ..setQuery('lysozyme')
        ..searchNow();
      await pumpEventQueue();
      expect(c.results, hasLength(PdbSearchController.pageSize));
      expect(c.hasMore, isTrue);
      await c.loadMore();
      await c.loadMore();
      expect(c.results.map((e) => e.id), ids);
      expect(c.hasMore, isFalse);
    });
  });

  testWidgets('Structures tab: featured until you type, then results', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final controller = PdbSearchController(
      service: PdbSearchService(
        client: fakeRcsb(
          {
            'chaperonin': ['1AON', '9ZZZ'],
          },
          entries: {
            '1AON': entryJson(
              '1AON',
              title: 'GroEL-GroES-(ADP)7',
              atoms: 58674,
            ),
            '9ZZZ': entryJson('9ZZZ', title: 'A huge ribosome', atoms: 400000),
          },
        ),
      ),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: MaterialApp(
          home: StructureListView(searchController: controller),
        ),
      ),
    );
    expect(find.text('FEATURED'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'chaperonin');
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.text('FEATURED'), findsNothing);
    expect(find.text('2 entries'), findsOneWidget);
    expect(find.text('GroEL-GroES-(ADP)7'), findsOneWidget);
    expect(find.textContaining('58,674 atoms'), findsOneWidget);
    // Over the atom limit: shown, but cannot be opened.
    expect(find.textContaining('Too large to open here'), findsOneWidget);
    final huge = tester.widget<ListTile>(
      find.ancestor(
        of: find.text('A huge ribosome'),
        matching: find.byType(ListTile),
      ),
    );
    expect(huge.enabled, isFalse);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(find.text('FEATURED'), findsOneWidget);
  });
}
