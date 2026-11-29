// Aba do VK: conectar a conta, álbuns, comunidades, busca e a lista de vídeos de cada álbum.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../nativo.dart';
import '../pcloud.dart';
import '../progresso.dart';
import '../reprodutor.dart';
import '../tema.dart';
import '../util.dart';
import '../vk.dart';
import '../widgets/comum.dart';
import '../widgets/mini_player.dart';
import 'pasta.dart';
import 'player.dart';

/// Conteúdo da aba VK na tela inicial.
class PainelVk extends StatelessWidget {
  final Widget cabecalho;
  const PainelVk({super.key, required this.cabecalho});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Vk.i, Progresso.i]),
      builder: (context, _) {
        final vk = Vk.i;
        final continuar = [
          for (final m in Progresso.i.continuar())
            if (m.id < 0 && vk.arquivo(m.id) != null) vk.arquivo(m.id)!,
        ];
        return RefreshIndicator(
          color: Cor.violeta,
          backgroundColor: Cor.cartao,
          onRefresh: vk.atualizar,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              SliverToBoxAdapter(child: cabecalho),
              if (!vk.conectado)
                const SliverToBoxAdapter(child: _Conectar())
              else ...[
                SliverToBoxAdapter(child: _Perfil(vk: vk)),
                if (vk.erro != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: _Aviso(texto: vk.erro!, icone: Icons.cloud_off_rounded, cor: Cor.erro, aoTocar: vk.atualizar),
                    ),
                  ),
                if (vk.semArquivos)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: _Aviso(
                        texto: 'O VK não está liberando os vídeos para este app de conexão (${vk.nomeClienteAtual}). Toque para conectar de outro jeito.',
                        icone: Icons.sync_problem_rounded,
                        cor: Cor.ambar,
                        aoTocar: () => trocarModoVk(context),
                      ),
                    ),
                  ),
                if (continuar.isNotEmpty) ...[
                  const SliverToBoxAdapter(child: _Titulo('Continuar no VK')),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 180,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: continuar.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, i) => _Continuar(a: continuar[i]),
                      ),
                    ),
                  ),
                ],
                if (vk.albuns.isEmpty && vk.atualizando)
                  const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())))
                else if (vk.albuns.isNotEmpty) ...[
                  SliverToBoxAdapter(child: _Titulo('Meus álbuns', extra: '${vk.albuns.length}')),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverGrid.builder(
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 260,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: .86,
                      ),
                      itemCount: vk.albuns.length,
                      itemBuilder: (context, i) => CartaoAlbumVk(al: vk.albuns[i]),
                    ),
                  ),
                ],
                if (vk.comunidades.isNotEmpty) ...[
                  SliverToBoxAdapter(child: _Titulo('Comunidades', extra: '${vk.comunidades.length}')),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList.builder(
                      itemCount: vk.comunidades.length,
                      itemBuilder: (context, i) => _LinhaComunidade(c: vk.comunidades[i]),
                    ),
                  ),
                ],
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        );
      },
    );
  }
}

class _Titulo extends StatelessWidget {
  final String texto;
  final String? extra;
  const _Titulo(this.texto, {this.extra});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 12),
        child: Row(children: [
          Text(texto, style: Txt.secao),
          if (extra != null) ...[const SizedBox(width: 8), Selo(extra!)],
        ]),
      );
}

class _Aviso extends StatelessWidget {
  final String texto;
  final IconData icone;
  final Color cor;
  final VoidCallback? aoTocar;
  const _Aviso({required this.texto, required this.icone, required this.cor, this.aoTocar});
  @override
  Widget build(BuildContext context) => Cartao(
        cor: cor.withValues(alpha: .10),
        padding: const EdgeInsets.all(14),
        aoTocar: aoTocar,
        child: Row(children: [
          Icon(icone, color: cor, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(texto, style: Txt.corpo.copyWith(fontSize: 13))),
          if (aoTocar != null) Icon(Icons.chevron_right_rounded, color: Cor.texto3),
        ]),
      );
}

/// Antes de conectar.
class _Conectar extends StatelessWidget {
  const _Conectar();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
        child: Cartao(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(gradient: Cor.degrade, borderRadius: BorderRadius.circular(17)),
              child: const Center(child: Text('VK', style: TextStyle(fontFamily: 'Bricolage', fontWeight: FontWeight.w800, fontSize: 20, color: Colors.white))),
            ),
            const SizedBox(height: 16),
            Text('Suas aulas do VK aqui', style: Txt.tituloM),
            const SizedBox(height: 6),
            Text(
              'Conecte sua conta do VK para assistir aos vídeos de lá com este player: tela apagada, qualidade de 144p a 1080p, velocidade e retomada de onde parou.',
              style: Txt.corpo.copyWith(color: Cor.texto2),
            ),
            const SizedBox(height: 18),
            BotaoDegrade(texto: 'Conectar o VK', icone: Icons.link_rounded, aoTocar: () => conectarVk(context)),
            const SizedBox(height: 10),
            Text(
              'O login é feito na página oficial do VK. O app usa o mesmo tipo de conexão de apps não oficiais do VK; em casos raros o VK pode pedir uma confirmação de segurança.',
              style: Txt.legenda.copyWith(fontSize: 11.5, color: Cor.texto3),
            ),
          ]),
        ),
      );
}

