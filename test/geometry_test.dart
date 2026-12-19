import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:swifty_protein/core/services/cif_parser.dart';
import 'package:swifty_protein/core/services/geometry.dart';
import 'package:swifty_protein/core/services/structure_parser.dart';
import 'package:swifty_protein/models/composition.dart';
import 'package:swifty_protein/models/measurement.dart';
import 'package:swifty_protein/models/residue.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  test('distance and angle', () {
    final o = Vector3.zero();
    expect(Geometry.distance(o, Vector3(3, 4, 0)), 5);
    expect(
      Geometry.angle(Vector3(1, 0, 0), o, Vector3(0, 1, 0)),
      closeTo(90, 1e-9),
    );
    expect(
      Geometry.angle(Vector3(1, 0, 0), o, Vector3(-1, 0, 0)),
      closeTo(180, 1e-9),
    );
  });

  test('torsion: sign and range', () {
    final a = Vector3(1, 0, 0), b = Vector3.zero(), c = Vector3(0, 0, 1);
    expect(Geometry.torsion(a, b, c, Vector3(1, 0, 1)), closeTo(0, 1e-9));
    expect(
      Geometry.torsion(a, b, c, Vector3(-1, 0, 1)).abs(),
      closeTo(180, 1e-9),
    );
    final plus = Geometry.torsion(a, b, c, Vector3(0, 1, 1));
    final minus = Geometry.torsion(a, b, c, Vector3(0, -1, 1));
    expect(plus.abs(), closeTo(90, 1e-9));
    expect(plus, closeTo(-minus, 1e-9));
  });

  // The real test of the sign convention: backbone φ/ψ of known secondary
  // structure, from the Ramachandran plot.
  (double, double) meanPhiPsi(String id, SecondaryStructure type) {
    final m = StructureParser.parse(
      File('test/fixtures/$id.cif').readAsStringSync(),
    );
    final phis = <double>[], psis = <double>[];
    for (final chain in m.chains) {
      final r = chain.residues;
      for (var i = 1; i + 1 < r.length; i++) {
        // Interior residues only: the ends of a helix or strand fray.
        if (r[i - 1].secondaryStructure != type ||
            r[i].secondaryStructure != type ||
            r[i + 1].secondaryStructure != type) {
          continue;
        }
        final c0 = r[i - 1].atom('C'), n = r[i].atom('N');
        final ca = r[i].atom('CA'), c = r[i].atom('C');
        final n2 = r[i + 1].atom('N');
        if ([c0, n, ca, c, n2].contains(null)) continue;
        phis.add(
          Geometry.torsion(
            c0!.position,
            n!.position,
            ca!.position,
            c!.position,
          ),
        );
        psis.add(
          Geometry.torsion(n.position, ca.position, c.position, n2!.position),
        );
      }
    }
    double mean(List<double> v) => v.reduce((a, b) => a + b) / v.length;
    // ψ of strands sits near ±180, so average it on the circle.
    double circularMean(List<double> v) {
      final s = v
          .map((d) => math.sin(d * math.pi / 180))
          .reduce((a, b) => a + b);
      final c = v
          .map((d) => math.cos(d * math.pi / 180))
          .reduce((a, b) => a + b);
      return math.atan2(s, c) * 180 / math.pi;
    }

    return (mean(phis), circularMean(psis));
  }

  test('α-helices of hemoglobin: φ ≈ -60°, ψ ≈ -45°', () {
    final (phi, psi) = meanPhiPsi('4HHB', SecondaryStructure.helix);
    expect(phi, inInclusiveRange(-75, -50));
    expect(psi, inInclusiveRange(-55, -30));
  });

  test('β-strands of HIV protease: φ ≈ -120°, ψ ≈ +130°', () {
    final (phi, psi) = meanPhiPsi('1HSG', SecondaryStructure.sheet);
    expect(phi, inInclusiveRange(-145, -95));
    expect(psi, inInclusiveRange(105, 160));
  });

  // Reference values from the PDB Chemical Component Dictionary.
  for (final (id, formula, mass) in [
    ('ATP', 'C10 H16 N5 O13 P3', 507.181),
    ('HEM', 'C34 H32 Fe N4 O4', 616.487),
  ]) {
    test('$id composition: $formula, $mass g/mol', () {
      final m = CifParser.parse(
        File('test/fixtures/$id.cif').readAsStringSync(),
      );
      final c = Composition.of(m);
      expect(c.formula, formula);
      expect(c.mass, closeTo(mass, 0.05));
    });
  }

  test('Hill order without carbon is alphabetical', () {
    expect(Composition.hillFormula({'O': 4, 'S': 1, 'H': 2}), 'H2 O4 S');
    expect(Composition.hillFormula({'CL': 2, 'NA': 1}), 'Cl2 Na');
  });

  test('measurements pick their kind by atom count', () {
    final m = CifParser.parse(File('test/fixtures/ATP.cif').readAsStringSync());
    final a = m.atoms;
    expect(Measurement(a.sublist(0, 2)).kind, MeasurementKind.distance);
    expect(Measurement(a.sublist(0, 3)).kind, MeasurementKind.angle);
    expect(Measurement(a.sublist(0, 4)).kind, MeasurementKind.torsion);
    expect(() => Measurement(a.sublist(0, 1)), throwsArgumentError);
    expect(Measurement(a.sublist(0, 2)).valueLabel, endsWith(' Å'));
  });
}
