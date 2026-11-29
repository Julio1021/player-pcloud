import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'nativo.dart';
import 'pcloud.dart';
import 'progresso.dart';
import 'servico.dart';
import 'vk.dart';
import 'tema.dart';
import 'widgets/comum.dart';
import 'telas/entrar.dart';
import 'telas/inicio.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  Nativo.ouvir();
  await Future.wait([iniciarServico(), PCloud.i.carregar(), Progresso.i.carregar(), Vk.i.carregar()]);
  runApp(const AppAulas());
}

class AppAulas extends StatefulWidget {
  final Widget? inicio;
  const AppAulas({super.key, this.inicio});
  @override
  State<AppAulas> createState() => _AppAulasState();
}

class _AppAulasState extends State<AppAulas> {
  String _tema = Ajustes.i.tema;

  @override
  void initState() {
    super.initState();
    Ajustes.i.addListener(_mudou);
  }

  @override
  void dispose() {
    Ajustes.i.removeListener(_mudou);
    super.dispose();
  }

  void _mudou() {
    if (Ajustes.i.tema == _tema) return;
    _tema = Ajustes.i.tema;
    setState(() {});
    // as cores vêm do tema atual na hora de desenhar: redesenha tudo
    WidgetsBinding.instance.addPostFrameCallback((_) => reconstruirTudo());
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Minhas Aulas',
        debugShowCheckedModeBanner: false,
        theme: temaApp(),
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, filho) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: (Cor.claro ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light).copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
          ),
          child: filho!,
        ),
        home: widget.inicio ??
            ListenableBuilder(
              listenable: PCloud.i,
              builder: (_, __) => AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                child: PCloud.i.conectado ? const TelaInicio(key: ValueKey('inicio')) : const TelaEntrar(key: ValueKey('entrar')),
              ),
            ),
      );
}