class _Perfil extends StatelessWidget {
  final Vk vk;
  const _Perfil({required this.vk});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
        child: Column(children: [
          Row(children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: Cor.cartao2,
              backgroundImage: vk.foto == null ? null : NetworkImage(vk.foto!),
              child: vk.foto == null ? Icon(Icons.person_rounded, color: Cor.texto2) : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(vk.nome ?? 'Conta do VK', maxLines: 1, overflow: TextOverflow.ellipsis, style: Txt.corpoForte),
                Text(
                  vk.atualizando ? 'Atualizando…' : '${vk.albuns.length} álbuns · ${vk.comunidades.length} comunidades',
                  style: Txt.legenda.copyWith(fontSize: 12),
                ),
              ]),
            ),
            IconButton(onPressed: vk.atualizando ? null : vk.atualizar, icon: Icon(Icons.refresh_rounded, color: Cor.texto2)),
          ]),
          const SizedBox(height: 12),
          Material(
            color: Cor.cartao,
            shape: StadiumBorder(side: BorderSide(color: Cor.borda)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => Navigator.of(context).push(rota(const TelaBuscaVk())),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                child: Row(children: [
                  Icon(Icons.search_rounded, color: Cor.texto3, size: 20),
                  const SizedBox(width: 10),
                  Text('Buscar nos seus álbuns e no VK', style: Txt.corpo.copyWith(color: Cor.texto3)),
                ]),
              ),
            ),
          ),
        ]),
      );
}

class _Continuar extends StatelessWidget {
  final Arquivo a;
  const _Continuar({required this.a});
  @override
  Widget build(BuildContext context) {
    final m = Progresso.i.de(a.id);
    return SizedBox(
      width: 200,
      child: GestureDetector(
        onTap: () => tocarAula(context, a, Vk.i.filaDe(a) ?? [a]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(fit: StackFit.expand, children: [
              Capa(arquivo: a, raio: 16),
              Positioned(left: 0, right: 0, bottom: 0, child: BarraProgresso(valor: m?.fracao ?? 0, altura: 4, fundo: Colors.black45, cor: Cor.vermelho)),
            ]),
          ),
          const SizedBox(height: 8),
          Text(a.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.corpoForte.copyWith(fontSize: 13)),
          Text(a.grupo, maxLines: 1, overflow: TextOverflow.ellipsis, style: Txt.legenda.copyWith(fontSize: 11.5)),
        ]),
      ),
    );
  }
}

/// Progresso de um álbum (só se a lista já foi carregada alguma vez).
double? _fracaoAlbum(AlbumVk al) {
  final l = Vk.i.lista(al);
  if (l == null || l.isEmpty) return null;
  var s = 0.0;
  for (final a in l) {
    s += Progresso.i.fracao(a.id);
  }
  return s / l.length;
}

class CartaoAlbumVk extends StatelessWidget {
  final AlbumVk al;
  const CartaoAlbumVk({super.key, required this.al});

  @override
  Widget build(BuildContext context) {
    final cores = Cor.capa(al.titulo);
    final frac = _fracaoAlbum(al);
    return Material(
      color: Cor.cartao,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: Cor.borda)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(rota(TelaAlbumVk(al: al))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: cores, begin: Alignment.topLeft, end: Alignment.bottomRight))),
              if (al.capa != null)
                Image.network(al.capa!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x8C000000)]),
                ),
              ),
              Positioned(
                left: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: .55), borderRadius: BorderRadius.circular(8)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.video_library_rounded, color: Colors.white, size: 13),
                    const SizedBox(width: 4),
                    Text('${al.total}', style: Txt.mini.copyWith(color: Colors.white)),
                  ]),
                ),
              ),
              if (frac != null)
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: Container(
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: .4), shape: BoxShape.circle),
                    child: AnelProgresso(
                      valor: frac,
                      tam: 38,
                      centro: frac >= .999
                          ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                          : Text('${(frac * 100).round()}%', style: Txt.mini.copyWith(color: Colors.white, fontSize: 9)),
                    ),
                  ),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Text(al.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.corpoForte.copyWith(fontSize: 13.5, height: 1.25)),
          ),
        ]),
      ),
    );
  }
}

