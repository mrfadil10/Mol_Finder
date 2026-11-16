# Swifty Protein 🔬✨
### High-Performance 3D Molecular Engine & Bioinformatics Explorer

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Platform](https://img.shields.io/badge/Platform-iOS%20%7C%20Android-black?logo=apple&logoColor=white)](https://flutter.dev)
[![Frame Rate](https://img.shields.io/badge/Rendering-60%20FPS%20GPU-00E676)](#custom-3d-rendering-engine)
[![Data Source](https://img.shields.io/badge/Data-RCSB%20Protein%20Data%20Bank-FFC72C)](https://www.rcsb.org/)

**Swifty Protein** is a production-grade mobile application designed to render, analyze, and interact with complex three-dimensional molecular structures in real time. 

Built with Flutter and Dart, the project features a **custom software 3D graphics projection pipeline** built directly on top of Flutter's hardware-accelerated 2D `Canvas`. It eliminates heavy third-party game engine dependencies while delivering smooth 60 FPS molecular orbital manipulation, deep crystallographic analysis, biometric security, and offline data persistence.

---

## 🌟 Key Highlights

- **Custom 3D Software Graphics Engine**: Complete perspective 3D projection, Eulerian orbit camera, depth sorting (Painter's Algorithm), and Phong-inspired specular/diffuse radial shaders without external game engine bloat.
- **4 Molecular Visualization Modes**: Switch seamlessly in real-time between **Ball & Stick**, **Space-Filling (Van der Waals)**, **Stick**, and **Wireframe** models.
- **Interactive Measurement & Inspection**: Tap any bond cylinder to inspect bond order and physical 3D length in Angstroms ($\text{Å}$). Tap any two atoms with the distance tool for live Euclidean measurement.
- **High-Performance mmCIF Parser**: Custom-built tokenizing parser capable of ingesting raw Chemical Information Files (`.cif`) from the RCSB Protein Data Bank, extracting spatial coordinates, bond graphs, and chemical stoichiometry.
- **Biometric Security Vault**: Local authentication (Face ID, Touch ID, Fingerprint) paired with hardware-backed Keystore/Keychain secure storage and salted SHA-256 credential hashing.
- **Dual Side-by-Side Comparison**: Independent dual 3D viewports comparing structural differences, atom counts, bond counts, and formulas in real-time.
- **Offline-First Cache**: Downloaded ligand structures are automatically cached to persistent local storage for zero-latency offline exploration.
- **"Breaking Bad" Chemical Aesthetic**: Modern dark lab theme featuring an Obsidian Black canvas, Hazmat Golden Yellow accents, and Toxic Chemical Green indicators.

---

## 📐 Architecture & 3D Rendering Pipeline

Rather than relying on heavy game engines (such as Unity or Unreal) which inflate app binaries by 100MB+, Swifty Protein implements a **custom software 3D graphics pipeline** executing directly on Flutter's GPU-accelerated engine (Skia / Impeller):

```
+------------------------------------------------------------------------------------+
|                             3D GRAPHICS PIPELINE                                   |
+------------------------------------------------------------------------------------+
  1. RCSB API / Local Cache (.cif)
             │
             ▼
  2. Streaming Tokenizing CIF Parser ──► Constructs Atom & Bond Graph
             │
             ▼
  3. Spatial Normalization ───────────► Computes Center of Mass & Bounding Sphere
             │
             ▼
  4. Orbit Camera Transforms ─────────► Eulerian Yaw (around Y) & Pitch (around X)
             │
             ▼
  5. Perspective Matrix Projection ───► Divides by Depth to Map 3D to 2D Screen Space
             │
             ▼
  6. Half-Bond Splitting ─────────────► Splits Bonds at Midpoints for Dual CPK Colors
             │
             ▼
  7. Painter's Algorithm Depth Sort ──► Descending Order Sorting (Furthest to Nearest)
             │
             ▼
  8. GPU Canvas Painting & Shading ───► Radial Specular Gradient Illumination (60 FPS)
+------------------------------------------------------------------------------------+
```

### 3D Mathematical Foundations
1. **Centering & Normalization**:
   Calculates the molecule's Center of Mass ($\vec{C}$) to guarantee centered rotation regardless of raw crystallographic origin:
   $$\vec{C} = \frac{1}{N} \sum_{i=1}^{N} \vec{P}_i, \quad R_{\text{bound}} = \max \|\vec{P}_i - \vec{C}\|$$

2. **Eulerian Perspective Projection**:
   Translates points relative to the camera target, applies 3D rotation matrices for spherical Yaw ($\psi$) and Pitch ($\theta$), and computes scale via perspective division:
   $$\text{depth} = \max(0.1, z_2 + d), \quad \text{scale} = \frac{\text{focalLength}}{\text{depth}}$$

3. **Phong-Simulated Volumetric Shading**:
   Atoms are shaded using multi-stop `RadialGradient` GPU shaders with an off-center virtual light source positioned at $(-0.35r, -0.35r)$ (upper-left):
   - **Stop 0.0 (Specular Glint)**: Blended with pure white ($\text{lerp}(C_{\text{base}}, \text{white}, 0.75)$).
   - **Stop 0.35 (Diffuse)**: True chemical CPK color.
   - **Stop 1.0 (Ambient Shadow)**: Darkened rim ($\text{lerp}(C_{\text{base}}, \text{black}, 0.65)$).

---

## 🔬 Molecular Analysis Capabilities

### 1. Visualization Modes
| Mode | Atom Radius Model | Bond Structure | Ideal For |
| :--- | :--- | :--- | :--- |
| **Ball & Stick** | $r = \text{vdwRadius} \times 0.38 \times \text{scale}$ | Scaled cylindrical rods | General chemical topology |
| **Space-Filling (CPK)** | $r = \text{vdwRadius} \times 1.0 \times \text{scale}$ | Omitted (enclosed in spheres) | Real steric volume & surface |
| **Stick** | $r = 0.22 \times \text{scale}$ (micro spheres) | Thick skeletal rods | Complex drug & protein backbones |
| **Wireframe** | Omitted | Constant 2.0px line segments | High-density molecular meshes |

### 2. Standard CPK Color Scheme
Every element is shaded strictly according to the international **Corey-Pauling-Koltun (CPK)** standard:
- **Carbon (C)**: Dark Charcoal / Black (`#333333`)
- **Hydrogen (H)**: Pure White (`#FFFFFF`)
- **Oxygen (O)**: Vivid Red (`#F44336`)
- **Nitrogen (N)**: Chemical Blue (`#2196F3`)
- **Sulfur (S)**: Sulfur Yellow (`#FFEB3B`)
- **Phosphorus (P)**: Phosphor Orange (`#FF9800`)
- **Halogens & Metals**: Chlorine (Green), Bromine (Dark Red), Iodine (Violet), Iron (Rust Orange), etc.

### 3. Inspection & Distance Measurement
- **Bond Tap Inspection**: Uses 2D perpendicular point-to-segment Euclidean projection to detect taps on chemical bonds within 14 pixels. Displays bond order (Single, Double, Triple, Aromatic) and 3D bond length in Angstroms:
  $$L = \sqrt{(x_2 - x_1)^2 + (y_2 - y_1)^2 + (z_2 - z_1)^2}$$
- **Atomic Distance Tool**: Select any two arbitrary atoms to draw an illuminated dashed line with live Euclidean distance readout.
- **Element Highlighting**: Selecting an atom triggers an illuminated orbital halo around all identical elements across the molecule.
- **Double-Tap Centering**: Double-tapping an atom smoothly animates the camera focus directly onto that atom.

---

## 🛡️ Security & Architecture

- **Biometric Integration**: Leverages `local_auth` to interface directly with iOS Face ID / Touch ID and Android BiometricPrompt.
- **Secure Storage**: Sensitive credentials and authentication state are stored in hardware-backed secure storage via `flutter_secure_storage` (Android KeyStore and iOS Keychain).
- **Cryptographic Hashing**: Passwords are salted with unique cryptographic entropy and hashed using SHA-256 before storage; raw passwords never touch persistent memory.
- **Lifecycle Guard**: The application monitors `AppLifecycleState` (`paused`, `inactive`, `hidden`). When minimized or placed in the background, the secure session is locked immediately to protect confidential scientific research.

---

## 📸 Media Sharing & Dual Viewport

- **HD Multi-Format Export**: Captures the 3D canvas via high-DPI supersampled `RepaintBoundary` rendering and exports to **Lossless HD PNG** or **Compressed JPEG**.
- **Automated Metadata Synthesis**: Attached to shares are formatted chemical formulas, atom counts, bond counts, and RCSB molecular identifiers.
- **Side-by-Side Comparison**: Load two distinct molecules simultaneously (e.g. `HEM` vs `ATP`). Both viewports feature fully independent orbit cameras, zoom levels, and comparative property summaries.

---

## 📁 Project Structure

```
lib/
├── core/
│   ├── constants/
│   │   ├── app_theme.dart            # Breaking Bad theme tokens & design system
│   │   └── cpk_colors.dart           # CPK color palette & Van der Waals constants
│   └── services/
│       ├── api_service.dart          # RCSB API client & offline disk cache manager
│       ├── auth_service.dart         # Biometrics, salted password hashing & KeyStore
│       ├── cif_parser.dart           # High-performance tokenizer for .cif files
│       ├── preferences_service.dart  # Favorites & user configuration persistence
│       └── share_service.dart        # Multi-format HD screenshot encoder & share sheet
├── models/
│   ├── atom.dart                     # Atom model with CPK properties & 3D vector
│   ├── bond.dart                     # Bond connectivity, order & Euclidean length
│   └── molecule.dart                 # Molecular graph, center of mass & bounding radius
├── providers/
│   ├── auth_provider.dart            # Authentication state machine & lifecycle observer
│   └── protein_list_provider.dart    # Search indexing, favorites filtering & CIF loading
└── views/
    ├── auth/
    │   └── login_view.dart           # Secure authentication & biometric login screen
    ├── comparison/
    │   └── comparison_view.dart      # Dual side-by-side interactive 3D comparison
    ├── onboarding/
    │   └── onboarding_view.dart      # Interactive feature walkthrough carousel
    ├── protein_list/
    │   ├── protein_list_view.dart    # 1,200+ ligand browser with instant real-time search
    │   └── widgets/protein_tile.dart # Chemical periodic element list cell
    ├── protein_view/
    │   ├── protein_view.dart         # Primary interactive 3D molecular viewport
    │   ├── render/
    │   │   ├── camera.dart           # Eulerian spherical orbit camera (Yaw/Pitch/Pan/Zoom)
    │   │   └── projection.dart       # 3D-to-2D perspective matrix projection engine
    │   └── widgets/
    │       ├── atom_info_sheet.dart  # Atom metadata & Cartesian coordinates card
    │       ├── bond_info_sheet.dart  # Bond order & physical length card
    │       ├── molecule_painter.dart # CustomPainter with depth sorting & Phong shaders
    │       └── visualizer_controls.dart # Real-time mode switch & analysis toolbar
    ├── settings/
    │   └── settings_view.dart        # Model defaults, biometrics toggle & storage inspector
    └── splash/
        └── splash_view.dart          # Thematic animated molecular launch screen
```

---

## 🚀 Getting Started

### Prerequisites
- **Flutter SDK**: `>= 3.19.0`
- **Dart SDK**: `>= 3.3.0`
- **Android Studio** / **Xcode** with configured emulator or physical device.

### Installation

1. **Clone the repository**:
   ```bash
   git clone https://github.com/mrfadil10/Swifty_Protein.git
   cd Swifty_Protein
   ```

2. **Install dependencies**:
   ```bash
   flutter pub get
   ```

3. **Verify static analysis**:
   ```bash
   flutter analyze
   ```

4. **Launch the application**:
   ```bash
   # Run on connected device or emulator
   flutter run
   ```

---

## 🧪 Build Artifacts

To produce release-ready binaries:

```bash
# Android APK
flutter build apk --release

# Android App Bundle
flutter build appbundle --release

# iOS IPA
flutter build ipa --release
```

---

## 📄 License
This project is open-source and available under the [MIT License](LICENSE).
