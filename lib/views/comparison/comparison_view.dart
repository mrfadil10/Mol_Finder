import 'package:flutter/material.dart';
import '../../core/constants/app_theme.dart';
import '../../core/services/api_service.dart';
import '../../models/molecule.dart';
import '../protein_view/render/camera.dart';
import '../protein_view/render/projection.dart';
import '../protein_view/widgets/molecule_painter.dart';

class ComparisonView extends StatefulWidget {
  final Molecule moleculeA;

  const ComparisonView({super.key, required this.moleculeA});

  @override
  State<ComparisonView> createState() => _ComparisonViewState();
}

class _ComparisonViewState extends State<ComparisonView> {
  Molecule? _moleculeB;
  bool _isLoadingB = false;
  String _selectedLigandB = 'HEM';
  late OrbitCamera _cameraA;
  late OrbitCamera _cameraB;

  final List<String> _quickCompareLigands = ['HEM', 'ATP', '001', 'NAG', 'FAD', 'NAD', 'GLC'];

  @override
  void initState() {
    super.initState();
    _cameraA = OrbitCamera();
    _cameraA.reset(widget.moleculeA.centerOfMass, widget.moleculeA.boundingRadius);
    _cameraB = OrbitCamera();

    // Default compare with HEM if current is not HEM, else 001
    if (widget.moleculeA.id == 'HEM') {
      _selectedLigandB = '001';
    }
    _loadMoleculeB(_selectedLigandB);
  }

  Future<void> _loadMoleculeB(String id) async {
    setState(() => _isLoadingB = true);
    try {
      final mol = await ApiService.fetchMolecule(id);
      if (!mounted) return;
      setState(() {
        _moleculeB = mol;
        _cameraB.reset(mol.centerOfMass, mol.boundingRadius);
        _isLoadingB = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingB = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Compare: ${widget.moleculeA.id} vs ${_moleculeB?.id ?? _selectedLigandB}'),
      ),
      body: Column(
        children: [
          // Comparative Summary Card (Bonus VII.5)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            margin: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceDark,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderDark),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.moleculeA.id,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryLavender,
                            ),
                          ),
                          Text(
                            widget.moleculeA.formula.isNotEmpty
                                ? widget.moleculeA.formula
                                : 'No formula',
                            style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                          ),
                          Text(
                            '${widget.moleculeA.atoms.length} atoms  •  ${widget.moleculeA.bonds.length} bonds',
                            style: const TextStyle(fontSize: 11),
                          ),
                          if (widget.moleculeA.formulaWeight > 0)
                            Text(
                              '${widget.moleculeA.formulaWeight.toStringAsFixed(1)} g/mol',
                              style: const TextStyle(fontSize: 11, color: AppTheme.atomMint),
                            ),
                        ],
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'VS',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (_moleculeB != null) ...[
                            Text(
                              _moleculeB!.id,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.atomMint,
                              ),
                            ),
                            Text(
                              _moleculeB!.formula.isNotEmpty
                                  ? _moleculeB!.formula
                                  : 'No formula',
                              style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                            ),
                            Text(
                              '${_moleculeB!.atoms.length} atoms  •  ${_moleculeB!.bonds.length} bonds',
                              style: const TextStyle(fontSize: 11),
                            ),
                            if (_moleculeB!.formulaWeight > 0)
                              Text(
                                '${_moleculeB!.formulaWeight.toStringAsFixed(1)} g/mol',
                                style: const TextStyle(fontSize: 11, color: AppTheme.primaryLavender),
                              ),
                          ] else if (_isLoadingB) ...[
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ] else ...[
                            const Text('Select molecule'),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Selector for Molecule B
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _quickCompareLigands
                        .where((id) => id != widget.moleculeA.id)
                        .map((id) {
                      final isSelected = _selectedLigandB == id;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(id, style: const TextStyle(fontSize: 11)),
                          selected: isSelected,
                          selectedColor: AppTheme.atomMint.withValues(alpha: 0.25),
                          backgroundColor: AppTheme.bgDark,
                          side: BorderSide(
                            color: isSelected ? AppTheme.atomMint : AppTheme.borderDark,
                          ),
                          onSelected: (_) {
                            setState(() => _selectedLigandB = id);
                            _loadMoleculeB(id);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),

          // Split 3D Viewports
          Expanded(
            child: Row(
              children: [
                // Viewport A (Molecule A)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(12, 0, 6, 12),
                    decoration: BoxDecoration(
                      color: AppTheme.bgDark,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.borderDark),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        GestureDetector(
                          onScaleUpdate: (details) {
                            setState(() {
                              if (details.pointerCount == 1) {
                                _cameraA.rotate(details.focalPointDelta.dx, -details.focalPointDelta.dy);
                              } else if (details.pointerCount >= 2) {
                                _cameraA.zoom(details.scale);
                              }
                            });
                          },
                          child: SizedBox.expand(
                            child: CustomPaint(
                              painter: MoleculePainter(
                                molecule: widget.moleculeA,
                                camera: _cameraA,
                                mode: VisualizationMode.ballAndStick,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceDark.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              widget.moleculeA.id,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Viewport B (Molecule B)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(6, 0, 12, 12),
                    decoration: BoxDecoration(
                      color: AppTheme.bgDark,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.borderDark),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        if (_moleculeB != null)
                          GestureDetector(
                            onScaleUpdate: (details) {
                              setState(() {
                                if (details.pointerCount == 1) {
                                  _cameraB.rotate(details.focalPointDelta.dx, -details.focalPointDelta.dy);
                                } else if (details.pointerCount >= 2) {
                                  _cameraB.zoom(details.scale);
                                }
                              });
                            },
                            child: SizedBox.expand(
                              child: CustomPaint(
                                painter: MoleculePainter(
                                  molecule: _moleculeB!,
                                  camera: _cameraB,
                                  mode: VisualizationMode.ballAndStick,
                                ),
                              ),
                            ),
                          )
                        else
                          const Center(child: CircularProgressIndicator()),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceDark.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _moleculeB?.id ?? _selectedLigandB,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