class _LinhaComunidade extends StatelessWidget {
  final ComunidadeVk c;
  const _LinhaComunidade({required this.c});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Cartao(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          raio: 18,
          aoTocar: () => Navigator.of(context).push(rota(TelaComunidadeVk(c: c))),
          child: Row(children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: Cor.cartao2,
              backgroundImage: c.foto == null ? null : NetworkImage(c.foto!),
              child: c.foto == null ? Icon(Icons.groups_rounded, color: Cor.texto2, size: 20) : null,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(c.nome, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.corpoForte.copyWith(fontSize: 14))),
            Icon(Icons.chevron_right_rounded, color: Cor.texto3),
          ]),
        ),
      );
}

// ═══════════════════════════ login ═══════════════════════════

Future<void> conectarVk(BuildContext context) async {
  final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const TelaLoginSenhaVk()));
  if (ok == true && context.mounted) avisar(context, 'VK conectado!');
}

Future<void> trocarModoVk(BuildContext context) async {
  final vk = Vk.i;
  final escolha = await abrirPainel<int>(
    context: context,
    builder: (c) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 4), child: Text('App de conexão', style: Txt.tituloM)),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Text('Se os vídeos não abrirem, conecte usando outro app. Você entra no VK de novo.', style: Txt.legenda),
        ),
        _itemCliente(c, -1, 'Automático', 'Tenta um a um', vk.clientePreferido),
        for (var k = 0; k < Vk.clientesDiretos.length; k++)
          _itemCliente(c, k, Vk.clientesDiretos[k].$1, k == 0 ? 'Recomendado' : null, vk.clientePreferido),
      ]),
    ),
  );
  if (escolha == null || !context.mounted) return;
  await vk.escolherCliente(escolha);
  if (context.mounted) await conectarVk(context);
}

Widget _itemCliente(BuildContext c, int valor, String nome, String? sub, int atual) => ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      selected: valor == atual,
      selectedTileColor: Cor.violeta.withValues(alpha: .12),
      leading: Icon(valor == atual ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: valor == atual ? Cor.violeta : Cor.texto3),
      title: Text(nome, style: Txt.corpoForte),
      subtitle: sub == null ? null : Text(sub, style: Txt.legenda),
      onTap: () => Navigator.pop(c, valor),
    );

/// Login com e-mail/telefone e senha (abre o campo de código ou captcha quando o VK pede).
class TelaLoginSenhaVk extends StatefulWidget {
  const TelaLoginSenhaVk({super.key});
  @override
  State<TelaLoginSenhaVk> createState() => _TelaLoginSenhaVkState();
}

class _TelaLoginSenhaVkState extends State<TelaLoginSenhaVk> {
  final _login = TextEditingController();
  final _senha = TextEditingController();
  final _codigo = TextEditingController();
  final _captcha = TextEditingController();
  bool _verSenha = false, _entrando = false;
  String? _erro;

  @override
  void dispose() {
    Vk.i.cancelarLoginSenha();
    _login.dispose();
    _senha.dispose();
    _codigo.dispose();
    _captcha.dispose();
    super.dispose();
  }

