import '../core/services/geometry.dart';
import 'atom.dart';

enum MeasurementKind { distance, angle, torsion }

/// A distance (2 atoms), angle (3) or torsion (4) between picked atoms.
class Measurement {
  final List<Atom> atoms;

  Measurement(List<Atom> atoms) : atoms = List.unmodifiable(atoms) {
    if (atoms.length < 2 || atoms.length > 4) {
      throw ArgumentError('A measurement needs 2 to 4 atoms');
    }
  }

  MeasurementKind get kind => switch (atoms.length) {
    2 => MeasurementKind.distance,
    3 => MeasurementKind.angle,
    _ => MeasurementKind.torsion,
  };

  double get value {
    final p = [for (final a in atoms) a.position];
    return switch (kind) {
      MeasurementKind.distance => Geometry.distance(p[0], p[1]),
      MeasurementKind.angle => Geometry.angle(p[0], p[1], p[2]),
      MeasurementKind.torsion => Geometry.torsion(p[0], p[1], p[2], p[3]),
    };
  }

  String get valueLabel => kind == MeasurementKind.distance
      ? '${value.toStringAsFixed(2)} Å'
      : '${value.toStringAsFixed(1)}°';

  String get kindLabel => switch (kind) {
    MeasurementKind.distance => 'Distance',
    MeasurementKind.angle => 'Angle',
    MeasurementKind.torsion => 'Torsion',
  };

  /// "C1' – N9 – C4"; atoms of full entries carry chain and residue,
  /// "A/ASP25/OD1".
  String get atomsLabel => atoms.map(atomLabel).join(' – ');

  static String atomLabel(Atom a) {
    final r = a.residue;
    return r == null ? a.id : '${r.chainId}/${r.name}${r.number}/${a.id}';
  }
}
