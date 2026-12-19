# Mol Finder

[![CI](https://github.com/mrfadil10/Mol_Finder/actions/workflows/ci.yml/badge.svg)](https://github.com/mrfadil10/Mol_Finder/actions/workflows/ci.yml)

**[▶ Try it in your browser](https://mrfadil10.github.io/Mol_Finder/)**: click *Try as guest* on the login screen.

A cross-platform **Flutter 3D molecule viewer** for the [RCSB Protein Data Bank](https://www.rcsb.org/): full protein structures as ribbon cartoons with their bound drugs, and the 1,243 ligands of the Chemical Component Dictionary. It has a hand-written mmCIF parser and its own renderer that draws a whole frame, tens of thousands of atoms and ribbon triangles, in **one GPU draw call**, with no WebGL or game engine.

<p align="center">
  <img src="docs/renders/4hhb_rainbow.png" alt="Hemoglobin (4HHB) as a rainbow cartoon with its four heme groups" width="400">
  <img src="docs/renders/1hsg_pocket.png" alt="The HIV drug indinavir in the pocket of HIV-1 protease (1HSG)" width="400">
</p>
<p align="center">
  <img src="docs/renders/4hhb_bas.png" alt="Hemoglobin, all 4,558 atoms in ball-and-stick" width="400">
  <img src="docs/renders/1crn_spacefill.png" alt="Crambin (1CRN) in spacefill" width="400">
</p>
<p align="center"><sub>Hemoglobin as a cartoon · indinavir in HIV-1 protease's pocket · hemoglobin's 4,558 atoms · crambin in spacefill. Rendered by the app's own renderer (<code>test/render/snapshot_test.dart</code>).</sub></p>

<!-- Record a short screen capture (rotate, zoom, focus a ligand) and save it as docs/demo.gif -->
<p align="center"><img src="docs/demo.gif" alt="Using Mol Finder" width="320"></p>

> Started as **Swifty Protein**, a mobile project at 42 school, and extended since.

---

## Features

### Protein structures
- Open any PDB entry by its ID, or one of ten featured ones: hemoglobin, HIV protease with indinavir, the SARS-CoV-2 protease, GFP, DNA, p53 on DNA, and a 59,000-atom chaperonin as a stress test.
- **Cartoon** view: a Catmull-Rom spline through the Cα atoms, swept with a cross-section that follows each residue's helix, strand (with arrowheads) or coil assignment. The ribbon's width follows the carbonyl C=O direction, so sheets come out flat. DNA and RNA get a backbone tube with their bases as sticks.
- **Ligand focus:** tap a bound ligand to fly the camera to it. The cartoon turns see-through and the residues within 5 Å of the ligand appear as sticks, showing how the drug sits in its pocket.
- Ball & stick, sticks and spacefill views; color by chain, secondary structure, rainbow (N→C) or element; water and hydrogens on or off.
- **Search the whole PDB** by name, organism or ID ("insulin", "spike protein", "4HHB"), with title, organism, method, resolution and size for each hit; results page in as you scroll. Uses the RCSB search API, boosted by title matches so "insulin" finds insulin first, plus one GraphQL request per page for the summaries.
- **Ligand catalog:** 1,243 ligands with names, formulas, weights and 2D skeletal-formula thumbnails, bundled so the list works offline. Search by ID, name, synonym ("heme") or formula ("C10H16N5O13P3"). Favorites and recently viewed are saved on the device. The catalog is built by `tool/build_ligand_catalog.py` (RCSB GraphQL API + RDKit 2D layout); RDKit is needed only to rebuild it, not by the app.
- **Sequence bar:** each chain as one-letter codes, numbered every 10 and tinted like the 3D view. Tap a residue to select it and fly the camera there; select one in 3D and the bar scrolls to it. Lazy and fixed-extent, so GroEL's ~8,000 residues scroll smoothly.
- **Shareable links** to any view: `#/structure/1HSG?focus=MK1:B902&color=rainbow` opens HIV protease focused on indinavir, colored N→C. "Copy link" in the viewer menu, links in shared screenshots, and on the web the address bar follows the view. A link survives the sign-in screen (on the web: "Open 1HSG as guest") and opens once.
- **Interaction detection:** focus a ligand and its hydrogen bonds, salt bridges, π-stacking and metal coordination are drawn as colored dashed lines, with a list by type. Crystal structures rarely include hydrogens, so donors, acceptors and charged groups are inferred from heavy-atom geometry and the ligand's bond graph, with PLIP-style cutoffs. Checked in tests against known biology: indinavir's hydroxyl bonds both catalytic Asp25s of HIV protease, and each heme iron in hemoglobin binds its proximal histidine (His87 in α, His92 in β).
- **Measurements:** tap 2 atoms for a distance, 3 for an angle, 4 for a torsion. Values are drawn in the 3D view (so they're in shared screenshots), and you can keep several. Torsion signs follow the IUPAC convention, checked in tests against real protein backbones: hemoglobin's helices come out at φ ≈ -60°, ψ ≈ -45°, and HIV protease's strands at φ ≈ -120°, ψ ≈ +130°.
- **Composition panel:** Hill formula and molar mass for ligands (tested against the PDB dictionary: ATP 507.18 g/mol, heme 616.49 g/mol); for full entries, element counts, chains, secondary-structure percentages, ligands and water.
- Double and triple bonds for dictionary ligands, drawn as parallel cylinders lying in the plane of the neighboring atoms (so they sit flat in rings). Full PDB entries don't record bond orders, so their bonds are drawn single.
- Tap an atom or a residue to see its element, residue, chain and coordinates.

### Renderer: one draw call per frame
- A fragment shader (`shaders/impostor.frag`) ray-traces a lit sphere per pixel into a texture atlas: one cell per atom color, plus a shaded cylinder for bonds.
- Each frame the CPU projects every atom, bond and ribbon triangle, culls back faces and off-screen items, and depth-sorts everything with a 16-bit counting sort. The result goes out as **one `drawVertices` call** of textured triangles; Flutter's canvas has no depth buffer, so the sort order does the job instead.
- Every atlas cell keeps a transparent margin, so mipmapped sampling never bleeds one sprite into its neighbor.
- Distance fog for depth cues. Alpha blending (for the see-through cartoon) works because everything is already sorted.
- **Trackball rotation** with quaternions, with inertia after a flick; pinch to zoom, two-finger pan, auto-rotate, and animated camera flights.
- A **performance overlay** shows frame timings and draw calls, and can switch live to the original per-atom painter for comparison.

### mmCIF parser and offline cache
- Hand-written tokenizer following the CIF 1.1 rules: multi-line text fields, quotes that only close before whitespace (`'N,N'-dimethyl'`), `#` comments only at token start.
- One reader for every mmCIF file. For ligands it reads `_chem_comp` metadata, atoms and bonds. For full entries it reads `_atom_site` (first model, one alternate conformation), chains, residues, and helices and strands from `_struct_conf` / `_struct_sheet_range`.
- Full entries list no bonds, so they are found from covalent radii using a spatial grid (linear time). This finds peptide bonds, disulfide bridges and heme–iron bonds.
- Live search over all 1,243 ligand IDs; downloads from `files.rcsb.org` with a timeout, caches to disk, and falls back to the cache when offline.

### Session security
- The app locks whenever it leaves the foreground. The login screen replaces the whole navigator, so no page (such as an open 3D view) stays visible behind it.
- Auto-lock pauses only while system UI the user opened (share sheet, biometric prompt) is on screen.
- Passwords are stored as **PBKDF2-HMAC-SHA256** hashes (60,000 iterations, 32-byte random salt), computed in a background isolate and compared in constant time, in the Android Keystore / iOS Keychain via `flutter_secure_storage`. Accounts created with the earlier scheme are upgraded on their next sign-in.
- Biometric unlock (`local_auth`) signs in to the last account that used a password, and is refused when no account exists.

### Sharing
- Exports the current 3D view as a 3× resolution PNG through the native share sheet, with the ligand's name, formula, atom and bond counts.

---

## Tech Stack

| Layer | Technology |
|---|---|
| **Framework & Language** | Flutter · Dart (`^3.13.3`) |
| **State Management** | `provider` (`AuthProvider`, `LigandListProvider`) and a `ChangeNotifier` viewer controller |
| **3D Math & Rendering** | `vector_math`, Flutter `CustomPainter` + `drawVertices`, a GLSL fragment shader |
| **Molecular Data** | RCSB ligand and entry downloads (`http`), hand-written mmCIF reader |
| **Security & Auth** | `local_auth`, `flutter_secure_storage`, `crypto` (PBKDF2-HMAC-SHA256) |
| **Sharing** | `share_plus` |

---

## Performance

`BENCH=1 flutter test test/render/benchmark_test.dart` renders hemoglobin (4HHB, 4,558 atoms, 4,632 bonds) at 1080×1080 for 60 rotating frames:

| Renderer | CPU (record frame) | Raster | Draw calls |
|---|---|---|---|
| Classic: gradient circle and line per atom/bond | 41–106 ms | 150–354 ms | ~18,000 |
| Batched: one textured `drawVertices` | **7–15 ms** | 73–249 ms | **1** |

These are ranges over several runs on a loaded 4-core laptop. The test runs in the debug VM with Skia's **CPU** rasterizer, so absolute times are far above what a phone's GPU and AOT-compiled code achieve. What carries over is the ratio: about 6–9× less CPU per frame and one draw call instead of thousands. To measure on a real device, use the in-app performance overlay (speedometer icon in the viewer) and switch renderers live.

---

## Project Architecture

```text
lib/
├── main.dart                     # Providers, theme, AuthGate (splash/login above the navigator)
├── core/
│   ├── constants/                # Theme, CPK colors, Van der Waals and covalent radii
│   ├── platform/                 # Mobile vs web: ligand cache, PBKDF2 (isolate vs WebCrypto)
│   └── services/
│       ├── cif_reader.dart       # Generic CIF 1.1 tokenizer → categories and rows
│       ├── cif_parser.dart       # Ligand files (_chem_comp*)
│       ├── structure_parser.dart # PDB entries (_atom_site, chains, helices, strands)
│       ├── bond_perception.dart  # Bonds from covalent radii, spatial grid
│       ├── api_service.dart      # Ligand download + cache
│       ├── structure_service.dart# Entry download + cache, parsing off the UI thread
│       ├── auth_service.dart     # PBKDF2 password hashing, Keystore/Keychain, biometrics
│       └── share_service.dart    # PNG capture and native share sheet
├── models/                       # Atom, Bond, Residue/Chain, Molecule, featured entries
├── render/
│   ├── camera.dart               # Quaternion trackball camera
│   ├── scene.dart                # Model-space spheres, cylinders and triangle mesh
│   ├── scene_composer.dart       # Display style + colors + ligand focus → Scene
│   ├── cartoon.dart              # Ribbon/tube mesh from the backbone spline
│   ├── sprite_atlas.dart         # Shader-drawn sprite texture (CPU fallback)
│   └── scene_renderer.dart       # Per-frame projection, culling, sort, one draw call, picking
├── providers/                    # Auth session + auto-lock, ligand catalog
└── views/
    ├── home/                     # Ligands / Structures tabs
    ├── ligand_list/              # Live search over 1,243 ligands
    ├── structure_list/           # Open by PDB ID, featured entries
    ├── molecule_viewer/          # Viewer page, controller, controls, stats overlay
    ├── auth/  splash/
shaders/impostor.frag             # Sphere/cylinder sprite shader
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

```bash
flutter test
```

The suite runs offline (CI runs it on every push). Two opt-in extras: `BENCH=1` for the renderer benchmark, and `SNAPSHOT_DIR=<dir>` to render the README images.

| File | Covers |
|---|---|
| `test/cif_parser_test.dart` | Real RCSB ligand files in `test/fixtures/` (001, HEM, ATP) and CIF syntax edge cases |
| `test/structure_parser_test.dart` | Real entries (4HHB, 1HSG, 1BNA, 1CRN): chains, helices/strands, heme–iron, peptide and disulfide bonds, alternate conformations, NMR models |
| `test/render/scene_test.dart` | Cartoon mesh winding, pocket selection, bond orders, sticks, water/hydrogen toggles, one draw call, back-face culling, picking |
| `test/viewer_test.dart` | Viewer page: display styles, colors, ligand focus flight, classic renderer toggle, flick inertia, auto-rotate, measuring by tapping, composition sheet |
| `test/ligand_catalog_test.dart` | Catalog covers every ID, drawings well formed, ATP/heme entries, search ranking, favorites and recents persisted, list widget |
| `test/pdb_search_test.dart` | Search ranking kept, empty results, errors, debounce, stale replies dropped, paging, Structures tab states |
| `test/interaction_test.dart` | Indinavir H-bonds in 1HSG, heme–His coordination in all four 4HHB chains, consistent results despite noisy 1984 geometry, π-stacking geometry (parallel, T-shaped, too far, offset) |
| `test/deep_link_test.dart` | Link parsing (full URLs, short forms, bad input), view ↔ link round trip, opening the app from a link through guest sign-in, Copy link, not reopening after lock |
| `test/sequence_bar_test.dart` | One-letter sequences of crambin, DNA and HIV protease match published ones; bar and 3D colors agree; tap to select; selection scrolls the bar; hide from menu |
| `test/geometry_test.dart` | Distance, angle and torsion sign; φ/ψ of real helices and strands; formulas and masses of ATP and heme |
| `test/camera_test.dart` | Projection handedness, trackball rotation, zoom limits |
| `test/auth_service_test.dart` | PBKDF2 against RFC test vectors, legacy-hash upgrade, biometric rules |
| `test/widget_test.dart` | Splash → register → lock flow, lock removing pushed pages, share sheet not locking |

## Web demo

`.github/workflows/pages.yml` builds the app with WebAssembly (plus a JavaScript fallback) and deploys it to GitHub Pages on every push to `main`. What differs on the web:

- **Guest access**: a *Try as guest* button, so visitors don't need an account. Mobile builds always require a login.
- **Hashing** uses the browser's native WebCrypto PBKDF2, which is fast and asynchronous, instead of the pure-Dart version.
- **Cache**: downloaded ligands go in `localStorage` instead of files.
- **Locking** happens when the tab is hidden, not whenever the page loses focus.
- **Sharing** opens the Web Share sheet where available and otherwise downloads the PNG.
- No biometrics.

Run it locally with `flutter run -d chrome`.

## Releases

Pushing a tag such as `v1.1.0` runs `.github/workflows/release.yml`, which builds an Android APK and attaches it to a GitHub Release. The APK is signed with the debug key, which is fine for sideloading but not for the Play Store.