  Future<void> _escolherApp() async {
    final vk = Vk.i;
    FocusScope.of(context).unfocus();
    final esc = await abrirPainel<int>(
      context: context,
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 4), child: Text('App de conexão', style: Txt.tituloM)),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Text('O app entra no VK usando a identificação de um destes. Se um não for aceito, escolha outro.', style: Txt.legenda),
          ),
          _opcaoApp(c, -1, 'Automático', 'Tenta um a um até funcionar', vk.clientePreferido),
          for (var k = 0; k < Vk.clientesDiretos.length; k++)
            _opcaoApp(c, k, Vk.clientesDiretos[k].$1, k == 0 ? 'Recomendado' : null, vk.clientePreferido),
        ]),
      ),
    );
    if (esc != null) await vk.escolherCliente(esc);
  }

  Widget _opcaoApp(BuildContext c, int valor, String nome, String? sub, int atual) => ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        selected: valor == atual,
        selectedTileColor: Cor.violeta.withValues(alpha: .12),
        leading: Icon(valor == atual ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: valor == atual ? Cor.violeta : Cor.texto3),
        title: Text(nome, style: Txt.corpoForte),
        subtitle: sub == null ? null : Text(sub, style: Txt.legenda),
        onTap: () => Navigator.pop(c, valor),
      );

  Future<void> _confirmarNoApp() async {
    final vk = Vk.i;
    final url = vk.validacaoUrl;
    if (url == null) return;
    final confirmou = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => TelaValidacaoVk(url: url)));
    if (confirmou != true || !mounted) return;
    setState(() {
      _entrando = true;
      _erro = null;
    });
    try {
      await vk.concluirValidacao();
      if (mounted) Navigator.of(context).pop(true);
    } on VkErro catch (e) {
      if (!mounted) return;
      // se ainda pedir código (-20), mantém a tela e deixa digitar
      setState(() {
        _entrando = false;
        _erro = e.codigo == -20 ? 'Ainda falta confirmar. Tente de novo ou digite o código.' : (e.codigo == -21 ? null : e.msg);
      });
    } finally {
      if (mounted && _entrando) setState(() => _entrando = false);
    }
  }

  Future<void> _entrar({bool sms = false}) async {
    final vk = Vk.i;
    final l = _login.text.trim(), s = _senha.text;
    if (l.isEmpty || s.isEmpty) {
      setState(() => _erro = 'Preencha o e-mail (ou telefone) e a senha.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _entrando = true;
      _erro = null;
    });
    try {
      if (sms) {
        await vk.enviarSms();
        if (mounted) {
          setState(() => _entrando = false);
          avisar(context, 'Se houver SMS, ele deve chegar em instantes.');
        }
        return;
      }
      await vk.entrarSenhaVk(
        l,
        s,
        codigo: vk.pedeCodigo && _codigo.text.trim().isNotEmpty ? _codigo.text.trim() : null,
        captcha: vk.captchaImg != null && _captcha.text.trim().isNotEmpty ? _captcha.text.trim() : null,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on VkErro catch (e) {
      if (!mounted) return;
      setState(() {
        _entrando = false;
        // -20 (pede código) e -21 (pede captcha) não são erros: a tela se ajusta
        _erro = (e.codigo == -20 || e.codigo == -21) ? null : e.msg;
        if (e.codigo == -21) _captcha.clear();
      });
    } finally {
      if (mounted && _entrando) setState(() => _entrando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vk = Vk.i;
    return Scaffold(
      appBar: AppBar(title: const Text('Conectar o VK')),
      body: ListenableBuilder(
        listenable: vk,
        builder: (context, _) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(gradient: Cor.degrade, borderRadius: BorderRadius.circular(15)),
                    child: const Center(child: Text('VK', style: TextStyle(fontFamily: 'Bricolage', fontWeight: FontWeight.w800, fontSize: 18, color: Colors.white))),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Entre na sua conta do VK', style: Txt.tituloM)),
                ]),
                const SizedBox(height: 18),
                TextField(
                  controller: _login,
                  enabled: !vk.pedeCodigo,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'E-mail ou telefone', prefixIcon: Icon(Icons.person_outline_rounded)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _senha,
                  enabled: !vk.pedeCodigo,
                  obscureText: !_verSenha,
                  onSubmitted: (_) => _entrar(),
                  decoration: InputDecoration(
                    labelText: 'Senha',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(_verSenha ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                      onPressed: () => setState(() => _verSenha = !_verSenha),
                    ),
                  ),
                ),
                // captcha, quando o VK pede
                if (vk.captchaImg != null) ...[
                  const SizedBox(height: 16),
                  Text('Digite as letras da imagem:', style: Txt.legenda),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(vk.captchaImg!, height: 70, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(height: 70)),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _captcha,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _entrar(),
                    decoration: const InputDecoration(labelText: 'Código da imagem', prefixIcon: Icon(Icons.image_outlined)),
                  ),
                ],
                // código da verificação em duas etapas
                if (vk.pedeCodigo) ...[
                  const SizedBox(height: 16),
                  Cartao(
                    cor: Cor.violeta.withValues(alpha: .10),
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Icon(Icons.verified_user_outlined, color: Cor.violeta, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          vk.codigoPorApp
                              ? 'Abra seu app autenticador e digite o código do VK.'
                              : 'O VK enviou um código por SMS${vk.telefoneMascara != null ? ' para ${vk.telefoneMascara}' : ''}.',
                          style: Txt.corpo.copyWith(fontSize: 13),
                        ),
                      ),
                    ]),
                  ),
                  if (vk.validacaoUrl != null) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Cor.violeta),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: _entrando ? null : _confirmarNoApp,
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: const Text('Confirmar no app/página do VK'),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('Abre a confirmação do VK (pode usar o app VK instalado). Depois de confirmar, o login termina sozinho.',
                        textAlign: TextAlign.center, style: Txt.legenda.copyWith(fontSize: 11.5, color: Cor.texto3)),
                    const Row(children: [Expanded(child: Divider()), Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Text('ou')), Expanded(child: Divider())]),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _codigo,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    onSubmitted: (_) => _entrar(),
                    decoration: const InputDecoration(labelText: 'Código de verificação', prefixIcon: Icon(Icons.pin_rounded)),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _entrando ? null : () => _entrar(sms: true),
                      child: Text(vk.codigoPorApp ? 'Não tenho o app — enviar SMS' : 'Reenviar código por SMS'),
                    ),
                  ),
                ],
                if (!vk.pedeCodigo && vk.captchaImg == null) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: _entrando ? null : _escolherApp,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.tune_rounded, size: 16, color: Cor.texto2),
                            const SizedBox(width: 6),
                            Text('App de conexão: ${vk.clientePreferido < 0 ? 'Automático' : Vk.clientesDiretos[vk.clientePreferido].$1}',
                                style: Txt.legenda.copyWith(fontSize: 12.5)),
                            Icon(Icons.expand_more_rounded, size: 16, color: Cor.texto2),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                BotaoDegrade(
                  texto: vk.pedeCodigo ? 'Confirmar código' : (vk.captchaImg != null ? 'Confirmar' : 'Entrar'),
                  icone: Icons.login_rounded,
                  carregando: _entrando,
                  aoTocar: _entrando ? null : () => _entrar(),
                ),
                if (_erro != null) ...[
                  const SizedBox(height: 14),
                  Cartao(
                    cor: Cor.erro.withValues(alpha: .1),
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Icon(Icons.error_outline_rounded, color: Cor.erro, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_erro!, style: Txt.corpo.copyWith(fontSize: 13.5))),
                    ]),
                  ),
                ],
                const SizedBox(height: 16),
                Center(
                  child: TextButton.icon(
                    onPressed: _entrando
                        ? null
                        : () async {
                            final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const TelaLoginVk()));
                            if (ok == true && context.mounted) Navigator.of(context).pop(true);
                          },
                    icon: const Icon(Icons.public_rounded, size: 18),
                    label: const Text('Entrar pela página do VK'),
                  ),
                ),
                Text(
                  'A senha não fica guardada: o VK devolve ao app uma chave de acesso que fica só neste celular.',
                  textAlign: TextAlign.center,
                  style: Txt.legenda.copyWith(fontSize: 11.5, color: Cor.texto3),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Login pela página oficial do VK (webview). Útil com verificação em duas etapas
/// e quando o login por senha está bloqueado. "VK para Android" não funciona aqui.
class TelaLoginVk extends StatefulWidget {
  const TelaLoginVk({super.key});
  @override
  State<TelaLoginVk> createState() => _TelaLoginVkState();
}

class _TelaLoginVkState extends State<TelaLoginVk> {
  late WebViewController _web;
  bool _carregando = true, _terminando = false;
  String? _erro;
  int _ci = 1; // Kate Mobile (abre a página); VK para Android é recusado aqui

  @override
  void initState() {
    super.initState();
    _montar();
  }

  void _montar() {
    _terminando = false;
    _carregando = true;
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (u) => _conferir(u),
        onPageFinished: (u) {
          _conferir(u);
          if (mounted) setState(() => _carregando = false);
        },
        onUrlChange: (c) => _conferir(c.url),
        onNavigationRequest: (r) {
          if (r.url.startsWith(Vk.retorno)) {
            _conferir(r.url);
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ))
      ..loadRequest(Vk.i.urlLogin(ci: _ci));
  }

  Future<void> _conferir(String? url) async {
    if (url == null || !url.startsWith(Vk.retorno) || _terminando) return;
    if (!url.contains('access_token=') && !url.contains('error=')) return;
    _terminando = true;
    setState(() => _carregando = true);
    try {
      await Vk.i.definirAgentePorCliente(_ci);
      await Vk.i.entrarRetorno(url);
      if (mounted) Navigator.of(context).pop(true);
    } on VkErro catch (e) {
      _terminando = false;
      if (mounted) setState(() {
            _erro = e.msg;
            _carregando = false;
          });
    }
  }

  Future<void> _trocarApp() async {
    final esc = await abrirPainel<int>(
      context: context,
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: Text('Entrar como qual app?', style: Txt.tituloM)),
          for (var k = 0; k < Vk.clientesDiretos.length; k++)
            _itemCliente(c, k, Vk.clientesDiretos[k].$1,
                k == 0 ? 'Não funciona pela página' : (k == 1 ? 'Recomendado' : (k == Vk.clientesDiretos.length - 1 ? 'Também funciona pela página' : null)), _ci),
        ]),
      ),
    );
    if (esc != null && esc != _ci && mounted) {
      setState(() => _ci = esc);
      _montar();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Cor.fundo,
          title: const Text('Entrar pela página'),
          actions: [
            TextButton.icon(
              onPressed: _trocarApp,
              icon: Icon(Icons.tune_rounded, size: 16, color: Cor.texto2),
              label: Text(Vk.clientesDiretos[_ci].$1, style: Txt.legenda.copyWith(fontSize: 12.5)),
            ),
          ],
          bottom: _carregando ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator(minHeight: 3)) : null,
        ),
        body: Column(children: [
          Container(
            width: double.infinity,
            color: Cor.fundo,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              _erro ?? 'Entre no VK e toque em "Permitir". Se a página recusar o app, troque no canto superior direito.',
              style: Txt.legenda.copyWith(color: _erro == null ? Cor.texto2 : Cor.erro),
            ),
          ),
          Expanded(child: WebViewWidget(controller: _web)),
        ]),
      );
}


