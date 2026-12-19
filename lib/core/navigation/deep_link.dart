import 'package:flutter/foundation.dart';

import '../../models/molecule.dart';
import '../../models/residue.dart';
import '../../render/scene_composer.dart';
import '../services/structure_service.dart';

enum DeepLinkKind { structure, ligand }

/// A view that can be shared as a link:
///
///   #/structure/1HSG?focus=MK1:B902&style=cartoon&color=chain
///   #/ligand/ATP?style=sticks
///   #/4HHB            (short form: 4 characters starting with a digit
///                      is a PDB entry, anything else a ligand)
///
/// The web build uses hash URLs, so links work on GitHub Pages without
/// server rewrites.
@immutable
class DeepLink {
  /// Where the web demo lives; links made on a phone point here.
  static const publicBase = 'https://mrfadil10.github.io/Mol_Finder/';

  static final _ligandId = RegExp(r'^[A-Z0-9]{1,5}$');

  final DeepLinkKind kind;
  final String id;

  /// A ligand to focus: "MK1" (first one) or "MK1:B902" (chain B,
  /// residue 902).
  final String? focus;
  final Representation? style;
  final ColorMode? color;

  const DeepLink({
    required this.kind,
    required this.id,
    this.focus,
    this.style,
    this.color,
  });

  /// Reads a route ("/structure/1HSG?focus=MK1") or a full URL whose
  /// fragment is one. Returns null for anything else, including "/".
  static DeepLink? parse(String? location) {
    if (location == null) return null;
    var text = location.trim();
    final hash = text.indexOf('#');
    if (hash >= 0) text = text.substring(hash + 1);
    if (text.isEmpty || text == '/') return null;
    if (!text.startsWith('/')) text = '/$text';

    final Uri uri;
    try {
      uri = Uri.parse(text);
    } on FormatException {
      return null;
    }
    final segments = [
      for (final s in uri.pathSegments)
        if (s.isNotEmpty) s,
    ];

    DeepLinkKind kind;
    String id;
    if (segments.length == 2 &&
        (segments[0] == 'structure' || segments[0] == 'ligand')) {
      kind = segments[0] == 'structure'
          ? DeepLinkKind.structure
          : DeepLinkKind.ligand;
      id = segments[1].toUpperCase();
    } else if (segments.length == 1) {
      id = segments[0].toUpperCase();
      kind = id.length == 4 && StructureService.isValidId(id)
          ? DeepLinkKind.structure
          : DeepLinkKind.ligand;
    } else {
      return null;
    }
    final valid = kind == DeepLinkKind.structure
        ? StructureService.isValidId(id)
        : _ligandId.hasMatch(id);
    if (!valid) return null;

    final q = uri.queryParameters;
    T? byName<T extends Enum>(List<T> values, String? name) {
      if (name == null) return null;
      for (final v in values) {
        if (v.name.toLowerCase() == name.toLowerCase()) return v;
      }
      return null;
    }

    final focus = q['focus']?.trim().toUpperCase();
    return DeepLink(
      kind: kind,
      id: id,
      focus: kind == DeepLinkKind.structure && focus != null && focus.isNotEmpty
          ? focus
          : null,
      style: byName(Representation.values, q['style']),
      color: byName(ColorMode.values, q['color']),
    );
  }

  /// The link for what is on screen.
  factory DeepLink.fromView(Molecule molecule, ViewOptions options) {
    final isStructure = molecule.kind == MoleculeKind.structure;
    final defaults = ViewOptions.defaultsFor(molecule);
    final ligand = options.focusLigand;
    return DeepLink(
      kind: isStructure ? DeepLinkKind.structure : DeepLinkKind.ligand,
      id: molecule.id.toUpperCase(),
      focus: ligand == null
          ? null
          : '${ligand.name}:${ligand.chainId}${ligand.number}',
      // Only what differs from the defaults, to keep links short.
      style: options.representation == defaults.representation
          ? null
          : options.representation,
      color: options.colorMode == defaults.colorMode ? null : options.colorMode,
    );
  }

  /// "/structure/1HSG?focus=MK1%3AB902"
  String get path {
    final query = <String, String>{
      'focus': ?focus,
      'style': ?style?.name,
      'color': ?color?.name,
    };
    return Uri(
      path: '/${kind.name}/$id',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

  /// A full link: the web demo's address with [path] as its fragment.
  String toUrl({String? base}) {
    var b =
        base ?? (kIsWeb ? Uri.base.removeFragment().toString() : publicBase);
    if (b.endsWith('#')) b = b.substring(0, b.length - 1);
    return '$b#$path';
  }

  /// The focus ligand in [molecule], if it names one.
  Residue? focusIn(Molecule molecule) {
    final f = focus;
    if (f == null) return null;
    final parts = f.split(':');
    final name = parts[0];
    final where = parts.length > 1 ? parts[1] : null;
    for (final l in molecule.ligands) {
      if (l.name.toUpperCase() != name) continue;
      if (where == null || '${l.chainId}${l.number}'.toUpperCase() == where) {
        return l;
      }
    }
    // A stale residue number still finds the ligand by name.
    for (final l in molecule.ligands) {
      if (l.name.toUpperCase() == name) return l;
    }
    return null;
  }

  /// [molecule]'s default view, with this link's style, colors and focus
  /// where they make sense for it.
  ViewOptions optionsFor(Molecule molecule) {
    var options = ViewOptions.defaultsFor(molecule);
    final s = style;
    if (s != null && ViewOptions.representationsFor(molecule).contains(s)) {
      options = options.copyWith(representation: s);
    }
    final c = color;
    if (c != null) options = options.copyWith(colorMode: c);
    final ligand = focusIn(molecule);
    if (ligand != null) {
      options = options.copyWith(
        focusLigand: () => ligand,
        representation: s == null ? Representation.cartoon : null,
      );
    }
    return options;
  }

  @override
  bool operator ==(Object other) => other is DeepLink && other.path == path;

  @override
  int get hashCode => path.hashCode;

  @override
  String toString() => path;
}
