import 'dart:typed_data';

/// One ligand of the bundled catalog (assets/ligand_catalog.json, built by
/// tool/build_ligand_catalog.py).
class LigandEntry {
  final String id;
  final String name;
  final String formula;
  final double weight;
  final String type;
  final List<String> synonyms;
  final Depiction? depiction;

  const LigandEntry({
    required this.id,
    this.name = '',
    this.formula = '',
    this.weight = 0,
    this.type = '',
    this.synonyms = const [],
    this.depiction,
  });

  factory LigandEntry.fromJson(Map<String, dynamic> json) => LigandEntry(
    id: json['id'] as String,
    name: json['n'] as String? ?? '',
    formula: json['f'] as String? ?? '',
    weight: (json['w'] as num?)?.toDouble() ?? 0,
    type: json['t'] as String? ?? '',
    synonyms: [for (final s in json['s'] as List? ?? const []) s as String],
    depiction: json['d'] == null
        ? null
        : Depiction.fromJson(json['d'] as Map<String, dynamic>),
  );

  /// Search rank: lower is better; null means no match. [query] is
  /// lower case.
  int? matchRank(String query) {
    if (query.isEmpty) return 0;
    final id = this.id.toLowerCase();
    if (id == query) return 0;
    if (id.startsWith(query)) return 1;
    final n = name.toLowerCase();
    if (n.startsWith(query)) return 2;
    if (synonyms.any((s) => s.toLowerCase().startsWith(query))) return 3;
    if (n.contains(query) ||
        synonyms.any((s) => s.toLowerCase().contains(query))) {
      return 4;
    }
    if (id.contains(query)) return 5;
    // "c6h12o6" finds glucose: compare formulas without spaces.
    if (query.length > 2 &&
        formula.replaceAll(' ', '').toLowerCase() == query) {
      return 1;
    }
    return null;
  }
}

/// A 2D skeletal formula: heavy atoms in Kekulé form, in units where a
/// bond is about 10 long.
class Depiction {
  final List<String> elements;
  final Float32List xy;
  final Int32List bonds; // (i, j, order) triples
  final Map<int, int> charges;

  Depiction(this.elements, this.xy, this.bonds, this.charges);

  factory Depiction.fromJson(Map<String, dynamic> json) {
    final q = json['q'] as List? ?? const [];
    return Depiction(
      (json['e'] as String).split(' '),
      Float32List.fromList([
        for (final v in json['x'] as List) (v as num).toDouble(),
      ]),
      Int32List.fromList([for (final v in json['b'] as List) v as int]),
      {for (var i = 0; i + 1 < q.length; i += 2) q[i] as int: q[i + 1] as int},
    );
  }

  int get atomCount => elements.length;
  int get bondCount => bonds.length ~/ 3;
}
