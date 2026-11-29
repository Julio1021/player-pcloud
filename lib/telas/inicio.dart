// Tela inicial: continuar de onde parou, cursos (pastas) com progresso e busca.
import 'package:flutter/material.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../biblioteca.dart';
import '../pcloud.dart';
import '../progresso.dart';
import '../reprodutor.dart';
import '../tema.dart';
import '../util.dart';
import '../vk.dart';
import '../widgets/comum.dart';
import '../widgets/mini_player.dart';
import 'ajustes.dart';
import 'navegador.dart';
import 'pasta.dart';
import 'player.dart';
import 'vk.dart';

class TelaInicio extends StatefulWidget {
  final int? aba;
  const TelaInicio({super.key, this.aba});
  @override
  State<TelaInicio> createState() => _TelaInicioState();
}

class _TelaInicioState extends State<TelaInicio> {
  @override
  void initState() {
    super.initState();
    // atualiza a lista ao abrir (a da última vez aparece na hora)
    WidgetsBinding.instance.addPostFrameCallback((_) => PCloud.i.atualizar());
    SharedPreferences.getInstance().then((sp) {
      final a = sp.getInt('inicio.aba') ?? 0;
      if (mounted && widget.aba == null && a != _aba) setState(() => _aba = a);
    });
  }

  String get _saudacao {
    final h = DateTime.now().hour;
    if (h < 5) return 'Boa madrugada';
    if (h < 12) return 'Bom dia';
    if (h < 18) return 'Boa tarde';
    return 'Boa noite';
  }

  late int _aba = widget.aba ?? 0; // 0 = pCloud, 1 = VK

