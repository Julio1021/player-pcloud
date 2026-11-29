// Uma pasta (curso ou módulo): capa, progresso, subpastas, aulas e materiais.
import 'package:flutter/material.dart';

import '../biblioteca.dart';
import '../nativo.dart';
import '../pcloud.dart';
import '../progresso.dart';
import '../reprodutor.dart';
import '../tema.dart';
import '../util.dart';
import '../widgets/comum.dart';
import '../widgets/mini_player.dart';
import 'player.dart';

class TelaPasta extends StatefulWidget {
  final int pastaId;
  const TelaPasta({super.key, required this.pastaId});
  @override
  State<TelaPasta> createState() => _TelaPastaState();
}

class _TelaPastaState extends State<TelaPasta> {
  String _busca = '';
  bool _buscando = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([PCloud.i, Progresso.i]),
      builder: (context, _) {
        final p = PCloud.i.pasta(widget.pastaId);
        if (p == null) {
          return Scaffold(appBar: AppBar(), body: Center(child: Text('Esta pasta não existe mais.', style: Txt.corpo)));
        }
        final cores = Cor.capa(p.nome);
        final total = p.totalMidias;
        final vistas = Progresso.i.vistasEm(p);
        final frac = Progresso.i.fracaoPasta(p);
        final proxima = Progresso.i.proximaEm(p);
        final dur = p.duracaoTotal;
        final midias = p.midias;
        final q = semAcento(_busca.trim());
        final achados = q.isEmpty ? const <Arquivo>[] : p.todasMidias.where((a) => semAcento(a.nome).contains(q)).toList();

        return Scaffold(
          bottomNavigationBar: const MiniPlayer(),
          body: CustomScrollView(slivers: [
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
                      case 'vista':
                        Progresso.i.marcarPasta(p, true);
                      case 'zerar':
                        Progresso.i.marcarPasta(p, false);
                      case 'raiz':
                        PCloud.i.definirRaiz(p.id, p.nome);
                        Navigator.of(context).popUntil((r) => r.isFirst);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'vista', child: Text('Marcar tudo como assistido')),
                    const PopupMenuItem(value: 'zerar', child: Text('Zerar o progresso')),
                    if (p.id != PCloud.i.raizId) const PopupMenuItem(value: 'raiz', child: Text('Usar como pasta das aulas')),
                  ],
                ),
              ],
              title: _TituloEncolhido(p.nome),
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                background: Stack(fit: StackFit.expand, children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [cores[0], cores[1]]),
                    ),
                  ),
                  // desenho de fundo
                  Positioned(
                    right: -30,
                    top: 20,
                    child: Icon(Icons.play_circle_rounded, size: 220, color: Colors.white.withValues(alpha: .10)),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [const Color(0x33000000), Cor.fundo.withValues(alpha: 0), Cor.fundo],
                        stops: [0, .45, 1],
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
                          Text(p.nome, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.titulo),
                          const SizedBox(height: 8),
                          Wrap(spacing: 6, runSpacing: 6, children: [
                            Selo('$total ${total == 1 ? 'aula' : 'aulas'}', icone: Icons.play_lesson_rounded, cor: Cor.texto, fundo: Cor.claro ? Colors.white.withValues(alpha: .75) : Colors.black26),
                            if (dur > Duration.zero) Selo(duracaoCurta(dur), icone: Icons.schedule_rounded, cor: Cor.texto, fundo: Cor.claro ? Colors.white.withValues(alpha: .75) : Colors.black26),
                            if (vistas > 0) Selo('$vistas vistas', icone: Icons.check_rounded, cor: Cor.texto, fundo: Cor.claro ? Colors.white.withValues(alpha: .75) : Colors.black26),
                          ]),
                        ]),
                      ),
                      const SizedBox(width: 12),
                      AnelProgresso(valor: frac, tam: 58),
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
                    decoration: const InputDecoration(hintText: 'Buscar nesta pasta', prefixIcon: Icon(Icons.search_rounded)),
                  ),
                ),
              ),
            if (q.isNotEmpty)
              ..._lista(context, achados, titulo: '${achados.length} encontradas', fila: achados)
            else ...[
              if (proxima != null && total > 0)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: BotaoDegrade(
                      texto: vistas == 0 && Progresso.i.fracao(proxima.id) == 0 ? 'Começar o curso' : 'Continuar: ${proxima.titulo}',
                      icone: Icons.play_arrow_rounded,
                      aoTocar: () {
                        final fila = PCloud.i.pasta(proxima.pasta)?.midias ?? [proxima];
                        tocarAula(context, proxima, fila);
                      },
                    ),
                  ),
                ),
              if (p.pastas.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                    child: Text(midias.isEmpty ? 'Módulos' : 'Pastas', style: Txt.secao),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.builder(
                    itemCount: p.pastas.length,
                    itemBuilder: (context, i) => ItemPasta(p: p.pastas[i], numero: i + 1),
                  ),
                ),
              ],
              if (p.materiais.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 10), child: Text('Materiais', style: Txt.secao)),
                      for (final m in p.materiais) _LinhaMaterial(m: m),
                    ]),
                  ),
                ),
              if (midias.isNotEmpty) ..._lista(context, midias, titulo: 'Aulas', fila: midias),
              if (total == 0 && p.materiais.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text('Nenhum vídeo nesta pasta.', style: Txt.legenda)),
                ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ]),
        );
      },
    );
  }

  List<Widget> _lista(BuildContext context, List<Arquivo> l, {required String titulo, required List<Arquivo> fila}) => [
        SliverToBoxAdapter(
          child: Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 8), child: Text(titulo, style: Txt.secao)),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          sliver: ListenableBuilder(
            listenable: Reprodutor.i,
            builder: (context, _) => SliverList.builder(
              itemCount: l.length,
              itemBuilder: (context, i) {
                final a = l[i];
                return ItemAula(
                  a: a,
                  numero: i + 1,
                  atual: Reprodutor.i.atual?.id == a.id,
                  tocando: Reprodutor.i.tocando,
                  aoTocar: () => tocarAula(context, a, fila),
                  aoSegurar: () => opcoesAula(context, a),
                );
              },
            ),
          ),
        ),
      ];
}

