import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_service.dart';

/// One search hit, with what's needed to choose it from a list.
class PdbEntrySummary {
  final String id;
  final String title;
  final String method;
  final double? resolution;
  final List<String> organisms;
  final int atomCount;
  final int? releaseYear;

  const PdbEntrySummary({
    required this.id,
    required this.title,
    this.method = '',
    this.resolution,
    this.organisms = const [],
    this.atomCount = 0,
    this.releaseYear,
  });

  factory PdbEntrySummary.fromGraphQl(Map<String, dynamic> json) {
    final organisms = <String>[];
    for (final entity in json['polymer_entities'] as List? ?? const []) {
      for (final source
          in (entity as Map)['rcsb_entity_source_organism'] as List? ??
              const []) {
        final name = (source as Map)['scientific_name'] as String?;
        if (name != null && !organisms.contains(name)) organisms.add(name);
      }
    }
    final info = json['rcsb_entry_info'] as Map? ?? const {};
    final resolutions = info['resolution_combined'] as List?;
    final methods = [
      for (final e in json['exptl'] as List? ?? const [])
        (e as Map)['method'] as String? ?? '',
    ];
    final released =
        (json['rcsb_accession_info'] as Map?)?['initial_release_date']
            as String?;
    return PdbEntrySummary(
      id: json['rcsb_id'] as String,
      title: _tidyTitle((json['struct'] as Map?)?['title'] as String? ?? ''),
      method: methods.isEmpty ? '' : methods.first,
      resolution: resolutions == null || resolutions.isEmpty
          ? null
          : (resolutions.first as num).toDouble(),
      organisms: organisms,
      atomCount: (info['deposited_atom_count'] as num?)?.toInt() ?? 0,
      releaseYear: released == null || released.length < 4
          ? null
          : int.tryParse(released.substring(0, 4)),
    );
  }

  /// "X-ray 1.9 Å", "Cryo-EM 3.2 Å", "NMR".
  String get methodLabel {
    final m = switch (method.toUpperCase()) {
      'X-RAY DIFFRACTION' => 'X-ray',
      'ELECTRON MICROSCOPY' => 'Cryo-EM',
      'SOLUTION NMR' || 'SOLID-STATE NMR' => 'NMR',
      '' => '',
      _ => method[0] + method.substring(1).toLowerCase(),
    };
    final r = resolution;
    return r == null ? m : '$m ${r.toStringAsFixed(r < 10 ? 1 : 0)} Å';
  }

  /// Old entries have titles in capitals; give them sentence case.
  static String _tidyTitle(String title) {
    final t = title.split(RegExp(r'\s+')).join(' ').trim();
    if (t.isEmpty || t != t.toUpperCase()) return t;
    final lower = t.toLowerCase();
    return lower[0].toUpperCase() + lower.substring(1);
  }
}

class PdbSearchPage {
  final int totalCount;
  final List<PdbEntrySummary> entries;

  const PdbSearchPage(this.totalCount, this.entries);
}

/// Full-text search over the whole Protein Data Bank, using the RCSB
/// search API for ranked IDs and the data API (GraphQL) for summaries.
class PdbSearchService {
  static const searchUrl = 'https://search.rcsb.org/rcsbsearch/v2/query';
  static const dataUrl = 'https://data.rcsb.org/graphql';
  static const Duration timeout = Duration(seconds: 20);

  static const _summaryQuery = r'''
query($ids: [String!]!) {
  entries(entry_ids: $ids) {
    rcsb_id
    struct { title }
    exptl { method }
    rcsb_entry_info { resolution_combined deposited_atom_count }
    rcsb_accession_info { initial_release_date }
    polymer_entities { rcsb_entity_source_organism { scientific_name } }
  }
}''';

  final http.Client _client;

  PdbSearchService({http.Client? client}) : _client = client ?? http.Client();

  Future<PdbSearchPage> search(
    String text, {
    int start = 0,
    int rows = 25,
  }) async {
    final query = text.trim();
    if (query.isEmpty) return const PdbSearchPage(0, []);

    final response = await _post(searchUrl, {
      // Full-text alone ranks loosely ("insulin" puts insulin-like
      // silkworm hormones first); also matching the phrase in the entry
      // title, with combined scoring, lifts entries that are about it.
      'query': {
        'type': 'group',
        'logical_operator': 'or',
        'nodes': [
          {
            'type': 'terminal',
            'service': 'full_text',
            'parameters': {'value': query},
          },
          {
            'type': 'terminal',
            'service': 'text',
            'parameters': {
              'attribute': 'struct.title',
              'operator': 'contains_phrase',
              'value': query,
            },
          },
        ],
      },
      'return_type': 'entry',
      'request_options': {
        'paginate': {'start': start, 'rows': rows},
        'results_content_type': ['experimental'],
        'scoring_strategy': 'combined',
        'sort': [
          {'sort_by': 'score', 'direction': 'desc'},
        ],
      },
    });
    // No hits: 204 with an empty body.
    if (response.statusCode == 204 || response.body.isEmpty) {
      return const PdbSearchPage(0, []);
    }
    _check(response, 'Search');
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final total = (json['total_count'] as num?)?.toInt() ?? 0;
    final ids = [
      for (final hit in json['result_set'] as List? ?? const [])
        (hit as Map)['identifier'] as String,
    ];
    if (ids.isEmpty) return PdbSearchPage(total, const []);

    final data = await _post(dataUrl, {
      'query': _summaryQuery,
      'variables': {'ids': ids},
    });
    _check(data, 'Loading results');
    final entries = (jsonDecode(data.body) as Map)['data']?['entries'] as List?;
    final byId = {
      for (final e in entries ?? const [])
        if (e != null)
          (e as Map)['rcsb_id'] as String: PdbEntrySummary.fromGraphQl(
            e.cast<String, dynamic>(),
          ),
    };
    // Keep the search ranking; GraphQL returns its own order.
    return PdbSearchPage(total, [
      for (final id in ids) byId[id] ?? PdbEntrySummary(id: id, title: ''),
    ]);
  }

  Future<http.Response> _post(String url, Object body) async {
    try {
      return await _client
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const ApiException('The PDB search timed out. Please try again.');
    } on http.ClientException {
      throw const ApiException(
        'No internet connection. Please check your network.',
      );
    }
  }

  static void _check(http.Response response, String what) {
    if (response.statusCode != 200) {
      throw ApiException(
        '$what failed: the server returned HTTP ${response.statusCode}.',
        response.statusCode,
      );
    }
  }
}