  Widget _cabecalho(BuildContext context) => SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_saudacao, style: Txt.legenda.copyWith(fontSize: 14)),
                  const SizedBox(height: 2),
                  TextoDegrade('Minhas Aulas',
                      estilo: Txt.titulo,
                      degrade: Cor.claro ? LinearGradient(colors: [Cor.texto, Cor.violeta]) : const LinearGradient(colors: [Colors.white, Color(0xFFD9D2FF)])),
                ]),
              ),
              _BotaoRedondo(
                icone: Icons.search_rounded,
                aoTocar: _aba == 1
                    ? (Vk.i.conectado ? () => Navigator.of(context).push(rota(const TelaBuscaVk())) : null)
                    : (PCloud.i.arvore == null ? null : () => Navigator.of(context).push(rota(const TelaBusca()))),
              ),
              const SizedBox(width: 8),
              _BotaoRedondo(icone: Icons.public_rounded, aoTocar: () => Navigator.of(context).push(rota(const TelaNavegador()))),
              const SizedBox(width: 8),
              _BotaoRedondo(icone: Icons.settings_rounded, aoTocar: () => Navigator.of(context).push(rota(const TelaAjustes()))),
              const SizedBox(width: 12),
            ]),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _Abas(
                atual: _aba,
                aoMudar: (v) {
                  setState(() => _aba = v);
                  SharedPreferences.getInstance().then((sp) => sp.setInt('inicio.aba', v));
                  if (v == 1 && Vk.i.conectado && Vk.i.albuns.isEmpty) Vk.i.atualizar();
                },
              ),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_aba == 1) {
      return Scaffold(
        bottomNavigationBar: const MiniPlayer(),
        body: FundoAurora(child: PainelVk(cabecalho: _cabecalho(context))),
      );
    }
    return Scaffold(
      bottomNavigationBar: const MiniPlayer(),
      body: FundoAurora(
        child: ListenableBuilder(
          listenable: Listenable.merge([PCloud.i, Progresso.i]),
          builder: (context, _) {
            final pc = PCloud.i;
            final raiz = pc.arvore;
            final continuar = [
              for (final m in Progresso.i.continuar())
                if (m.id > 0 && pc.arquivo(m.id) != null) pc.arquivo(m.id)!,
            ];
            return RefreshIndicator(
              color: Cor.violeta,
              backgroundColor: Cor.cartao2,
              onRefresh: pc.atualizar,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                slivers: [
                  SliverToBoxAdapter(child: _cabecalho(context)),
                  if (pc.erro != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                        child: Cartao(
                          cor: Cor.erro.withValues(alpha: .10),
                          padding: const EdgeInsets.all(14),
                          aoTocar: pc.atualizar,
                          child: Row(children: [
                            Icon(Icons.cloud_off_rounded, color: Cor.erro, size: 20),
                            const SizedBox(width: 10),
                            Expanded(child: Text(pc.erro!, style: Txt.corpo.copyWith(fontSize: 13))),
                            Icon(Icons.refresh_rounded, color: Cor.texto2, size: 20),
                          ]),
                        ),
                      ),
                    ),
                  if (raiz == null)
                    const SliverFillRemaining(hasScrollBody: false, child: _Esqueleto())
                  else ...[
                    if (continuar.isNotEmpty) ...[
                      SliverToBoxAdapter(child: _Destaque(a: continuar.first)),
                      if (continuar.length > 1) ...[
                        const SliverToBoxAdapter(child: _Titulo('Continuar assistindo')),
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: 178,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: continuar.length - 1,
                              separatorBuilder: (_, __) => const SizedBox(width: 12),
                              itemBuilder: (context, i) => _CartaoContinuar(a: continuar[i + 1]),
                            ),
                          ),
                        ),
                      ],
                    ] else
                      SliverToBoxAdapter(child: _Boasvindas(raiz: raiz)),
                    if (raiz.pastas.isNotEmpty) ...[
                      SliverToBoxAdapter(child: _Titulo(raiz.midias.isEmpty ? 'Seus cursos' : 'Pastas', extra: '${raiz.pastas.length}')),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverGrid.builder(
                          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 260,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: .82,
                          ),
                          itemCount: raiz.pastas.length,
                          itemBuilder: (context, i) => _CartaoCurso(p: raiz.pastas[i]),
                        ),
                      ),
                    ],
                    if (raiz.midias.isNotEmpty) ...[
                      const SliverToBoxAdapter(child: _Titulo('Aulas soltas')),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        sliver: SliverList.builder(
                          itemCount: raiz.midias.length,
                          itemBuilder: (context, i) => ListenableBuilder(
                            listenable: Reprodutor.i,
                            builder: (context, _) => ItemAula(
                              a: raiz.midias[i],
                              numero: i + 1,
                              atual: Reprodutor.i.atual?.id == raiz.midias[i].id,
                              tocando: Reprodutor.i.tocando,
                              aoTocar: () => tocarAula(context, raiz.midias[i], raiz.midias),
                              aoSegurar: () => opcoesAula(context, raiz.midias[i]),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (raiz.totalMidias == 0) SliverToBoxAdapter(child: _Vazio(raiz: raiz)),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BotaoRedondo extends StatelessWidget {
  final IconData icone;
  final VoidCallback? aoTocar;
  const _BotaoRedondo({required this.icone, this.aoTocar});
  @override
  Widget build(BuildContext context) => Material(
        color: Cor.claro ? Cor.cartao : Colors.white.withValues(alpha: .07),
        shape: CircleBorder(side: BorderSide(color: Cor.borda)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: aoTocar,
          child: SizedBox(width: 44, height: 44, child: Icon(icone, color: Cor.texto, size: 22)),
        ),
      );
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

/// O grande cartão "continue de onde parou".
class _Destaque extends StatelessWidget {
  final Arquivo a;
  const _Destaque({required this.a});
  @override
  Widget build(BuildContext context) {
    final m = Progresso.i.de(a.id);
    final curso = nomeCurso(a);
    final fila = filaDe(a);
    final idx = fila.indexWhere((x) => x.id == a.id);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
      child: GestureDetector(
        onTap: () => tocarAula(context, a, fila),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: [BoxShadow(color: Cor.violeta.withValues(alpha: .28), blurRadius: 40, offset: const Offset(0, 18))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(fit: StackFit.expand, children: [
                Capa(arquivo: a, raio: 0, icone: false),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [const Color(0x00000000), const Color(0x66000000), Cor.claro ? const Color(0xEE07261B) : const Color(0xEE07070D)],
                      stops: [0, .45, 1],
                    ),
                  ),
                ),
                Positioned(
                  top: 14,
                  left: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: .45), borderRadius: BorderRadius.circular(100)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 7, height: 7, decoration: BoxDecoration(color: Cor.destaqueNoEscuro, shape: BoxShape.circle)),
                      const SizedBox(width: 6),
                      Text('CONTINUE DE ONDE PAROU', style: Txt.mini.copyWith(color: Colors.white, letterSpacing: 1)),
                    ]),
                  ),
                ),
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 16,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (curso.isNotEmpty)
                      Text(curso.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: Txt.mini.copyWith(color: Cor.destaqueNoEscuro, letterSpacing: 1.1)),
                    const SizedBox(height: 4),
                    Text(a.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.tituloM.copyWith(color: Colors.white)),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          BarraProgresso(valor: m?.fracao ?? 0, altura: 5),
                          const SizedBox(height: 7),
                          Text(
                            [
                              if (idx >= 0 && fila.length > 1) 'Aula ${idx + 1} de ${fila.length}',
                              if (m != null && m.dur > 0) 'faltam ${duracaoCurta(m.falta)}',
                            ].join('  ·  '),
                            style: Txt.legenda.copyWith(color: Colors.white70),
                          ),
                        ]),
                      ),
                      const SizedBox(width: 16),
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          gradient: Cor.degrade,
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: Cor.magenta.withValues(alpha: .5), blurRadius: 20)],
                        ),
                        child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 32),
                      ),
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _CartaoContinuar extends StatelessWidget {
  final Arquivo a;
  const _CartaoContinuar({required this.a});
  @override
  Widget build(BuildContext context) {
    final m = Progresso.i.de(a.id);
    final fila = filaDe(a);
    return SizedBox(
      width: 200,
      child: GestureDetector(
        onTap: () => tocarAula(context, a, fila),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(fit: StackFit.expand, children: [
              Capa(arquivo: a, raio: 16),
              Positioned(left: 0, right: 0, bottom: 0, child: BarraProgresso(valor: m?.fracao ?? 0, altura: 4, fundo: Colors.black45, cor: Cor.vermelho)),
              Center(
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: .45), shape: BoxShape.circle),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Text(a.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.corpoForte.copyWith(fontSize: 13)),
          if (m != null && m.dur > 0) Text('Faltam ${duracaoCurta(m.falta)}', style: Txt.legenda.copyWith(fontSize: 11.5)),
        ]),
      ),
    );
  }
}

