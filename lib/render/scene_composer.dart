import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show HSVColor;
import 'package:vector_math/vector_math_64.dart';

import '../models/atom.dart';
import '../models/bond.dart';
import '../models/molecule.dart';
import '../models/residue.dart';
import 'cartoon.dart';
import 'scene.dart';

enum Representation {
  cartoon('Cartoon'),
  ballAndStick('Ball & stick'),
  spacefill('Spacefill');

  final String label;
  const Representation(this.label);
}

enum ColorMode {
  chain('Chain'),
  secondaryStructure('Structure'),
  rainbow('Rainbow'),
  element('Element');

  final String label;
  const ColorMode(this.label);
}

/// What the user chose to see.
class ViewOptions {
  final Representation representation;
  final ColorMode colorMode;
  final bool showWater;

  /// A ligand to zoom in on: its binding-pocket residues are drawn as
  /// sticks around it.
  final Residue? focusLigand;

  const ViewOptions({
    this.representation = Representation.cartoon,
    this.colorMode = ColorMode.chain,
    this.showWater = false,
    this.focusLigand,
  });

  ViewOptions copyWith({
    Representation? representation,
    ColorMode? colorMode,
    bool? showWater,
    Residue? Function()? focusLigand,
  }) {
    return ViewOptions(
      representation: representation ?? this.representation,
      colorMode: colorMode ?? this.colorMode,
      showWater: showWater ?? this.showWater,
      focusLigand: focusLigand != null ? focusLigand() : this.focusLigand,
    );
  }

  /// Display styles that make sense for [molecule].
  static List<Representation> representationsFor(Molecule molecule) =>
      molecule.kind == MoleculeKind.structure && molecule.chains.isNotEmpty
      ? Representation.values
      : const [Representation.ballAndStick, Representation.spacefill];

  static ViewOptions defaultsFor(Molecule molecule) =>
      molecule.kind == MoleculeKind.structure && molecule.chains.isNotEmpty
      ? const ViewOptions()
      : const ViewOptions(
          representation: Representation.ballAndStick,
          colorMode: ColorMode.element,
        );
}

/// Turns a molecule and [ViewOptions] into a [Scene].
class SceneComposer {
  SceneComposer._();

  static const double pocketRadius = 5.0;

  /// Ball-and-stick sizes in Å: atoms scale with their Van der Waals radius.
  static const double ballScale = 0.27;
  static const double bondRadius = 0.16;
  static const double stickRadius = 0.18;

  static const _chainColors = [
    Color(0xFF4FC3F7), Color(0xFFFF8A65), Color(0xFFAED581), //
    Color(0xFFBA68C8), Color(0xFFFFD54F), Color(0xFF4DB6AC),
    Color(0xFFF06292), Color(0xFF9575CD), Color(0xFFE6EE9C),
    Color(0xFF90A4AE),
  ];
  static const helixColor = Color(0xFFFF5C8A);
  static const sheetColor = Color(0xFFFFC94D);
  static const coilColor = Color(0xFFB8C2CC);
  static const nucleicColor = Color(0xFF6FD3FF);
  static const ligandCarbon = Color(0xFF7CE07C);
  static const structureCarbon = Color(0xFFC8C8C8);
  static const waterColor = Color(0xFFFF6B6B);

