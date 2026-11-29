// Dados de exemplo para os prints das telas (gerados no GitHub Actions).
import 'pcloud.dart';
import 'progresso.dart';
import 'reprodutor.dart';
import 'vk.dart';

var _id = 1000;

Arquivo _v(int pasta, String nome, int min, {int alt = 720}) => Arquivo(
      id: _id++,
      nome: nome,
      pasta: pasta,
      tipo: 'video/mp4',
      duracao: min * 60.0 + 17,
      largura: alt == 720 ? 1280 : 1920,
      altura: alt,
    );

Pasta montarExemplo() {
  _id = 1000;
  final lei = Pasta(id: 10, nome: 'Lei 14.133 Completa', pai: 1, pastas: [
    Pasta(id: 11, nome: 'Módulo 1 — Princípios e Agentes', pai: 10, arquivos: [
      _v(11, 'Aula 01 - Apresentação do curso.mp4', 12),
      _v(11, 'Aula 02 - Princípios da Lei 14.133.mp4', 38),
      _v(11, 'Aula 03 - Agente de contratação e comissão.mp4', 44),
      _v(11, 'Aula 04 - Segregação de funções.mp4', 29),
      const Arquivo(id: 1990, nome: 'Slides do módulo 1.pdf', pasta: 11, tipo: 'application/pdf'),
    ]),
    Pasta(id: 12, nome: 'Módulo 2 — Fase Preparatória', pai: 10, arquivos: [
      _v(12, 'Aula 05 - ETP e matriz de riscos.mp4', 52),
      _v(12, 'Aula 06 - Termo de referência.mp4', 47),
      _v(12, 'Aula 07 - Pesquisa de preços.mp4', 41),
      _v(12, 'Aula 08 - Orçamento sigiloso.mp4', 26),
      _v(12, 'Aula 09 - Edital e minuta de contrato.mp4', 58),
      _v(12, 'Aula 10 - Exercícios comentados.mp4', 63),
    ]),
    Pasta(id: 13, nome: 'Módulo 3 — Modalidades e Procedimentos', pai: 10, arquivos: [
      _v(13, 'Aula 11 - Pregão e concorrência.mp4', 49),
      _v(13, 'Aula 12 - Diálogo competitivo.mp4', 33),
      _v(13, 'Aula 13 - Dispensa e inexigibilidade.mp4', 55),
    ]),
  ]);
  final port = Pasta(id: 20, nome: 'Português para Concursos', pai: 1, arquivos: [
    for (var k = 1; k <= 14; k++) _v(20, 'Aula ${k.toString().padLeft(2, '0')} - ${_temas[k % _temas.length]}.mp4', 25 + (k * 7) % 30),
  ]);
  final proj = Pasta(id: 30, nome: 'Gestão de Projetos Ágeis', pai: 1, arquivos: [
    for (var k = 1; k <= 9; k++) _v(30, 'Aula $k - ${_ageis[k % _ageis.length]}.mp4', 18 + (k * 5) % 20, alt: 1080),
  ]);
  final dir = Pasta(id: 40, nome: 'Direito do Trabalho — TRT', pai: 1, arquivos: [
    for (var k = 1; k <= 22; k++) _v(40, 'Aula $k.mp4', 40 + (k * 3) % 25),
  ]);
  return Pasta(id: 1, nome: 'Cursos', pastas: [dir, proj, lei, port]..sort((a, b) => a.nome.compareTo(b.nome)));
}

const _temas = ['Crase', 'Concordância verbal', 'Regência', 'Pontuação', 'Colocação pronominal', 'Interpretação de texto', 'Orações subordinadas'];
const _ageis = ['Scrum na prática', 'Kanban', 'Product Backlog', 'Sprints', 'Métricas'];

