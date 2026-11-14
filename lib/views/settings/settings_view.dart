import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/constants/app_theme.dart';
import '../../core/services/api_service.dart';
import '../../core/services/preferences_service.dart';
import '../onboarding/onboarding_view.dart';
import '../protein_view/render/projection.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  VisualizationMode _defaultMode = VisualizationMode.ballAndStick;
  bool _autoRotate = false;
  int _cachedFilesCount = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final mode = await PreferencesService.getDefaultMode();
      final autoRot = await PreferencesService.isAutoRotateEnabled();
      final cacheCount = await _getCacheFileCount();

      if (!mounted) return;
      setState(() {
        _defaultMode = mode;
        _autoRotate = autoRot;
        _cachedFilesCount = cacheCount;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<int> _getCacheFileCount() async {
    try {
      final baseDir = await getApplicationDocumentsDirectory()
          .timeout(const Duration(milliseconds: 100));
      final cacheDir = Directory('${baseDir.path}/ligand_cache');
      if (await cacheDir.exists()) {
        final files = cacheDir.listSync();
        return files.whereType<File>().length;
      }
    } catch (_) {}
    return 0;
  }

  Future<void> _handleClearCache() async {
    await ApiService.clearCache();
    final count = await _getCacheFileCount();
    if (!mounted) return;
    setState(() {
      _cachedFilesCount = count;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Offline molecular cache cleared.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings & Preferences'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Section: 3D Visualization Defaults (Bonus VII.2)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    '3D VISUALIZATION',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryLavender,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Default Molecular Model',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Choose which representation opens by default when selecting any ligand.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<VisualizationMode>(
                          initialValue: _defaultMode,
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                          dropdownColor: AppTheme.surfaceDark,
                          items: const [
                            DropdownMenuItem(
                              value: VisualizationMode.ballAndStick,
                              child: Text('Ball & Stick (Standard CPK)'),
                            ),
                            DropdownMenuItem(
                              value: VisualizationMode.spaceFilling,
                              child: Text('Space-Filling (CPK Van der Waals)'),
                            ),
                            DropdownMenuItem(
                              value: VisualizationMode.stick,
                              child: Text('Stick Model (Skeletal Bonds)'),
                            ),
                            DropdownMenuItem(
                              value: VisualizationMode.wireframe,
                              child: Text('Wireframe (Pure Geometry)'),
                            ),
                          ],
                          onChanged: (newMode) async {
                            if (newMode != null) {
                              setState(() => _defaultMode = newMode);
                              await PreferencesService.setDefaultMode(newMode);
                            }
                          },
                        ),
                        const Divider(height: 28),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Turntable Auto-Rotation',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: const Text(
                            'Slowly rotate molecules automatically in the 3D viewer.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          value: _autoRotate,
                          activeThumbColor: AppTheme.primaryLavender,
                          onChanged: (val) async {
                            setState(() => _autoRotate = val);
                            await PreferencesService.setAutoRotateEnabled(val);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Section: Cache & Storage (Bonus VII.4)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'STORAGE & PERFORMANCE',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryLavender,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    leading: const Icon(Icons.storage, color: AppTheme.atomMint),
                    title: const Text('Offline Molecule Cache'),
                    subtitle: Text(
                      '$_cachedFilesCount ligand CIF files stored locally for offline access.',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.errorPink,
                        side: const BorderSide(color: AppTheme.errorPink),
                      ),
                      onPressed: _cachedFilesCount > 0 ? _handleClearCache : null,
                      child: const Text('Clear'),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Section: Tutorial & Help (Bonus VII.2)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'HELP & ONBOARDING',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryLavender,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.menu_book,
                      color: AppTheme.primaryLavender,
                    ),
                    title: const Text('Replay App Onboarding'),
                    subtitle: const Text(
                      'View gesture tutorials and 3D features tour.',
                      style: TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OnboardingView(
                            onDone: () => Navigator.pop(context),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),

                // About section
                Center(
                  child: Column(
                    children: [
                      const SwiftyProteinLogoMark(size: 32),
                      const SizedBox(height: 8),
                      const Text(
                        'Swifty Protein v1.0.0',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '42 School Molecular Visualizer\nPowered by RCSB Protein Data Bank',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade500,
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
