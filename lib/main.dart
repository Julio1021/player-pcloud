import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'nativo.dart';
import 'pcloud.dart';
import 'progresso.dart';
import 'servico.dart';
import 'tema.dart';
import 'telas/entrar.dart';
import 'telas/inicio.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  Nativo.ouvir();
  await Future.wait([iniciarServico(), PCloud.i.carregar(), Progresso.i.carregar()]);
  runApp(const AppAulas());
}

class AppAulas extends StatelessWidget {
  final Widget? inicio;
  const AppAulas({super.key, this.inicio});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Minhas Aulas',
        debugShowCheckedModeBanner: false,
        theme: temaApp(),
        darkTheme: temaApp(),
        themeMode: ThemeMode.dark,
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: inicio ??
            ListenableBuilder(
              listenable: PCloud.i,
              builder: (_, __) => AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                child: PCloud.i.conectado ? const TelaInicio(key: ValueKey('inicio')) : const TelaEntrar(key: ValueKey('entrar')),
              ),
            ),
      );
}