/// Coloca os dados de exemplo no app (sem internet).
void usarExemplo() {
  final pc = PCloud.i
    ..demo = true
    ..email = 'julio@exemplo.com.br'
    ..host = 'api.pcloud.com'
    ..raizId = 1
    ..raizNome = 'Cursos'
    ..carregado = true;
  pc.usarArvore(montarExemplo());
  final agora = DateTime.now().millisecondsSinceEpoch;
  Marca m(int id, double f, int minAtras, {bool vista = false}) {
    final a = pc.arquivo(id)!;
    final d = (a.duracao * 1000).round();
    return Marca(id, pos: (d * f).round(), dur: d, vista: vista, quando: agora - minAtras * 60000);
  }

  final marcas = <int, Marca>{};
  // Lei 14.133: módulo 1 todo visto, módulo 2 pela metade
  for (var id = 1000; id <= 1003; id++) {
    marcas[id] = m(id, 1, 3000 - id, vista: true);
  }
  marcas[1004] = m(1004, 1, 900, vista: true);
  marcas[1005] = m(1005, 1, 800, vista: true);
  marcas[1006] = m(1006, .42, 15);
  // Português e Projetos começados
  marcas[1013] = m(1013, 1, 4000, vista: true);
  marcas[1014] = m(1014, .67, 300);
  final projeto = pc.pasta(30)!.midias;
  marcas[projeto[0].id] = m(projeto[0].id, 1, 5000, vista: true);
  marcas[projeto[1].id] = m(projeto[1].id, .25, 1500);
  Progresso.i.usarExemplos(marcas);
}

/// Deixa o player "tocando" uma aula de exemplo.
void tocarExemplo({bool tocando = false}) {
  final pc = PCloud.i;
  final a = pc.arquivo(1006)!;
  final r = Reprodutor.i
    ..atual = a
    ..fila = pc.pasta(12)!.midias
    ..escolha = 'auto'
    ..tocandoEm = 'original'
    ..velocidade = 1.25
    ..demoDur = a.duracaoD
    ..demoPos = Duration(milliseconds: (a.duracao * 1000 * .42).round())
    ..demoTocando = tocando;
  r.redesenhar();
}

/// VK de exemplo.
void usarExemploVk() {
  final vk = Vk.i
    ..token = 'demo'
    ..nome = 'Júlio Motta'
    ..usuario = 1;
  const albuns = [
    AlbumVk(dono: 1, id: 0, titulo: 'Todos os meus vídeos', total: 1840),
    AlbumVk(dono: 1, id: 11, titulo: 'Direito Administrativo — Estratégia', total: 96),
    AlbumVk(dono: 1, id: 12, titulo: 'Direito Constitucional', total: 132),
    AlbumVk(dono: 1, id: 13, titulo: 'Português — Gramática completa', total: 74),
    AlbumVk(dono: 1, id: 14, titulo: 'Raciocínio Lógico', total: 58),
    AlbumVk(dono: 1, id: 15, titulo: 'Licitações e Contratos', total: 41),
  ];
  vk.albuns = [...albuns];
  vk.comunidades = const [
    ComunidadeVk(101, 'Concursos Públicos — Aulas', null),
    ComunidadeVk(102, 'Direito para Concursos', null),
    ComunidadeVk(103, 'Cursinho TRT', null),
  ];
  final al = albuns[1];
  final l = [
    for (var k = 1; k <= 24; k++)
      Arquivo(
        id: Arquivo.idVk(1, 500 + k),
        nome: '${k.toString().padLeft(2, '0')} - ${_admTemas[k % _admTemas.length]}',
        pasta: 0,
        duracao: (20 + (k * 7) % 25) * 60.0,
        fonte: 'vk',
        vkDono: 1,
        vkId: 500 + k,
        grupo: al.titulo,
        grupoChave: al.chave,
        alturas: const [1080, 720, 480, 360, 240, 144],
        altura: 1080,
        linkExterno: k == 7 ? 'https://youtube.com/' : null,
      ),
  ];
  vk.guardarLista(al, l);
  final agora = DateTime.now().millisecondsSinceEpoch;
  final marcas = <int, Marca>{};
  for (var k = 0; k < 9; k++) {
    final d = (l[k].duracao * 1000).round();
    marcas[l[k].id] = Marca(l[k].id, pos: d, dur: d, vista: true, quando: agora - (3000 - k) * 60000);
  }
  final d9 = (l[9].duracao * 1000).round();
  marcas[l[9].id] = Marca(l[9].id, pos: (d9 * .35).round(), dur: d9, quando: agora - 60000);
  for (final a in [l[9]]) {
    vk.lembrar(a);
  }
  Progresso.i.usarExemplos({...Progresso.i.todas, ...marcas});
}

const _admTemas = ['Princípios', 'Organização administrativa', 'Atos administrativos', 'Poderes', 'Agentes públicos', 'Responsabilidade civil', 'Improbidade'];
