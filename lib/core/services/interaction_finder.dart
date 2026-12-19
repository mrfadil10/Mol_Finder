import 'dart:math' as math;

import 'package:vector_math/vector_math_64.dart';

import '../../models/atom.dart';
import '../../models/interaction.dart';
import '../../models/molecule.dart';
import '../../models/residue.dart';

/// Finds hydrogen bonds, salt bridges, π-stacking and metal coordination
/// between a ligand and the residues around it.
///
/// Crystal structures rarely include hydrogens, so everything is decided
/// from heavy atoms and geometry, with the usual cutoffs (as in PLIP,
/// Salentin et al. 2015). Hydrogen bonds are therefore polar contacts of
/// the right length; donors and acceptors are inferred, not certain.
class InteractionFinder {
  InteractionFinder._();

  static const hBondMin = 2.5, hBondMax = 3.5;
  static const saltBridgeMax = 4.0;
  static const piMax = 5.5, piOffsetMax = 2.0;
  static const metalMax = 2.8, metalMaxAlkali = 3.1;

  /// Residues this far from any ligand atom are not looked at.
  static const _reach = 7.0;

  static const _metals = {
    'FE', 'ZN', 'MG', 'MN', 'CU', 'CO', 'NI', 'CA', 'NA', 'K', 'CD', 'HG', //
  };
  static const _alkali = {'NA', 'K', 'CA'};

  static List<Interaction> find(Molecule molecule, Residue ligand) {
    final ligandAtoms = [
      for (final a in ligand.atoms)
        if (!a.isHydrogen) a,
    ];
    if (ligandAtoms.isEmpty) return const [];
    final partners = _nearbyResidues(molecule, ligand, ligandAtoms);

    final graph = _LigandGraph(molecule, ligandAtoms);
    final out = <Interaction>[];
    final saltPairs = <(Atom, Atom)>{};

    // Salt bridges first, so H-bonds within the same pair of charged
    // groups are not drawn twice.
    final ligandCharged = graph.chargedGroups();
    for (final r in partners) {
      for (final (sign, group) in _proteinChargedGroups(r)) {
        for (final (ligandSign, ligandGroup) in ligandCharged) {
          if (sign == ligandSign) continue;
          final closest = _closestPair(ligandGroup, group);
          if (closest == null || closest.$3 > saltBridgeMax) continue;
          out.add(
            Interaction(
              type: InteractionType.saltBridge,
              from: closest.$1.position,
              to: closest.$2.position,
              ligandAtom: closest.$1,
              partnerAtom: closest.$2,
              partner: r,
            ),
          );
          for (final a in ligandGroup) {
            for (final b in group) {
              saltPairs.add((a, b));
            }
          }
        }
      }
    }

    // Hydrogen bonds: polar heavy atoms at hydrogen-bond distance.
    for (final l in ligandAtoms) {
      if (!graph.canHydrogenBond(l)) continue;
      for (final r in partners) {
        if (r.kind == ResidueKind.ligand) continue;
        for (final p in r.atoms) {
          if (!_proteinPolar(p)) continue;
          final d = l.position.distanceTo(p.position);
          if (d < hBondMin || d > hBondMax) continue;
          if (saltPairs.contains((l, p))) continue;
          out.add(
            Interaction(
              type: InteractionType.hydrogenBond,
              from: l.position,
              to: p.position,
              ligandAtom: l,
              partnerAtom: p,
              partner: r,
            ),
          );
        }
      }
    }

    // π-stacking between aromatic rings.
    final ligandRings = graph.aromaticRings();
    for (final r in partners) {
      for (final ring in _residueRings(r)) {
        for (final lr in ligandRings) {
          final stack = _stacking(lr, ring);
          if (stack == null) continue;
          out.add(
            Interaction(
              type: InteractionType.piStacking,
              from: lr.center,
              to: ring.center,
              partner: r,
              detail: stack,
            ),
          );
        }
      }
    }

    // Metal coordination, either way round: a metal in the ligand (heme
    // iron) bound by the protein, or a ligand atom bound to a metal ion.
    for (final l in ligandAtoms) {
      final lIsMetal = _metals.contains(l.symbol.toUpperCase());
      for (final r in partners) {
        for (final p in r.atoms) {
          final pIsMetal = _metals.contains(p.symbol.toUpperCase());
          if (lIsMetal == pIsMetal) continue;
          final metal = lIsMetal ? l : p, other = lIsMetal ? p : l;
          if (!const {'N', 'O', 'S'}.contains(other.symbol.toUpperCase())) {
            continue;
          }
          final limit = _alkali.contains(metal.symbol.toUpperCase())
              ? metalMaxAlkali
              : metalMax;
          if (l.position.distanceTo(p.position) > limit) continue;
          out.add(
            Interaction(
              type: InteractionType.metal,
              from: l.position,
              to: p.position,
              ligandAtom: l,
              partnerAtom: p,
              partner: r,
            ),
          );
        }
      }
    }

    // One hydroxyl near both oxygens of an aspartate is one contact, not
    // two: keep the shortest hydrogen bond per ligand atom and residue.
    final best = <(Atom?, Residue), Interaction>{};
    out.removeWhere((i) {
      if (i.type != InteractionType.hydrogenBond) return false;
      final key = (i.ligandAtom, i.partner);
      final kept = best[key];
      if (kept == null || i.distance < kept.distance) {
        best[key] = i;
      }
      return false;
    });
    out.removeWhere(
      (i) =>
          i.type == InteractionType.hydrogenBond &&
          !identical(best[(i.ligandAtom, i.partner)], i),
    );

    out.sort((a, b) {
      final t = a.type.index.compareTo(b.type.index);
      return t != 0 ? t : a.distance.compareTo(b.distance);
    });
    return out;
  }