/// Página de confirmação do VK (verificação em duas etapas). Pode abrir o app VK instalado.
class TelaValidacaoVk extends StatefulWidget {
  final String url;
  const TelaValidacaoVk({super.key, required this.url});
  @override
  State<TelaValidacaoVk> createState() => _TelaValidacaoVkState();
}

class _TelaValidacaoVkState extends State<TelaValidacaoVk> {
  late final WebViewController _web;
  bool _carregando = true;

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
        onUrlChange: (c) {
          // se o VK já devolver um token nesse meio, encerra confirmando
          final u = c.url ?? '';
          if (u.contains('access_token=') || u.startsWith(Vk.retorno)) {
            if (mounted) Navigator.of(context).pop(true);
          }
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Cor.fundo,
          title: const Text('Confirmar no VK'),
          actions: [
            TextButton.icon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text('Já confirmei'),
            ),
          ],
          bottom: _carregando ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator(minHeight: 3)) : null,
        ),
        body: Column(children: [
          Container(
            width: double.infinity,
            color: Cor.fundo,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text('Confirme o login aqui (ou toque em "abrir no app VK", se aparecer). Depois toque em "Já confirmei".',
                style: Txt.legenda.copyWith(color: Cor.texto2)),
          ),
          Expanded(child: WebViewWidget(controller: _web)),
        ]),
      );
}