class _CartaoCurso extends StatelessWidget {
  final Pasta p;
  const _CartaoCurso({required this.p});
  @override
  Widget build(BuildContext context) {
    final cores = Cor.capa(p.nome);
    final total = p.totalMidias;
    final vistas = Progresso.i.vistasEm(p);
    final frac = Progresso.i.fracaoPasta(p);
    final primeiro = p.todasMidias.isEmpty ? null : p.todasMidias.first;
    final letras = _iniciais(p.nome);
    return Material(
      color: Cor.cartao,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: Cor.borda)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(rota(TelaPasta(pastaId: p.id))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: cores)),
              ),
              if (primeiro != null && primeiro.video)
                Opacity(opacity: .35, child: Capa(arquivo: primeiro, raio: 0, icone: false)),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [cores[0].withValues(alpha: .15), cores[1].withValues(alpha: .55)],
                  ),
                ),
              ),
              Positioned(
                left: 12,
                top: 12,
                child: Text(letras, style: Txt.titulo.copyWith(color: Colors.white.withValues(alpha: .95), fontSize: 30)),
              ),
              Positioned(
                right: 10,
                bottom: 10,
                child: AnelProgresso(
                  valor: frac,
                  tam: 40,
                  centro: total > 0 && vistas == total ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : null,
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.nome, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.corpoForte.copyWith(fontSize: 13.5, height: 1.25)),
              const SizedBox(height: 4),
              Text(
                total == 0 ? 'Materiais' : (vistas > 0 ? '$vistas de $total aulas' : '$total ${total == 1 ? 'aula' : 'aulas'}'),
                style: Txt.legenda.copyWith(fontSize: 11.5),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Boasvindas extends StatelessWidget {
  final Pasta raiz;
  const _Boasvindas({required this.raiz});
  @override
  Widget build(BuildContext context) {
    final p = raiz.todasMidias;
    if (p.isEmpty) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
      child: Cartao(
        padding: const EdgeInsets.all(18),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(gradient: Cor.degradeCiano, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.auto_awesome_rounded, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${raiz.totalMidias} aulas prontas para assistir', style: Txt.corpoForte),
              const SizedBox(height: 2),
              Text('Escolha um curso abaixo. O app lembra onde você parou.', style: Txt.legenda),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Vazio extends StatelessWidget {
  final Pasta raiz;
  const _Vazio({required this.raiz});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 60, 24, 0),
        child: Column(children: [
          Icon(Icons.video_library_outlined, size: 54, color: Cor.texto3),
          const SizedBox(height: 14),
          Text('Nenhum vídeo em "${raiz.nome}"', style: Txt.corpoForte, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text('Escolha nos ajustes a pasta do pCloud onde estão as suas aulas.', style: Txt.legenda, textAlign: TextAlign.center),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(rota(const TelaEscolherPasta())),
            icon: const Icon(Icons.folder_open_rounded),
            label: const Text('Escolher a pasta das aulas'),
          ),
        ]),
      );
}

/// Enquanto carrega pela primeira vez.
class _Esqueleto extends StatefulWidget {
  const _Esqueleto();
  @override
  State<_Esqueleto> createState() => _EsqueletoState();
}

class _EsqueletoState extends State<_Esqueleto> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: .35, end: .8).animate(_c),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AspectRatio(aspectRatio: 16 / 10, child: _bloco(28)),
            const SizedBox(height: 28),
            SizedBox(width: 140, height: 18, child: _bloco(8)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: AspectRatio(aspectRatio: .82, child: _bloco(24))),
              const SizedBox(width: 12),
              Expanded(child: AspectRatio(aspectRatio: .82, child: _bloco(24))),
            ]),
          ]),
        ),
      );

  Widget _bloco(double r) => DecoratedBox(decoration: BoxDecoration(color: Cor.cartao2, borderRadius: BorderRadius.circular(r)));
}