  /// Polymer residues, plus metal ions and other non-water ligands, with
  /// an atom within [_reach] of the ligand.
  static List<Residue> _nearbyResidues(
    Molecule molecule,
    Residue ligand,
    List<Atom> ligandAtoms,
  ) {
    final center = ligand.center;
    var radius = 0.0;
    for (final a in ligandAtoms) {
      radius = math.max(radius, a.position.distanceTo(center));
    }
    final candidates = <Residue>{
      for (final c in molecule.chains) ...c.residues,
      ...molecule.ligands,
    }..remove(ligand);
    final limit2 = _reach * _reach;
    return [
      for (final r in candidates)
        if (r.kind != ResidueKind.water &&
            r.atoms.any(
              (a) =>
                  a.position.distanceTo(center) <= radius + _reach &&
                  ligandAtoms.any(
                    (l) => l.position.distanceToSquared(a.position) <= limit2,
                  ),
            ))
          r,
    ];
  }

  static bool _proteinPolar(Atom a) {
    final s = a.symbol.toUpperCase();
    if (s != 'N' && s != 'O') return false;
    final r = a.residue;
    // Proline's backbone N has no hydrogen; neither do the ring
    // nitrogens bonded to sugars in nucleotides.
    if (r != null && r.name == 'PRO' && a.id == 'N') return false;
    if (r?.kind == ResidueKind.nucleic && (a.id == 'N9' || a.id == 'N1')) {
      final purine = const {'A', 'G', 'DA', 'DG'}.contains(r!.name);
      if ((purine && a.id == 'N9') || (!purine && a.id == 'N1')) return false;
    }
    return true;
  }

  /// Charged side chains: (sign, atoms).
  static List<(int, List<Atom>)> _proteinChargedGroups(Residue r) {
    List<Atom> atoms(List<String> names) => [for (final n in names) ?r.atom(n)];
    final groups = <(int, List<Atom>)>[];
    switch (r.name) {
      case 'ASP':
        groups.add((-1, atoms(['OD1', 'OD2'])));
      case 'GLU':
        groups.add((-1, atoms(['OE1', 'OE2'])));
      case 'LYS':
        groups.add((1, atoms(['NZ'])));
      case 'ARG':
        groups.add((1, atoms(['NE', 'NH1', 'NH2'])));
      case 'HIS':
        groups.add((1, atoms(['ND1', 'NE2'])));
    }
    if (r.kind == ResidueKind.nucleic) {
      groups.add((-1, atoms(['OP1', 'OP2'])));
    }
    if (r.kind == ResidueKind.ligand && r.atoms.length == 1) {
      final s = r.atoms.first.symbol.toUpperCase();
      if (_metals.contains(s)) groups.add((1, r.atoms));
    }
    return [
      for (final g in groups)
        if (g.$2.isNotEmpty) g,
    ];
  }

  static List<_Ring> _residueRings(Residue r) {
    const names = {
      'PHE': [
        ['CG', 'CD1', 'CE1', 'CZ', 'CE2', 'CD2'],
      ],
      'TYR': [
        ['CG', 'CD1', 'CE1', 'CZ', 'CE2', 'CD2'],
      ],
      'HIS': [
        ['CG', 'ND1', 'CE1', 'NE2', 'CD2'],
      ],
      'TRP': [
        ['CG', 'CD1', 'NE1', 'CE2', 'CD2'],
        ['CD2', 'CE2', 'CZ2', 'CH2', 'CZ3', 'CE3'],
      ],
    };
    const pyrimidine = ['N1', 'C2', 'N3', 'C4', 'C5', 'C6'];
    const imidazole = ['C4', 'C5', 'N7', 'C8', 'N9'];
    final sets = switch (r.name) {
      'A' || 'G' || 'DA' || 'DG' => [pyrimidine, imidazole],
      'C' || 'U' || 'DC' || 'DT' => [pyrimidine],
      _ => names[r.name] ?? const <List<String>>[],
    };
    final rings = <_Ring>[];
    for (final s in sets) {
      final atoms = [for (final n in s) ?r.atom(n)];
      if (atoms.length == s.length) rings.add(_Ring(atoms));
    }
    return rings;
  }