// ═══════════════════════════ álbum ═══════════════════════════

class TelaAlbumVk extends StatefulWidget {
  final AlbumVk al;
  const TelaAlbumVk({super.key, required this.al});
  @override
  State<TelaAlbumVk> createState() => _TelaAlbumVkState();
}

class _TelaAlbumVkState extends State<TelaAlbumVk> {
  List<Arquivo>? _lista;
  String? _erro;
  int _feitos = 0, _total = 0;
  bool _carregando = false;
  bool _porNome = true;
  String _busca = '';
  bool _buscando = false;

  AlbumVk get al => widget.al;

  @override
  void initState() {
    super.initState();
    _lista = Vk.i.lista(al);
    _ordem();
    if (_lista == null) _carregar();
  }

  Future<void> _ordem() async {
    final sp = await _prefs();
    if (!mounted) return;
    setState(() => _porNome = sp ?? true);
  }

  Future<bool?> _prefs() async => Progresso.i.ordemVk(al.chave);

  Future<void> _carregar({bool recarregar = false}) async {
    if (_carregando) return;
    setState(() {
      _carregando = true;
      _erro = null;
      _feitos = 0;
      _total = al.total;
    });
    try {
      final l = await Vk.i.videos(al, recarregar: recarregar, progresso: (f, t) {
        if (mounted) {
          setState(() {
            _feitos = f;
            _total = t;
          });
        }
      });
      if (mounted) setState(() => _lista = l);
    } on VkErro catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  List<Arquivo> get _ordenada {
    final l = [...?_lista];
    if (_porNome) l.sort((a, b) => comparaNatural(a.nome, b.nome));
    return l;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Progresso.i, Reprodutor.i]),
      builder: (context, _) {
        final todas = _ordenada;
        final q = semAcento(_busca.trim());
        final mostrar = q.isEmpty ? todas : todas.where((a) => semAcento(a.nome).contains(q)).toList();
        final vistas = todas.where((a) => Progresso.i.vista(a.id)).length;
        final frac = todas.isEmpty ? 0.0 : todas.fold(0.0, (s, a) => s + Progresso.i.fracao(a.id)) / todas.length;
        Arquivo? proxima;
        for (final a in todas) {
          if (!Progresso.i.vista(a.id) && !a.externo) {
            proxima = a;
            break;
          }
        }
        final dur = todas.fold(Duration.zero, (s, a) => s + a.duracaoD);
        final cores = Cor.capa(al.titulo);
        return Scaffold(
          bottomNavigationBar: const MiniPlayer(),
          body: RefreshIndicator(
            color: Cor.violeta,
            onRefresh: () => _carregar(recarregar: true),
            child: CustomScrollView(slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 250,
                backgroundColor: Cor.fundo,
                actions: [
                  IconButton(
                    icon: Icon(_buscando ? Icons.close_rounded : Icons.search_rounded),
                    onPressed: () => setState(() {
                      _buscando = !_buscando;
                      _busca = '';
                    }),
                  ),
                  PopupMenuButton<String>(
                    color: Cor.cartao2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    onSelected: (v) {
                      switch (v) {
                        case 'nome':
                          setState(() => _porNome = true);
                          Progresso.i.definirOrdemVk(al.chave, true);
                        case 'album':
                          setState(() => _porNome = false);
                          Progresso.i.definirOrdemVk(al.chave, false);
                        case 'atualizar':
                          _carregar(recarregar: true);
                        case 'vista':
                          Progresso.i.marcarLista(todas, true);
                        case 'zerar':
                          Progresso.i.marcarLista(todas, false);
                      }
                    },
                    itemBuilder: (_) => [
                      CheckedPopupMenuItem(value: 'nome', checked: _porNome, child: const Text('Ordem por nome (Aula 1, 2, 3…)')),
                      CheckedPopupMenuItem(value: 'album', checked: !_porNome, child: const Text('Ordem do álbum no VK')),
                      const PopupMenuDivider(),
                      const PopupMenuItem(value: 'atualizar', child: Text('Atualizar a lista')),
                      const PopupMenuItem(value: 'vista', child: Text('Marcar tudo como assistido')),
                      const PopupMenuItem(value: 'zerar', child: Text('Zerar o progresso')),
                    ],
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  collapseMode: CollapseMode.parallax,
                  background: Stack(fit: StackFit.expand, children: [
                    DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: cores, begin: Alignment.topLeft, end: Alignment.bottomRight))),
                    if (al.capa != null) Opacity(opacity: .55, child: Image.network(al.capa!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox())),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [const Color(0x55000000), Cor.fundo.withValues(alpha: .2), Cor.fundo],
                          stops: const [0, .5, 1],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: 18,
                      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Selo('VK', icone: Icons.smart_display_rounded, cor: Cor.texto, fundo: Cor.claro ? Colors.white.withValues(alpha: .75) : Colors.black26),
                            const SizedBox(height: 8),
                            Text(al.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.titulo),
                            const SizedBox(height: 8),
                            Wrap(spacing: 6, runSpacing: 6, children: [
                              Selo('${_lista?.length ?? al.total} vídeos', icone: Icons.play_lesson_rounded, cor: Cor.texto, fundo: Cor.claro ? Colors.white.withValues(alpha: .75) : Colors.black26),
                              if (dur > Duration.zero)
                                Selo(duracaoCurta(dur), icone: Icons.schedule_rounded, cor: Cor.texto, fundo: Cor.claro ? Colors.white.withValues(alpha: .75) : Colors.black26),
                              if (vistas > 0)
                                Selo('$vistas vistos', icone: Icons.check_rounded, cor: Cor.texto, fundo: Cor.claro ? Colors.white.withValues(alpha: .75) : Colors.black26),
                            ]),
                          ]),
                        ),
                        if (_lista != null) ...[const SizedBox(width: 12), AnelProgresso(valor: frac, tam: 58)],
                      ]),
                    ),
                  ]),
                ),
              ),
              if (_buscando)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: TextField(
                      autofocus: true,
                      onChanged: (v) => setState(() => _busca = v),
                      decoration: const InputDecoration(hintText: 'Buscar neste álbum', prefixIcon: Icon(Icons.search_rounded)),
                    ),
                  ),
                ),
              if (_carregando)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_total > 0 ? 'Carregando $_feitos de $_total vídeos…' : 'Carregando…', style: Txt.legenda),
                      const SizedBox(height: 8),
                      BarraProgresso(valor: _total > 0 ? _feitos / _total : 0, altura: 5, cor: Cor.violeta),
                    ]),
                  ),
                ),
              if (_erro != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    child: _Aviso(texto: _erro!, icone: Icons.error_outline_rounded, cor: Cor.erro, aoTocar: _carregar),
                  ),
                ),
              if (proxima != null && q.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: BotaoDegrade(
                      texto: vistas == 0 && Progresso.i.fracao(proxima.id) == 0 ? 'Começar' : 'Continuar: ${proxima.titulo}',
                      icone: Icons.play_arrow_rounded,
                      aoTocar: () => tocarAula(context, proxima!, todas),
                    ),
                  ),
                ),
              if (q.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 4), child: Text('${mostrar.length} encontrados', style: Txt.legenda)),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 28),
                sliver: SliverList.builder(
                  itemCount: mostrar.length,
                  itemBuilder: (context, i) {
                    final a = mostrar[i];
                    return ItemAula(
                      a: a,
                      numero: todas.indexOf(a) + 1,
                      atual: Reprodutor.i.atual?.id == a.id,
                      tocando: Reprodutor.i.tocando,
                      aoTocar: () => a.externo ? _abrirExterno(context, a) : tocarAula(context, a, todas),
                      aoSegurar: () => opcoesAula(context, a),
                    );
                  },
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}

