// Gera imagens (prints) das telas com dados de exemplo.
// No GitHub Actions:
//   flutter test --update-goldens --dart-define=PRINTS=true --dart-define=FLUTTER_ROOT=$FLUTTER_ROOT test/prints_test.dart
import 'dart:io';

import 'package:aulas/demo.dart';
import 'package:aulas/main.dart';
import 'package:aulas/reprodutor.dart';
import 'package:aulas/telas/ajustes.dart';
import 'package:aulas/telas/entrar.dart';
import 'package:aulas/telas/inicio.dart';
import 'package:aulas/telas/pasta.dart';
import 'package:aulas/telas/player.dart';
import 'package:aulas/telas/vk.dart';
import 'package:aulas/vk.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:aulas/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _ligado = bool.fromEnvironment('PRINTS');
const _flutter = String.fromEnvironment('FLUTTER_ROOT');

Future<void> _fontes() async {
  final dir = Directory('$_flutter/bin/cache/artifacts/material_fonts');
  if (dir.existsSync()) {
    final icones = FontLoader('MaterialIcons');
    final roboto = FontLoader('Roboto');
    for (final f in dir.listSync().whereType<File>()) {
      final n = f.uri.pathSegments.last;
      final b = f.readAsBytes().then((x) => ByteData.view(x.buffer));
      if (n.startsWith('MaterialIcons')) icones.addFont(b);
      if (n.startsWith('Roboto-') && !n.contains('Italic')) roboto.addFont(b);
    }
    await icones.load();
    await roboto.load();
  }
  for (final fam in ['Jakarta', 'Bricolage']) {
    final l = FontLoader(fam);
    for (final f in Directory('assets/fonts').listSync().whereType<File>()) {
      if (f.uri.pathSegments.last.startsWith('$fam-')) l.addFont(f.readAsBytes().then((x) => ByteData.view(x.buffer)));
    }
    await l.load();
  }
}

Future<void> _print(WidgetTester t, Widget tela, String nome, {Size tam = const Size(390, 844), Future<void> Function()? depois}) async {
  debugDisableShadows = false;
  t.view.physicalSize = tam * 3;
  t.view.devicePixelRatio = 3;
  await t.pumpWidget(AppAulas(key: UniqueKey(), inicio: tela));
  await t.pump(const Duration(milliseconds: 600));
  if (depois != null) {
    await depois();
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
  }
  await expectLater(find.byType(AppAulas), matchesGoldenFile('prints/$nome.png'));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 5));
  debugDisableShadows = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    m.setMockMethodCallHandler(const MethodChannel('aulas/nativo'), (_) async => null);
    SharedPreferences.setMockInitialValues({});
    await _fontes();
    usarExemplo();
    usarExemploVk();
  });

  testWidgets('01 entrar', (t) async {
    await _print(t, const TelaEntrar(), '01-entrar');
  }, skip: !_ligado);

  testWidgets('02 início', (t) async {
    await Reprodutor.i.fechar();
    await _print(t, const TelaInicio(), '02-inicio');
  }, skip: !_ligado);

  testWidgets('03 início com mini player', (t) async {
    tocarExemplo();
    await _print(t, const TelaInicio(), '03-inicio-mini');
  }, skip: !_ligado);

  testWidgets('04 curso', (t) async {
    await _print(t, const TelaPasta(pastaId: 10), '04-curso');
  }, skip: !_ligado);

  testWidgets('05 módulo', (t) async {
    await _print(t, const TelaPasta(pastaId: 12), '05-modulo');
  }, skip: !_ligado);

  testWidgets('06 player', (t) async {
    tocarExemplo();
    await _print(t, const TelaPlayer(), '06-player');
  }, skip: !_ligado);

  testWidgets('07 player deitado', (t) async {
    tocarExemplo();
    await _print(t, const TelaPlayer(), '07-player-deitado', tam: const Size(844, 390));
  }, skip: !_ligado);

  testWidgets('08 qualidade', (t) async {
    tocarExemplo();
    await _print(t, const TelaPlayer(), '08-qualidade', depois: () async {
      abrirQualidade(t.element(find.byType(TelaPlayer)), Reprodutor.i);
    });
  }, skip: !_ligado);

  testWidgets('09 velocidade', (t) async {
    tocarExemplo();
    await _print(t, const TelaPlayer(), '09-velocidade', depois: () async {
      abrirVelocidade(t.element(find.byType(TelaPlayer)), Reprodutor.i);
    });
  }, skip: !_ligado);

  testWidgets('10 ajustes', (t) async {
    await _print(t, const TelaAjustes(), '10-ajustes');
  }, skip: !_ligado);

  testWidgets('13 VK início', (t) async {
    await Reprodutor.i.fechar();
    await _print(t, const TelaInicio(aba: 1), '13-vk-inicio');
  }, skip: !_ligado);

  testWidgets('14 VK álbum', (t) async {
    await _print(t, TelaAlbumVk(al: Vk.i.albuns[1]), '14-vk-album');
  }, skip: !_ligado);

  testWidgets('11 tema laranja', (t) async {
    Cor.p = paletaLaranja;
    await Reprodutor.i.fechar();
    await _print(t, const TelaInicio(), '11-inicio-laranja');
    Cor.p = paletaAzul;
  }, skip: !_ligado);

  testWidgets('12 ajustes deitado (painel)', (t) async {
    tocarExemplo();
    await _print(t, const TelaPlayer(), '12-qualidade-deitado', tam: const Size(844, 390), depois: () async {
      abrirQualidade(t.element(find.byType(TelaPlayer)), Reprodutor.i);
    });
  }, skip: !_ligado);
}
