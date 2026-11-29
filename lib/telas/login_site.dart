// Login dentro do app, no site do próprio pCloud (aceita verificação em duas etapas).
// Depois que a pessoa entra, o app pega a chave de sessão que o site usa ("auth"),
// que tem o mesmo acesso do site — inclusive à conversão de vídeo.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../nativo.dart';
import '../pcloud.dart';
import '../tema.dart';

class TelaLoginSite extends StatefulWidget {
  const TelaLoginSite({super.key});
  @override
  State<TelaLoginSite> createState() => _TelaLoginSiteState();
}

// Procura a chave nas pistas que o site deixa: cookie, endereços das chamadas à API e armazenamento.
const _procurar = r'''
(function(){try{
  var m = document.cookie.match(/(?:^|; )pcauth=([^;]+)/);
  if (m) return 'c|' + m[1];
  var es = performance.getEntriesByType('resource');
  for (var i = es.length - 1; i >= 0; i--) {
    var u = es[i].name;
    var x = u.match(/[?&]auth=([^&#]+)/);
    if (x && /pcloud\.com/.test(u)) return 'r|' + u.split('/')[2] + '|' + x[1];
  }
  for (var k in localStorage) {
    if (/auth/i.test(k)) {
      var v = localStorage.getItem(k);
      if (v && v.length > 20 && v.length < 90 && !/[\s{}"]/.test(v)) return 'l|' + v;
    }
  }
}catch(e){} return '';})()
''';

class _TelaLoginSiteState extends State<TelaLoginSite> {
  late final WebViewController _web;
  Timer? _timer;
  bool _carregando = true, _conferindo = false, _pronto = false;
  String? _erro;
  final Set<String> _testadas = {};

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          if (mounted) setState(() => _carregando = false);
        },
      ));
    // começa sem sessão antiga
    WebViewCookieManager().clearCookies().whenComplete(() {
      _web.loadRequest(Uri.parse('https://my.pcloud.com/#page=login'));
    });
    _timer = Timer.periodic(const Duration(milliseconds: 1200), (_) => _conferir());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _conferir() async {
    if (_conferindo || _pronto || !mounted) return;
    _conferindo = true;
    try {
      final achados = <(String?, String)>[];
      try {
        var r = '${await _web.runJavaScriptReturningResult(_procurar)}';
        if (r.startsWith('"')) r = jsonDecode(r) as String;
        if (r.isNotEmpty) {
          final p = r.split('|');
          if (p[0] == 'r' && p.length >= 3) {
            achados.add((p[1], p[2]));
          } else if (p.length >= 2) {
            achados.add((null, p[1]));
          }
        }
      } catch (_) {}
      // o Android também lê os cookies protegidos que o JavaScript não vê
      final ck = await Nativo.cookies('https://my.pcloud.com');
      final m = RegExp(r'(?:^|;\s*)pcauth=([^;]+)').firstMatch(ck ?? '');
      if (m != null) achados.add((null, m.group(1)!));

      for (final (h, chave) in achados) {
        final c = Uri.decodeComponent(chave);
        if (!_testadas.add(c)) continue;
        try {
          await PCloud.i.entrarComChaveDoSite(c, host: h);
          _pronto = true;
          _timer?.cancel();
          if (mounted) Navigator.of(context).pop(true);
          return;
        } on PCloudErro catch (e) {
          if (mounted) setState(() => _erro = e.msg);
        }
      }
    } finally {
      _conferindo = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Cor.fundo,
        title: const Text('Entrar no pCloud'),
        bottom: _carregando ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator(minHeight: 3)) : null,
      ),
      body: Column(children: [
        Container(
          width: double.infinity,
          color: Cor.fundo,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Text(
            _erro ?? 'Entre com seu e-mail, senha e o código da verificação em duas etapas. Quando terminar, o app continua sozinho.',
            style: Txt.legenda.copyWith(color: _erro == null ? Cor.texto2 : Cor.erro),
          ),
        ),
        Expanded(child: WebViewWidget(controller: _web)),
      ]),
    );
  }
}