void _abrirExterno(BuildContext context, Arquivo a) {
  final u = Uri.tryParse(a.linkExterno ?? '');
  if (u != null) Nativo.abrir(u);
  avisar(context, 'Este vídeo fica em outro site; abrindo no navegador.');
}

// ═══════════════════════════ comunidade ═══════════════════════════

class TelaComunidadeVk extends StatefulWidget {
  final ComunidadeVk c;
  const TelaComunidadeVk({super.key, required this.c});
  @override
  State<TelaComunidadeVk> createState() => _TelaComunidadeVkState();
}

class _TelaComunidadeVkState extends State<TelaComunidadeVk> {
  late Future<List<AlbumVk>> _albuns = Vk.i.albunsDe(-widget.c.id);

  @override
  Widget build(BuildContext context) => Scaffold(
        bottomNavigationBar: const MiniPlayer(),
        appBar: AppBar(title: Text(widget.c.nome, maxLines: 1, overflow: TextOverflow.ellipsis)),
        body: FutureBuilder<List<AlbumVk>>(
          future: _albuns,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (s.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('${s.error}', textAlign: TextAlign.center, style: Txt.corpo),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: () => setState(() => _albuns = Vk.i.albunsDe(-widget.c.id)), child: const Text('Tentar de novo')),
                  ]),
                ),
              );
            }
            final l = s.data ?? const <AlbumVk>[];
            if (l.isEmpty) return Center(child: Text('Esta comunidade não tem vídeos.', style: Txt.legenda));
            return ListenableBuilder(
              listenable: Progresso.i,
              builder: (context, _) => GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 260,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: .86,
                ),
                itemCount: l.length,
                itemBuilder: (_, i) => CartaoAlbumVk(al: l[i]),
              ),
            );
          },
        ),
      );
}

