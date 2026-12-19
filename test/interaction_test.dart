import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:swifty_protein/core/services/bond_perception.dart';
import 'package:swifty_protein/core/services/interaction_finder.dart';
import 'package:swifty_protein/core/services/structure_parser.dart';
import 'package:swifty_protein/models/atom.dart';
import 'package:swifty_protein/models/interaction.dart';
import 'package:swifty_protein/models/molecule.dart';
import 'package:swifty_protein/models/residue.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  final hsg = StructureParser.parse(
    File('test/fixtures/1HSG.cif').readAsStringSync(),
  );
  final hhb = StructureParser.parse(
    File('test/fixtures/4HHB.cif').readAsStringSync(),
  );

  List<Interaction> of(Molecule m, String name, String chain) =>
      InteractionFinder.find(
        m,
        m.ligands.firstWhere((l) => l.name == name && l.chainId == chain),
      );

  test('indinavir in HIV protease: the known hydrogen bonds', () {
    final found = of(hsg, 'MK1', 'B');
    final hBonds = found.where((i) => i.type == InteractionType.hydrogenBond);
    String key(Interaction i) =>
        '${i.ligandAtom!.id}-${i.partner.chainId}${i.partner.name}${i.partner.number}';
    // The central hydroxyl sits between both catalytic aspartates.
    expect(hBonds.map(key), containsAll(['O2-BASP25', 'O2-AASP25']));
    // Backbone and side-chain contacts in the flap-facing subsite.
    expect(
      hBonds.map((i) => '${i.partner.name}${i.partner.number}'),
      containsAll(['GLY27', 'ASP29']),
    );
    for (final i in hBonds) {
      expect(i.distance, inInclusiveRange(2.5, 3.5));
    }
    // One line per ligand atom and residue, even when both oxygens of an
    // aspartate are in range.
    expect(hBonds.map(key).toSet().length, hBonds.length);
  });

  test('heme: iron bound by the proximal histidine in every chain', () {
    for (final (chain, his) in [
      ('A', '87'),
      ('B', '92'),
      ('C', '87'),
      ('D', '92'),
    ]) {
      final metal = of(
        hhb,
        'HEM',
        chain,
      ).where((i) => i.type == InteractionType.metal).toList();
      expect(metal, hasLength(1), reason: chain);
      expect(metal.single.ligandAtom!.symbol.toUpperCase(), 'FE');
      expect(metal.single.partner.name, 'HIS');
      expect(metal.single.partner.number, his, reason: chain);
      expect(metal.single.partnerAtom!.id, 'NE2');
      expect(metal.single.distance, inInclusiveRange(1.9, 2.4));
    }
  });

  test('identical chains give the same contacts despite noisy geometry', () {
    // Chain A's heme in this 1984 model has a propionate bond too long to
    // be perceived and two oxygens close enough to look bonded.
    Set<String> types(String chain) => {
      for (final i in of(hhb, 'HEM', chain))
        '${i.type.name}:${i.partner.name}${i.partner.number}',
    };
    expect(types('A'), types('C'));
    expect(types('B'), types('D'));
  });

  test('two oxygens are never bonded by distance', () {
    final a = Atom(id: 'O1', symbol: 'O', position: Vector3.zero());
    final b = Atom(id: 'O2', symbol: 'O', position: Vector3(1.3, 0, 0));
    expect(BondPerception.perceive([a, b]), isEmpty);
  });

  group('π-stacking geometry', () {
    // A benzene-like ring of radius 1.4 Å, centered at [c], normal [n].
    List<Atom> ring(String prefix, Vector3 c, Vector3 n) {
      final u = (n.cross(Vector3(0.3, 1, 0.2))..normalize());
      final v = n.cross(u)..normalize();
      return [
        for (var k = 0; k < 6; k++)
          Atom(
            id: '$prefix$k',
            symbol: 'C',
            position:
                c +
                u * (1.4 * math.cos(k * math.pi / 3)) +
                v * (1.4 * math.sin(k * math.pi / 3)),
          ),
      ];
    }

    Molecule scene(Vector3 phePosition, Vector3 pheNormal) {
      final ligand = Residue(
        name: 'BNZ',
        chainId: 'L',
        number: '1',
        kind: ResidueKind.ligand,
      );
      for (final a in ring('C', Vector3.zero(), Vector3(0, 0, 1))) {
        ligand.atoms.add(a..residue = ligand);
      }
      final phe = Residue(
        name: 'PHE',
        chainId: 'A',
        number: '10',
        kind: ResidueKind.protein,
      );
      const names = ['CG', 'CD1', 'CE1', 'CZ', 'CE2', 'CD2'];
      final atoms = ring('P', phePosition, pheNormal);
      for (var k = 0; k < 6; k++) {
        phe.atoms.add(
          Atom(id: names[k], symbol: 'C', position: atoms[k].position)
            ..residue = phe,
        );
      }
      final all = [...ligand.atoms, ...phe.atoms];
      return Molecule(
        id: 'TEST',
        atoms: all,
        bonds: BondPerception.perceive(all),
        kind: MoleculeKind.structure,
        chains: [
          Chain('A', [phe]),
        ],
        ligands: [ligand],
      );
    }

    String? stacking(Vector3 at, Vector3 normal) {
      final m = scene(at, normal);
      final pi = InteractionFinder.find(
        m,
        m.ligands.single,
      ).where((i) => i.type == InteractionType.piStacking);
      return pi.isEmpty ? null : pi.single.detail;
    }

    test('face to face at 3.8 Å is parallel stacking', () {
      expect(stacking(Vector3(0, 0, 3.8), Vector3(0, 0, 1)), 'parallel');
    });
    test('edge to face is T-shaped', () {
      expect(stacking(Vector3(0, 0, 5.0), Vector3(1, 0, 0)), 'T-shaped');
    });
    test('too far, or sliding off sideways, is not stacking', () {
      expect(stacking(Vector3(0, 0, 6.0), Vector3(0, 0, 1)), isNull);
      expect(stacking(Vector3(3.5, 0, 3.6), Vector3(0, 0, 1)), isNull);
    });
  });
}