  static Scene compose(Molecule molecule, ViewOptions options) {
    final out = SceneBuilder();
    final chainIndex = <String, int>{};
    for (final c in molecule.chains) {
      chainIndex.putIfAbsent(c.id, () => chainIndex.length);
    }
    final chainLength = <Residue, int>{
      for (final c in molecule.chains)
        for (final r in c.residues) r: c.residues.length,
    };
    Color chainColor(String id) =>
        _chainColors[(chainIndex[id] ?? 0) % _chainColors.length];

    Color residueColor(Residue r) {
      switch (options.colorMode) {
        case ColorMode.secondaryStructure:
          if (r.kind == ResidueKind.nucleic) return nucleicColor;
          return switch (r.secondaryStructure) {
            SecondaryStructure.helix => helixColor,
            SecondaryStructure.sheet => sheetColor,
            SecondaryStructure.coil => coilColor,
          };
        case ColorMode.rainbow:
          final length = chainLength[r] ?? 1;
          final f = length < 2 ? 0.0 : r.indexInChain / (length - 1);
          // Blue (N-terminus) to red (C-terminus), in 24 steps so the
          // sprite atlas stays small.
          final step = (f * 23).round() / 23;
          return HSVColor.fromAHSV(1, 240 * (1 - step), 0.65, 1).toColor();
        case ColorMode.chain:
        case ColorMode.element:
          return chainColor(r.chainId);
      }
    }

    Color atomColor(Atom a, {Color? carbon, bool byElement = false}) {
      final r = a.residue;
      if (r == null) return a.cpkColor; // standalone ligand
      if (r.kind == ResidueKind.water) return waterColor;
      if (r.kind == ResidueKind.ligand) {
        return a.symbol == 'C' ? ligandCarbon : a.cpkColor;
      }
      if (byElement || options.colorMode == ColorMode.element) {
        return a.symbol == 'C' ? (carbon ?? structureCarbon) : a.cpkColor;
      }
      return residueColor(r);
    }

    bool visible(Atom a) =>
        options.showWater || a.residue?.kind != ResidueKind.water;

    void addBallsAndSticks(
      Iterable<Atom> atoms,
      Iterable<Bond> bonds, {
      required double atomScale,
      required double bondRadius,
      Color Function(Atom)? colorOf,
      double? fixedRadius,
    }) {
      final color = colorOf ?? atomColor;
      for (final a in atoms) {
        out.addSphere(a, fixedRadius ?? a.vdwRadius * atomScale, color(a));
      }
      for (final b in bonds) {
        final mid = (b.atom1.position + b.atom2.position)..scale(0.5);
        out.addCylinder(b.atom1.position, mid, bondRadius, color(b.atom1));
        out.addCylinder(mid, b.atom2.position, bondRadius, color(b.atom2));
      }
    }

    switch (options.representation) {
      case Representation.spacefill:
        for (final a in molecule.atoms.where(visible)) {
          out.addSphere(a, a.vdwRadius, atomColor(a));
        }

      case Representation.ballAndStick:
        final atoms = molecule.atoms.where(visible).toSet();
        addBallsAndSticks(
          atoms,
          molecule.bonds.where(
            (b) => atoms.contains(b.atom1) && atoms.contains(b.atom2),
          ),
          atomScale: molecule.kind == MoleculeKind.ligand ? 0.38 : ballScale,
          bondRadius: molecule.kind == MoleculeKind.ligand ? 0.2 : bondRadius,
        );

      case Representation.cartoon:
        final large = molecule.atoms.length > 30000;
        final cartoon = CartoonBuilder(
          out,
          samplesPerResidue: large ? 3 : 6,
          sides: large ? 6 : 10,
        );
        // With a ligand in focus the cartoon turns see-through, so the
        // pocket stays visible from any angle. Everything is drawn sorted
        // far to near, so plain alpha blending works.
        final focused = options.focusLigand != null;
        for (final chain in molecule.chains) {
          cartoon.addChain(
            chain,
            focused
                ? (r) => residueColor(r).withValues(alpha: 0.28)
                : residueColor,
          );
        }

        // Ligands, nucleotide bases and the focused pocket as sticks.
        final shown = <Atom>{
          for (final l in molecule.ligands) ...l.atoms,
          for (final c in molecule.chains)
            if (c.kind == ResidueKind.nucleic)
              for (final r in c.residues) ...r.atoms,
        };
        final pocket = _pocket(molecule, options.focusLigand);
        final pocketAtoms = {for (final r in pocket) ...r.atoms};
        shown.addAll(pocketAtoms);
        final bonds = molecule.bonds.where(
          (b) => shown.contains(b.atom1) && shown.contains(b.atom2),
        );
        addBallsAndSticks(
          shown,
          bonds,
          atomScale: ballScale,
          bondRadius: stickRadius,
          colorOf: (a) => pocketAtoms.contains(a)
              ? atomColor(
                  a,
                  byElement: true,
                  carbon: Color.lerp(
                    chainColor(a.residue!.chainId),
                    const Color(0xFFFFFFFF),
                    0.35,
                  ),
                )
              : a.residue?.kind == ResidueKind.nucleic
              ? residueColor(a.residue!)
              : atomColor(a),
        );
        if (options.showWater) {
          for (final a in molecule.atoms) {
            if (a.residue?.kind == ResidueKind.water) {
              out.addSphere(a, 0.3, waterColor);
            }
          }
        }
    }

    return out.build(
      center: molecule.centerOfMass,
      radius: molecule.boundingRadius,
    );
  }

  /// Polymer residues with an atom within [pocketRadius] of [ligand].
  static List<Residue> _pocket(Molecule molecule, Residue? ligand) {
    if (ligand == null) return const [];
    final ligandAtoms = ligand.atoms;
    final center = ligand.center;
    var ligandRadius = 0.0;
    for (final a in ligandAtoms) {
      ligandRadius = math.max(ligandRadius, a.position.distanceTo(center));
    }
    final reach = ligandRadius + pocketRadius;
    final limit2 = pocketRadius * pocketRadius;

    final pocket = <Residue>[];
    for (final chain in molecule.chains) {
      for (final r in chain.residues) {
        var near = false;
        for (final a in r.atoms) {
          if (a.position.distanceTo(center) > reach) continue;
          for (final l in ligandAtoms) {
            if (a.position.distanceToSquared(l.position) < limit2) {
              near = true;
              break;
            }
          }
          if (near) break;
        }
        if (near) pocket.add(r);
      }
    }
    return pocket;
  }

  /// Where to point the camera to frame [ligand] and its pocket.
  static (Vector3 center, double radius) focusFrame(Residue ligand) {
    final center = ligand.center;
    var radius = 0.0;
    for (final a in ligand.atoms) {
      radius = math.max(radius, a.position.distanceTo(center));
    }
    return (center, radius + pocketRadius + 2);
  }
}