// ═══════════════════════════ busca ═══════════════════════════

class TelaBusca extends StatefulWidget {
  const TelaBusca({super.key});
  @override
  State<TelaBusca> createState() => _TelaBuscaState();
}

class _TelaBuscaState extends State<TelaBusca> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final raiz = PCloud.i.arvore;
    final q = semAcento(_q.trim());
    final pastas = <Pasta>[];
    final aulas = <Arquivo>[];
    if (raiz != null && q.length >= 2) {
      void v(Pasta p) {
        for (final s in p.pastas) {
          if (semAcento(s.nome).contains(q)) pastas.add(s);
          v(s);
        }
      }

      v(raiz);
      aulas.addAll(raiz.todasMidias.where((a) => semAcento(a.nome).contains(q)));
    }
    return Scaffold(
      bottomNavigationBar: const MiniPlayer(),
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            autofocus: true,
            onChanged: (v) => setState(() => _q = v),
            decoration: const InputDecoration(
              hintText: 'Buscar aulas e cursos',
              prefixIcon: Icon(Icons.search_rounded),
              contentPadding: EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ),
      body: q.length < 2
          ? Center(child: Text('Digite pelo menos 2 letras.', style: Txt.legenda))
          : (pastas.isEmpty && aulas.isEmpty)
              ? Center(child: Text('Nada encontrado para "$_q".', style: Txt.legenda))
              : ListView(padding: const EdgeInsets.fromLTRB(10, 8, 10, 24), children: [
                  if (pastas.isNotEmpty) ...[
                    Padding(padding: EdgeInsets.fromLTRB(10, 8, 10, 10), child: Text('Pastas', style: Txt.secao)),
                    for (var i = 0; i < pastas.length; i++)
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: ItemPasta(p: pastas[i], numero: i + 1)),
                  ],
                  if (aulas.isNotEmpty) ...[
                    Padding(padding: EdgeInsets.fromLTRB(10, 8, 10, 8), child: Text('Aulas', style: Txt.secao)),
                    for (var i = 0; i < aulas.length; i++)
                      ItemAula(
                        a: aulas[i],
                        numero: i + 1,
                        aoTocar: () => tocarAula(context, aulas[i], PCloud.i.pasta(aulas[i].pasta)?.midias ?? [aulas[i]]),
                        aoSegurar: () => opcoesAula(context, aulas[i]),
                      ),
                  ],
                ]),
    );
  }
}

/// "Direito do Trabalho" → "DT" (ignora "de", "do", "e"...).
String _iniciais(String nome) {
  final ps = nome.trim().split(RegExp(r'[\s\-—–_]+')).where((w) => w.isNotEmpty && RegExp(r'^[A-Za-zÀ-ú0-9]').hasMatch(w)).toList();
  final fortes = ps.where((w) => w.length > 2).toList();
  final l = (fortes.isEmpty ? ps : fortes).take(2).map((w) => w.characters.first.toUpperCase()).join();
  return l.isEmpty ? '?' : l;
}

/// Seletor pCloud | VK.
class _Abas extends StatelessWidget {
  final int atual;
  final ValueChanged<int> aoMudar;
  const _Abas({required this.atual, required this.aoMudar});

  @override
  Widget build(BuildContext context) {
    Widget aba(int i, IconData icone, String texto) {
      final sel = i == atual;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => aoMudar(i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              gradient: sel ? Cor.degrade : null,
              borderRadius: BorderRadius.circular(100),
              boxShadow: sel ? [BoxShadow(color: Cor.violeta.withValues(alpha: .3), blurRadius: 14, offset: const Offset(0, 5))] : null,
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icone, size: 18, color: sel ? Colors.white : Cor.texto2),
              const SizedBox(width: 7),
              Text(texto, style: Txt.corpoForte.copyWith(fontSize: 13.5, color: sel ? Colors.white : Cor.texto2)),
            ]),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Cor.claro ? Cor.cartao : Colors.white.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: Cor.borda),
      ),
      child: Row(children: [
        aba(0, Icons.cloud_rounded, 'pCloud'),
        aba(1, Icons.smart_display_rounded, 'VK'),
      ]),
    );
  }
}
