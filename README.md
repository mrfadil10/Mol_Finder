# Mol Finder (Swifty Protein)

A cross-platform **Flutter 3D molecular and ligand visualizer** backed by the [RCSB Protein Data Bank](https://www.rcsb.org/). Browse 1,243 chemical ligands, parse raw mmCIF/PDBx files from scratch, inspect 3D ball-and-stick structures via a pure-Dart `CustomPainter` projection engine, and secure access with biometric authentication and salted key-stretched credentials.

---

## Key Features

- **Custom 3D Ball-and-Stick Engine (`CustomPainter`)**
  - Pure-Dart perspective projection pipeline (`vector_math`) with zero external WebGL or game-engine dependencies.
  - Painter's-algorithm depth sorting across **Van der Waals CPK-colored atom spheres** and **split-color chemical bonds**.
  - Smooth multi-touch controls: **1-finger drag** to orbit (gimbal-safe pitch clamping), **pinch** to zoom, **2-finger drag** to pan, plus one-tap camera reset.
  - **2D Tap Hit-Testing** (`hitTestAtom`) to select any atom in 3D space and inspect its element symbol, ID, and coordinates via `AtomInfoCard`.

- **From-Scratch mmCIF / PDBx Parser & Offline Cache**
  - Custom CIF tokenizer and parser (`CifParser`) extracting `_chem_comp.*` metadata (ID, name, chemical formula, formula weight), `_chem_comp_atom.*`, and `_chem_comp_bond.*` tables.
  - Real-time search across **1,243 indexed RCSB ligands** (`assets/ligands.txt`).
  - Timeout-guarded HTTP fetching (`https://files.rcsb.org/ligands/view/<ID>.cif`) with local disk caching (`path_provider`), automatic corrupted-cache recovery, and offline fallback when network access drops.

- **Security-First Session & Biometric Auth**
  - Mandatory session locking via `WidgetsBindingObserver`: locks immediately whenever the app moves to the background (`paused` / `inactive`).
  - Hardware biometric unlock (`local_auth` — Fingerprint / Face ID / Iris) with granular platform error handling.
  - Local registration & login protected by **32-byte cryptographically random salts**, **iterated HMAC-SHA256** password hashing, and OS-backed encrypted storage (`flutter_secure_storage` via Android Keystore / iOS Keychain).

- **High-Resolution Snapshot Sharing**
  - Captures `3.0x` pixel-ratio PNG snapshots of the active 3D `RepaintBoundary` canvas and invokes the native share sheet (`share_plus`) with ligand formula, atom count, and bond count metadata.

---

## Tech Stack

| Layer | Technology |
|---|---|
| **Framework & Language** | Flutter · Dart (`^3.13.3`) |
| **State Management** | `provider` (`AuthProvider`, `ProteinListProvider`) |
| **3D Math & Rendering** | `vector_math`, Flutter `CustomPainter`, `RepaintBoundary` |
| **Molecular Data** | RCSB Ligand CIF API (`http`), custom `CifParser`, `path_provider` |
| **Security & Auth** | `local_auth`, `flutter_secure_storage`, `crypto` (HMAC-SHA256) |
| **Sharing** | `share_plus` |

---

## Project Architecture

```text
lib/
├── main.dart                               # MultiProvider setup, scientific dark theme, auth lock gate
├── core/
│   ├── constants/
│   │   ├── app_theme.dart                  # Light & dark Material themes
│   │   └── cpk_colors.dart                 # CPK element colors & Van der Waals radii
│   └── services/
│       ├── api_service.dart                # RCSB HTTP client + local .cif disk cache
│       ├── auth_service.dart               # Salted HMAC-SHA256 auth, Keystore/Keychain, biometrics
│       ├── cif_parser.dart                 # Custom mmCIF/PDBx tokenizer & graph builder
│       └── share_service.dart              # 3.0x PNG capture & native share sheet export
├── models/
│   ├── atom.dart
│   ├── bond.dart
│   └── molecule.dart
├── providers/
│   ├── auth_provider.dart                  # Session state + background auto-lock lifecycle observer
│   └── protein_list_provider.dart          # Ligand catalog filtering & loading state
└── views/
    ├── splash/splash_view.dart
    ├── auth/login_view.dart                # Sign-in, registration & biometric prompt
    ├── protein_list/                       # Real-time searchable catalog of 1,243 ligands
    └── protein_view/
        ├── protein_view.dart               # Gesture controller, camera reset, share trigger
        ├── render/
        │   ├── camera.dart                 # OrbitCamera (yaw, pitch, zoom, pan, bounding fit)
        │   └── projection.dart             # MolecularProjector 3D -> 2D screen transform
        └── widgets/
            ├── molecule_painter.dart       # Depth-sorted atom/bond renderer & hitTestAtom
            └── atom_info_sheet.dart        # Interactive atom inspector card
```

---

## Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart SDK `^3.13.3`)
- An Android/iOS emulator, physical device (recommended for biometrics), or desktop/web target

### Installation & Run

```bash
# 1. Clone the repository
git clone https://github.com/mrfadil10/Mol_Finder.git
cd Mol_Finder

# 2. Install dependencies
flutter pub get

# 3. Run the application
flutter run
```

---

## Running Tests

The repository includes unit tests for credential validation, salted hashing/auth flows, and live RCSB mmCIF parsing (`test/auth_service_test.dart`, `test/cif_parser_test.dart`, `test/widget_test.dart`):

```bash
flutter test
```

> Note: `test/cif_parser_test.dart` fetches `001.cif` and `HEM.cif` from `files.rcsb.org` and requires network access.