  /// "parallel" or "T-shaped" if the rings stack, else null.
  static String? _stacking(_Ring a, _Ring b) {
    final d = a.center.distanceTo(b.center);
    if (d > piMax) return null;
    final cos = a.normal.dot(b.normal).abs().clamp(0.0, 1.0);
    final angle = math.acos(cos) * 180 / math.pi;
    // How far each center sits sideways from the other ring's axis.
    double offset(_Ring from, _Ring to) {
      final v = to.center - from.center;
      final along = v.dot(from.normal);
      return math.sqrt(math.max(0, v.length2 - along * along));
    }

    final off = math.min(offset(a, b), offset(b, a));
    if (angle < 30 && off <= piOffsetMax) return 'parallel';
    if (angle > 60 && off <= piOffsetMax) return 'T-shaped';
    return null;
  }

  static (Atom, Atom, double)? _closestPair(List<Atom> a, List<Atom> b) {
    (Atom, Atom, double)? best;
    for (final x in a) {
      for (final y in b) {
        final d = x.position.distanceTo(y.position);
        if (best == null || d < best.$3) best = (x, y, d);
      }
    }
    return best;
  }
}

class _Ring {
  final List<Atom> atoms;
  late final Vector3 center;
  late final Vector3 normal;

  _Ring(this.atoms) {
    center = Vector3.zero();
    for (final a in atoms) {
      center.add(a.position);
    }
    center.scale(1 / atoms.length);
    // Newell's method: robust normal for a slightly puckered polygon.
    final n = Vector3.zero();
    for (var i = 0; i < atoms.length; i++) {
      final p = atoms[i].position, q = atoms[(i + 1) % atoms.length].position;
      n.x += (p.y - q.y) * (p.z + q.z);
      n.y += (p.z - q.z) * (p.x + q.x);
      n.z += (p.x - q.x) * (p.y + q.y);
    }
    normal = n..normalize();
  }

  /// Largest distance of an atom from the ring's plane.
  double get pucker {
    var worst = 0.0;
    for (final a in atoms) {
      worst = math.max(worst, (a.position - center).dot(normal).abs());
    }
    return worst;
  }
}

/// The ligand's bond graph, for chemistry that needs neighbors.
class _LigandGraph {
  final List<Atom> atoms;
  final Map<Atom, List<Atom>> neighbors = {};

  _LigandGraph(Molecule molecule, this.atoms) {
    final set = atoms.toSet();
    for (final a in atoms) {
      neighbors[a] = [];
    }
    for (final b in molecule.bonds) {
      if (set.contains(b.atom1) && set.contains(b.atom2)) {
        neighbors[b.atom1]!.add(b.atom2);
        neighbors[b.atom2]!.add(b.atom1);
      }
    }
  }

  String _el(Atom a) => a.symbol.toUpperCase();
  List<Atom> _n(Atom a) => neighbors[a] ?? const [];
  bool _terminal(Atom a) => _n(a).length == 1;

  /// N or O that could carry or accept a hydrogen. Nitrogens with three
  /// or more heavy neighbors (amide N in rings, N9 of adenine) have
  /// neither a hydrogen nor a free lone pair, unless charged (handled as
  /// salt bridges).
  bool canHydrogenBond(Atom a) {
    final e = _el(a);
    if (e == 'O') return true;
    if (e == 'N') return _n(a).length < 3;
    return false;
  }