/// Nome da pasta na barra de cima, só quando a capa já encolheu.
class _TituloEncolhido extends StatelessWidget {
  final String texto;
  const _TituloEncolhido(this.texto);
  @override
  Widget build(BuildContext context) {
    final s = context.dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    final encolhido = s == null || s.currentExtent <= s.minExtent + 24;
    return AnimatedOpacity(
      opacity: encolhido ? 1 : 0,
      duration: const Duration(milliseconds: 160),
      child: Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: Txt.corpoForte.copyWith(fontSize: 16)),
    );
  }
}

/// Um cartão de pasta/módulo, com progresso.
class ItemPasta extends StatelessWidget {
  final Pasta p;
  final int numero;
  const ItemPasta({super.key, required this.p, required this.numero});

  @override
  Widget build(BuildContext context) {
    final cores = Cor.capa(p.nome);
    final total = p.totalMidias;
    final vistas = Progresso.i.vistasEm(p);
    final frac = Progresso.i.fracaoPasta(p);
    final completo = total > 0 && vistas == total;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Cartao(
        padding: const EdgeInsets.all(12),
        aoTocar: () => Navigator.of(context).push(rota(TelaPasta(pastaId: p.id))),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: cores, begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [BoxShadow(color: cores[0].withValues(alpha: .35), blurRadius: 14, offset: const Offset(0, 6))],
            ),
            child: Center(
              child: completo
                  ? const Icon(Icons.check_rounded, color: Colors.white, size: 26)
                  : Text(numero.toString().padLeft(2, '0'), style: Txt.tituloM.copyWith(color: Colors.white, fontSize: 18)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.nome, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.corpoForte),
              const SizedBox(height: 6),
              Row(children: [
                Text(
                  total == 0 ? 'Materiais' : '$vistas de $total ${total == 1 ? 'aula' : 'aulas'}',
                  style: Txt.legenda.copyWith(fontSize: 12, color: completo ? Cor.verde : Cor.texto2),
                ),
                if (p.duracaoTotal > Duration.zero) Text('  ·  ${duracaoCurta(p.duracaoTotal)}', style: Txt.legenda.copyWith(fontSize: 12)),
              ]),
              if (total > 0) ...[
                const SizedBox(height: 8),
                BarraProgresso(valor: frac, altura: 4),
              ],
            ]),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, color: Cor.texto3),
        ]),
      ),
    );
  }
}

class _LinhaMaterial extends StatelessWidget {
  final Arquivo m;
  const _LinhaMaterial({required this.m});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Cartao(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          raio: 16,
          aoTocar: () async {
            try {
              await Nativo.abrir(await PCloud.i.linkMaterial(m));
            } catch (e) {
              if (context.mounted) avisar(context, '$e');
            }
          },
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: Cor.ambar.withValues(alpha: .14), borderRadius: BorderRadius.circular(10)),
              child: Icon(m.ext == 'pdf' ? Icons.picture_as_pdf_rounded : Icons.description_rounded, color: Cor.ambar, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(m.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.corpo)),
            Icon(Icons.open_in_new_rounded, color: Cor.texto3, size: 18),
          ]),
        ),
      );
}

/// Segurar numa aula: marcar como vista ou recomeçar.
Future<void> opcoesAula(BuildContext context, Arquivo a) => abrirPainel(context: context, builder: (ctx) {
        final vista = Progresso.i.vista(a.id);
        final m = Progresso.i.de(a.id);
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 10), child: Text(a.titulo, style: Txt.tituloM, maxLines: 2)),
            ListTile(
              leading: Icon(vista ? Icons.remove_done_rounded : Icons.check_circle_outline_rounded, color: Cor.texto2),
              title: Text(vista ? 'Marcar como não assistida' : 'Marcar como assistida', style: Txt.corpoForte),
              onTap: () {
                Progresso.i.marcarVista(a.id, !vista);
                Navigator.of(ctx).pop();
              },
            ),
            if (m != null && m.pos > 0 && !vista)
              ListTile(
                leading: Icon(Icons.replay_rounded, color: Cor.texto2),
                title: Text('Assistir do começo', style: Txt.corpoForte),
                onTap: () {
                  Navigator.of(ctx).pop();
                  final fila = filaDe(a);
                  Reprodutor.i.abrir(a, fila, inicio: Duration.zero);
                  Navigator.of(context).push(rota(const TelaPlayer()));
                },
              ),
          ]),
        );
      },
    );
