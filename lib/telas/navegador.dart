// Navegador embutido: abre qualquer site dentro do app (login e vídeo no player do próprio site).
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../nativo.dart';
import '../tema.dart';

class TelaNavegador extends StatefulWidget {
  final String? inicial;
  const TelaNavegador({super.key, this.inicial});
  @override
  State<TelaNavegador> createState() => _TelaNavegadorState();
}

class _TelaNavegadorState extends State<TelaNavegador> {
  late final WebViewController _web;
  final _barra = TextEditingController();
  bool _carregando = true;
  int _progresso = 0;
  bool _podeVoltar = false, _editando = false;
  String _url = '';

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) {
          if (mounted) setState(() => _progresso = p);
        },
        onPageStarted: (u) {
          if (mounted) {
            setState(() {
              _carregando = true;
              _url = u;
              if (!_editando) _barra.text = _bonito(u);
            });
          }
        },
        onPageFinished: (u) async {
          final v = await _web.canGoBack();
          if (mounted) {
            setState(() {
              _carregando = false;
              _podeVoltar = v;
              _url = u;
              if (!_editando) _barra.text = _bonito(u);
            });
          }
        },
      ));
    // deixa o vídeo do site tocar sem exigir toque e habilita a tela cheia do player do site
    final p = _web.platform;
    if (p is AndroidWebViewController) {
      p.setMediaPlaybackRequiresUserGesture(false);
      p.setCustomWidgetCallbacks(
        onShowCustomWidget: (w, _) {
          Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => Scaffold(backgroundColor: Colors.black, body: w)));
        },
        onHideCustomWidget: () {
          if (mounted) Navigator.of(context).maybePop();
        },
      );
    }
    _web.loadRequest(Uri.parse(widget.inicial ?? 'https://www.google.com'));
  }

  @override
  void dispose() {
    _barra.dispose();
    super.dispose();
  }

  String _bonito(String u) {
    final x = Uri.tryParse(u);
    if (x == null) return u;
    return '${x.host}${x.path == '/' ? '' : x.path}';
  }

  void _ir(String texto) {
    var t = texto.trim();
    if (t.isEmpty) return;
    final ehUrl = !t.contains(' ') && t.contains('.');
    final uri = ehUrl ? Uri.parse(t.startsWith('http') ? t : 'https://$t') : Uri.https('www.google.com', '/search', {'q': t});
    _web.loadRequest(uri);
    setState(() => _editando = false);
    FocusScope.of(context).unfocus();
  }

  Future<bool> _voltar() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (feito, _) async {
        if (feito) return;
        if (await _voltar() && mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Cor.fundo,
          titleSpacing: 0,
          leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.of(context).maybePop()),
          title: Container(
            height: 42,
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(color: Cor.cartao, borderRadius: BorderRadius.circular(100), border: Border.all(color: Cor.borda)),
            child: Row(children: [
              Icon(_carregando ? Icons.hourglass_empty_rounded : Icons.lock_outline_rounded, size: 15, color: Cor.texto3),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _barra,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.go,
                  style: Txt.corpo.copyWith(fontSize: 13.5),
                  decoration: const InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: 'Pesquisar ou digitar endereço',
                  ),
                  onTap: () {
                    _editando = true;
                    _barra.selection = TextSelection(baseOffset: 0, extentOffset: _barra.text.length);
                  },
                  onSubmitted: _ir,
                  onEditingComplete: () {},
                ),
              ),
              if (_barra.text.isNotEmpty && _editando)
                GestureDetector(onTap: () => _barra.clear(), child: Icon(Icons.close_rounded, size: 16, color: Cor.texto3)),
            ]),
          ),
          actions: [
            IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: () => _web.reload()),
          ],
          bottom: _carregando && _progresso < 100
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(3),
                  child: LinearProgressIndicator(minHeight: 3, value: _progresso / 100, color: Cor.violeta, backgroundColor: Colors.transparent),
                )
              : null,
        ),
        body: WebViewWidget(controller: _web),
        bottomNavigationBar: SafeArea(
          child: SizedBox(
            height: 48,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                color: _podeVoltar ? Cor.texto : Cor.texto3,
                onPressed: _podeVoltar ? () => _web.goBack() : null,
              ),
              IconButton(
                icon: const Icon(Icons.arrow_forward_ios_rounded, size: 20),
                color: Cor.texto,
                onPressed: () async {
                  if (await _web.canGoForward()) _web.goForward();
                },
              ),
              IconButton(icon: const Icon(Icons.home_rounded, size: 22), color: Cor.texto, onPressed: () => _web.loadRequest(Uri.parse('https://www.google.com'))),
              IconButton(
                icon: const Icon(Icons.open_in_new_rounded, size: 21),
                color: Cor.texto,
                tooltip: 'Abrir no navegador do celular',
                onPressed: () {
                  if (_url.isNotEmpty) Nativo.abrir(Uri.parse(_url));
                },
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