  /// (sign, atoms) for charged groups recognized from the graph:
  /// carboxylates, phosphates, sulfates (−); amidines, guanidines and
  /// aliphatic amines (+). Metal atoms in the ligand count as (+).
  List<(int, List<Atom>)> chargedGroups() {
    final groups = <(int, List<Atom>)>[];
    final used = <Atom>{};
    for (final a in atoms) {
      final e = _el(a);
      final terminalO = [
        for (final n in _n(a))
          if (_el(n) == 'O' && _terminal(n)) n,
      ];
      final terminalN = [
        for (final n in _n(a))
          if (_el(n) == 'N' && _n(n).length <= 2) n,
      ];
      // A carboxylate carbon has 3 neighbors, or 2 when an imprecise
      // model left its bond to the chain too long to be detected.
      if ((e == 'C' && terminalO.length == 2 && _n(a).length <= 3) ||
          ((e == 'P' || e == 'S') && terminalO.length >= 2)) {
        groups.add((-1, terminalO));
        used.addAll(terminalO);
      } else if (e == 'C' &&
          _n(a).length == 3 &&
          terminalN.length >= 2 &&
          !_n(a).any((n) => _el(n) == 'O') &&
          !_inRing(a)) {
        groups.add((1, terminalN));
        used.addAll(terminalN);
      }
    }
    for (final a in atoms) {
      if (used.contains(a)) continue;
      if (_el(a) == 'N' && _isAliphaticAmine(a)) groups.add((1, [a]));
    }
    return groups;
  }

  bool _isAliphaticAmine(Atom n) {
    final ns = _n(n);
    if (ns.isEmpty || ns.length > 4) return false;
    if (_inRing(n) && ns.length == 3 && _planar(n)) return false;
    for (final c in ns) {
      if (_el(c) != 'C') return false;
      // Amides, ureas, anilines and imines: the N lone pair is
      // conjugated, so the N is not basic.
      if (_n(c).any(
        (x) => x != n && (_el(x) == 'O' || _el(x) == 'N') && _terminal(x),
      )) {
        return false;
      }
      if (_n(c).length == 3 && _planar(c)) return false;
    }
    return ns.length == 4 || !_planar(n);
  }

  /// sp2 (three neighbors in one plane with the atom) or sp (two
  /// neighbors in a line).
  bool _planar(Atom a) {
    final ns = _n(a);
    if (ns.length == 2) return _linearOrBent(a);
    if (ns.length != 3) return false;
    final u = ns[0].position - a.position;
    final v = ns[1].position - a.position;
    final w = ns[2].position - a.position;
    final volume = u.dot(v.cross(w)).abs() / (u.length * v.length * w.length);
    return volume < 0.15;
  }

  // Two-neighbor atoms: sp2 if the angle is near 120°, sp3 near 109°;
  // too close to call, so only near-linear (sp) counts.
  bool _linearOrBent(Atom a) {
    final ns = _n(a);
    final u = ns[0].position - a.position, v = ns[1].position - a.position;
    final angle = math.acos((u.dot(v) / (u.length * v.length)).clamp(-1, 1));
    return angle * 180 / math.pi > 150;
  }

  final Map<Atom, bool> _ringCache = {};
  bool _inRing(Atom a) =>
      _ringCache[a] ??= _rings.any((r) => r.atoms.contains(a));

  late final List<_Ring> _rings = _findRings();

  /// Smallest rings of 5 or 6 atoms, one per bond, deduplicated.
  List<_Ring> _findRings() {
    final seen = <String>{};
    final rings = <_Ring>[];
    for (final a in atoms) {
      for (final b in _n(a)) {
        if (identical(a, b) || a.hashCode > b.hashCode) continue;
        final path = _shortestPathAvoiding(a, b, 6);
        if (path == null || path.length < 5) continue;
        final key = (path.map((x) => x.hashCode).toList()..sort()).join(',');
        if (seen.add(key)) rings.add(_Ring(path));
      }
    }
    return rings;
  }

  /// Shortest path from [start] to [end] not using their direct bond,
  /// as the ordered ring, or null if longer than [maxAtoms].
  List<Atom>? _shortestPathAvoiding(Atom start, Atom end, int maxAtoms) {
    final previous = <Atom, Atom>{start: start};
    var frontier = [start];
    for (var depth = 1; depth < maxAtoms && frontier.isNotEmpty; depth++) {
      final next = <Atom>[];
      for (final x in frontier) {
        for (final y in _n(x)) {
          if (identical(x, start) && identical(y, end)) continue;
          if (previous.containsKey(y)) continue;
          previous[y] = x;
          if (identical(y, end)) {
            final ring = <Atom>[end];
            var cur = end;
            while (!identical(cur, start)) {
              cur = previous[cur]!;
              ring.add(cur);
            }
            return ring;
          }
          next.add(y);
        }
      }
      frontier = next;
    }
    return null;
  }

  /// Planar 5- and 6-membered rings of C, N, O and S: aromatic for our
  /// purposes (sugars and cyclohexanes are puckered and drop out).
  List<_Ring> aromaticRings() => [
    for (final r in _rings)
      if (r.pucker < 0.15 &&
          r.atoms.every((a) => const {'C', 'N', 'O', 'S'}.contains(_el(a))) &&
          r.atoms.every((a) => _n(a).length <= 3))
        r,
  ];
}