// ═══════════════════════════ busca ═══════════════════════════

class TelaBuscaVk extends StatefulWidget {
  const TelaBuscaVk({super.key});
  @override
  State<TelaBuscaVk> createState() => _TelaBuscaVkState();
}

class _TelaBuscaVkState extends State<TelaBuscaVk> {
  String _q = '';
  List<Arquivo>? _vk;
  bool _buscandoVk = false;
  String? _erro;
  Timer? _espera;

  List<Arquivo> _locais(String q) {
    final r = <Arquivo>[];
    final vistos = <int>{};
    for (final al in Vk.i.albuns) {
      for (final a in Vk.i.lista(al) ?? const <Arquivo>[]) {
        if (semAcento(a.nome).contains(q) && vistos.add(a.id)) r.add(a);
      }
    }
    return r;
  }

  Future<void> _buscarVk() async {
    final q = _q.trim();
    if (q.length < 2) return;
    setState(() {
      _buscandoVk = true;
      _erro = null;
    });
    try {
      final l = await Vk.i.buscar(q);
      if (mounted) setState(() => _vk = l);
    } on VkErro catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    } finally {
      if (mounted) setState(() => _buscandoVk = false);
    }
  }

  @override
  void dispose() {
    _espera?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = semAcento(_q.trim());
    final locais = q.length >= 2 ? _locais(q) : const <Arquivo>[];
    final carregados = Vk.i.albuns.where((a) => Vk.i.lista(a) != null).length;
    return Scaffold(
      bottomNavigationBar: const MiniPlayer(),
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            autofocus: true,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _buscarVk(),
            onChanged: (v) {
              setState(() {
                _q = v;
                _vk = null;
              });
              _espera?.cancel();
              _espera = Timer(const Duration(milliseconds: 900), _buscarVk);
            },
            decoration: const InputDecoration(hintText: 'Buscar vídeos', prefixIcon: Icon(Icons.search_rounded), contentPadding: EdgeInsets.symmetric(vertical: 12)),
          ),
        ),
      ),
      body: q.length < 2
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Busca nos álbuns já abertos ($carregados de ${Vk.i.albuns.length}) e no VK todo.',
                  textAlign: TextAlign.center,
                  style: Txt.legenda,
                ),
              ),
            )
          : ListenableBuilder(
              listenable: Reprodutor.i,
              builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(10, 8, 10, 24), children: [
                Padding(padding: const EdgeInsets.fromLTRB(10, 8, 10, 8), child: Text('Nos seus álbuns', style: Txt.secao)),
                if (locais.isEmpty)
                  Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 8), child: Text('Nada nos álbuns já abertos.', style: Txt.legenda)),
                for (var i = 0; i < locais.length && i < 100; i++)
                  ItemAula(
                    a: locais[i],
                    numero: i + 1,
                    atual: Reprodutor.i.atual?.id == locais[i].id,
                    tocando: Reprodutor.i.tocando,
                    aoTocar: () => tocarAula(context, locais[i], Vk.i.filaDe(locais[i]) ?? [locais[i]]),
                    aoSegurar: () => opcoesAula(context, locais[i]),
                  ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Row(children: [
                    Expanded(child: Text('No VK', style: Txt.secao)),
                    if (_buscandoVk) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  ]),
                ),
                if (_erro != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(_erro!, style: Txt.legenda.copyWith(color: Cor.erro))),
                if (_vk != null && _vk!.isEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text('Nada encontrado.', style: Txt.legenda)),
                for (var i = 0; i < (_vk?.length ?? 0); i++)
                  ItemAula(
                    a: _vk![i],
                    numero: i + 1,
                    atual: Reprodutor.i.atual?.id == _vk![i].id,
                    tocando: Reprodutor.i.tocando,
                    aoTocar: () => _vk![i].externo ? _abrirExterno(context, _vk![i]) : tocarAula(context, _vk![i], _vk!),
                  ),
              ]),
            ),
    );
  }
}
