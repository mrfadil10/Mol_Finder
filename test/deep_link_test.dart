import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swifty_protein/core/navigation/deep_link.dart';
import 'package:swifty_protein/core/services/structure_parser.dart';
import 'package:swifty_protein/main.dart';
import 'package:swifty_protein/providers/auth_provider.dart';
import 'package:swifty_protein/render/scene_composer.dart';
import 'package:swifty_protein/views/deep_link_page.dart';
import 'package:swifty_protein/views/molecule_viewer/molecule_viewer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final hsg = StructureParser.parse(
    File('test/fixtures/1HSG.cif').readAsStringSync(),
  );

  group('parsing', () {
    test('full links, fragments and short forms', () {
      final a = DeepLink.parse(
        'https://example.github.io/Mol_Finder/#/structure/1hsg?focus=mk1:b902&style=Cartoon&color=rainbow',
      )!;
      expect(a.kind, DeepLinkKind.structure);
      expect(a.id, '1HSG');
      expect(a.focus, 'MK1:B902');
      expect(a.style, Representation.cartoon);
      expect(a.color, ColorMode.rainbow);

      expect(DeepLink.parse('/4HHB')!.kind, DeepLinkKind.structure);
      expect(DeepLink.parse('/atp')!.kind, DeepLinkKind.ligand);
      expect(DeepLink.parse('/001')!.kind, DeepLinkKind.ligand);
      expect(
        DeepLink.parse('/ligand/HEM?style=sticks')!.style,
        Representation.sticks,
      );
    });

    test('anything else is not a link', () {
      for (final bad in [
        null,
        '',
        '/',
        '/structure/ABCD', // PDB IDs start with a digit
        '/ligand/TOOLONG',
        '/structure/1HSG/extra',
        '/settings',
      ]) {
        expect(DeepLink.parse(bad), isNull, reason: '$bad');
      }
    });

    test('unknown options are ignored, not fatal', () {
      final link = DeepLink.parse('/structure/1HSG?style=hologram&color=x')!;
      expect(link.style, isNull);
      expect(link.color, isNull);
    });

    test('ligands cannot focus', () {
      expect(DeepLink.parse('/ligand/ATP?focus=MK1')!.focus, isNull);
    });
  });

  group('views and links', () {
    test('a view survives the round trip through its link', () {
      final ligand = hsg.ligands.firstWhere((l) => l.name == 'MK1');
      final view = ViewOptions.defaultsFor(hsg)
          .copyWith(focusLigand: () => ligand, colorMode: ColorMode.rainbow);
      final link = DeepLink.fromView(hsg, view);
      expect(link.path, '/structure/1HSG?focus=MK1%3AB902&color=rainbow');

      final back = DeepLink.parse(link.path)!.optionsFor(hsg);
      expect(identical(back.focusLigand, ligand), isTrue);
      expect(back.colorMode, ColorMode.rainbow);
      expect(back.representation, Representation.cartoon);
    });

    test('defaults are left out, keeping links short', () {
      expect(
        DeepLink.fromView(hsg, ViewOptions.defaultsFor(hsg)).path,
        '/structure/1HSG',
      );
    });

    test('a focus by name alone, or with a stale number, still works', () {
      expect(DeepLink.parse('/1HSG?focus=MK1')!.focusIn(hsg)?.name, 'MK1');
      expect(DeepLink.parse('/1HSG?focus=MK1:A1')!.focusIn(hsg)?.name, 'MK1');
      expect(DeepLink.parse('/1HSG?focus=HEM')!.focusIn(hsg), isNull);
    });

    test('a style the molecule cannot show is ignored', () {
      final atp = DeepLink.parse('/ligand/ATP?style=cartoon')!;
      expect(atp.style, Representation.cartoon);
      final hsgSticks = DeepLink.parse('/1HSG?style=sticks')!.optionsFor(hsg);
      expect(hsgSticks.representation, Representation.sticks);
    });

    test('full URLs use the given base', () {
      final link = DeepLink.parse('/1HSG?focus=MK1')!;
      expect(
        link.toUrl(base: 'https://example.org/app/'),
        'https://example.org/app/#/structure/1HSG?focus=MK1',
      );
    });
  });

  group('opening the app with a link', () {
    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({});
      AuthProvider.isWeb = true;
      DeepLinkPage.debugLoad = (_) async => hsg;
    });
    tearDown(() {
      AuthProvider.isWeb = false;
      DeepLinkPage.debugLoad = null;
    });

    testWidgets('guest sign-in goes straight to the linked view, once', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2200);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final link = DeepLink.parse('/structure/1HSG?focus=MK1&color=rainbow');
      await tester.pumpWidget(MolFinderApp(initialLink: link));
      await tester.pump(const Duration(milliseconds: 2300));
      await tester.pump();

      expect(find.text('Open 1HSG as guest'), findsOneWidget);
      await tester.tap(find.text('Open 1HSG as guest'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final viewer = tester.widget<MoleculeViewer>(find.byType(MoleculeViewer));
      expect(viewer.molecule.id, '1HSG');
      expect(viewer.initialOptions!.focusLigand!.name, 'MK1');
      expect(viewer.initialOptions!.colorMode, ColorMode.rainbow);
      expect(find.textContaining('interactions'), findsOneWidget);

      // Copy link puts the current view on the clipboard.
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      await tester.tap(find.byTooltip('More'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Copy link'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('Link copied'), findsOneWidget);
      expect(
        copied,
        endsWith('#/structure/1HSG?focus=MK1%3AB902&color=rainbow'),
      );

      // Lock and sign in again: home screen, not the link a second time.
      final context = tester.element(find.byType(MoleculeViewer));
      Provider.of<AuthProvider>(context, listen: false).lockSession();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Try as guest'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(MoleculeViewer), findsNothing);
    });
  });
}
