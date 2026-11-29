// Conexão com o pCloud: login, lista das pastas, links de reprodução e miniaturas.
//
// Dois jeitos de entrar:
//  • pelo site do pCloud (OAuth) — funciona com verificação em duas etapas;
//  • com e-mail e senha (login por "digest": a senha não trafega em texto e
//    não fica guardada; o pCloud devolve uma chave que fica só no aparelho).
// A região da conta (EUA ou Europa) é descoberta sozinha.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'util.dart';

/// App cadastrado no pCloud (docs.pcloud.com > My Apps), com acesso a todas as pastas.
const pcloudClientId = String.fromEnvironment('PCLOUD_CLIENT_ID', defaultValue: 'raVzkVA4chb');

/// Endereço de retorno cadastrado nesse app (Redirect URI).
const pcloudRetorno = 'pace-pcloud://oauth';

class PCloudErro implements Exception {
  final int codigo;
  final String msg;
  const PCloudErro(this.codigo, this.msg);
  @override
  String toString() => msg;
}

const _extVideo = {'mp4', 'm4v', 'mkv', 'mov', 'webm', 'avi', '3gp', 'ts', 'mts', 'm2ts', 'flv', 'wmv', 'mpg', 'mpeg', 'ogv'};
const _extAudio = {'mp3', 'm4a', 'aac', 'ogg', 'oga', 'opus', 'wav', 'flac', 'wma'};
const _extDoc = {'pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'txt', 'zip', 'rar', 'epub'};

/// Um arquivo da conta.
class Arquivo {
  final int id, pasta, tamanho;
  final String nome, tipo, modificado;
  final double duracao; // segundos (0 = desconhecida)
  final int largura, altura;
  final String codec; // codec de vídeo
  final String audioCodec; // codec de áudio (ex.: aac, mp3, ac3)

  /// Áudio que o player do Android costuma NÃO decodificar (então sai mudo).
  /// Nesses casos é melhor usar a versão convertida do pCloud, que vem em AAC.
  static const _audioRuim = {'ac3', 'ac-3', 'eac3', 'e-ac-3', 'eac-3', 'dts', 'dca', 'dtshd', 'truehd', 'mlp', 'wmav1', 'wmav2', 'wmapro', 'wma', 'cook', 'ralf', 'sipr', 'atrac3', 'pcm_s16be', 'pcm_s24be'};
  bool get audioIncompativel => _audioRuim.contains(audioCodec.toLowerCase().trim());

  // ── vídeos do VK ──
  /// 'pc' (pCloud) ou 'vk'.
  final String fonte;
  final int vkDono, vkId;
  final String? vkChave, capaUrl, linkExterno;

  /// Álbum/comunidade de onde veio (para mostrar e para a fila).
  final String grupo;
  final String grupoChave;

  /// Qualidades que o VK oferece (alturas, da maior para a menor).
  final List<int> alturas;

  bool get doVk => fonte == 'vk';

  /// Vídeo que o VK só mostra no site de outra plataforma (YouTube etc.).
  bool get externo => linkExterno != null;

  const Arquivo({
    required this.id,
    required this.nome,
    required this.pasta,
    this.tamanho = 0,
    this.tipo = '',
    this.modificado = '',
    this.duracao = 0,
    this.largura = 0,
    this.altura = 0,
    this.codec = '',
    this.audioCodec = '',
    this.fonte = 'pc',
    this.vkDono = 0,
    this.vkId = 0,
    this.vkChave,
    this.capaUrl,
    this.linkExterno,
    this.grupo = '',
    this.grupoChave = '',
    this.alturas = const [],
  });

  /// Número único para um vídeo do VK (negativo, para não colidir com os do pCloud).
  static int idVk(int dono, int id) {
    var h = 0xcbf29ce484222325;
    for (final c in '$dono:$id'.codeUnits) {
      h ^= c;
      h = (h * 0x100000001b3) & 0x1FFFFFFFFFFFFF;
    }
    return -(h + 1);
  }

  static double _num(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

  factory Arquivo.de(Map m) => Arquivo(
        id: (m['fileid'] as num).toInt(),
        nome: '${m['name']}',
        pasta: (m['parentfolderid'] as num? ?? 0).toInt(),
        tamanho: (m['size'] as num? ?? 0).toInt(),
        tipo: '${m['contenttype'] ?? ''}',
        modificado: '${m['modified'] ?? ''}',
        duracao: _num(m['duration']),
        largura: _num(m['width']).toInt(),
        altura: _num(m['height']).toInt(),
        codec: '${m['videocodec'] ?? ''}',
        audioCodec: '${m['audiocodec'] ?? ''}',
      );

  factory Arquivo.json(Map m) => Arquivo(
        id: (m['i'] as num).toInt(),
        nome: '${m['n']}',
        pasta: (m['p'] as num).toInt(),
        tamanho: (m['s'] as num? ?? 0).toInt(),
        tipo: '${m['t'] ?? ''}',
        modificado: '${m['m'] ?? ''}',
        duracao: (m['d'] as num? ?? 0).toDouble(),
        largura: (m['w'] as num? ?? 0).toInt(),
        altura: (m['h'] as num? ?? 0).toInt(),
        codec: '${m['c'] ?? ''}',
        audioCodec: '${m['ac'] ?? ''}',
        fonte: '${m['f'] ?? 'pc'}',
        vkDono: (m['vo'] as num? ?? 0).toInt(),
        vkId: (m['vi'] as num? ?? 0).toInt(),
        vkChave: m['vk'] as String?,
        capaUrl: m['cu'] as String?,
        linkExterno: m['le'] as String?,
        grupo: '${m['g'] ?? ''}',
        grupoChave: '${m['gk'] ?? ''}',
        alturas: [for (final x in (m['al'] as List? ?? const [])) (x as num).toInt()],
      );

  Map<String, dynamic> get json => {
        'i': id,
        'n': nome,
        'p': pasta,
        's': tamanho,
        if (tipo.isNotEmpty) 't': tipo,
        if (modificado.isNotEmpty) 'm': modificado,
        if (duracao > 0) 'd': duracao,
        if (largura > 0) 'w': largura,
        if (altura > 0) 'h': altura,
        if (codec.isNotEmpty) 'c': codec,
        if (audioCodec.isNotEmpty) 'ac': audioCodec,
        if (fonte != 'pc') 'f': fonte,
        if (vkDono != 0) 'vo': vkDono,
        if (vkId != 0) 'vi': vkId,
        if (vkChave != null) 'vk': vkChave,
        if (capaUrl != null) 'cu': capaUrl,
        if (linkExterno != null) 'le': linkExterno,
        if (grupo.isNotEmpty) 'g': grupo,
        if (grupoChave.isNotEmpty) 'gk': grupoChave,
        if (alturas.isNotEmpty) 'al': alturas,
      };

  String get ext {
    final i = nome.lastIndexOf('.');
    return i < 0 ? '' : nome.substring(i + 1).toLowerCase();
  }

  bool get video => doVk || tipo.startsWith('video/') || _extVideo.contains(ext);
  bool get audio => !video && (tipo.startsWith('audio/') || _extAudio.contains(ext));
  bool get midia => video || audio;
  bool get material => !midia && (_extDoc.contains(ext) || tipo.contains('pdf'));

  /// Nome sem a extensão, para mostrar.
  String get titulo {
    if (doVk) return nome;
    final i = nome.lastIndexOf('.');
    return i <= 0 ? nome : nome.substring(0, i);
  }

  Duration get duracaoD => Duration(milliseconds: (duracao * 1000).round());

  /// Proporção do vídeo (16:9 quando não se sabe).
  double get proporcao => largura > 0 && altura > 0 ? largura / altura : 16 / 9;
}

/// Uma pasta, com tudo o que tem dentro.
class Pasta {
  final int id, pai;
  final String nome;
  final List<Pasta> pastas;
  final List<Arquivo> arquivos;
  Pasta({required this.id, required this.nome, this.pai = 0, List<Pasta>? pastas, List<Arquivo>? arquivos})
      : pastas = pastas ?? [],
        arquivos = arquivos ?? [];

  List<Arquivo> get midias => arquivos.where((a) => a.midia).toList();
  List<Arquivo> get materiais => arquivos.where((a) => a.material).toList();

  /// Todas as mídias desta pasta e das de dentro, em ordem.
  List<Arquivo> get todasMidias => [...midias, for (final p in pastas) ...p.todasMidias];

  int get totalMidias => midias.length + pastas.fold(0, (s, p) => s + p.totalMidias);

  Duration get duracaoTotal => todasMidias.fold(Duration.zero, (s, a) => s + a.duracaoD);

  Map<String, dynamic> get json => {
        'i': id,
        'n': nome,
        'p': pai,
        if (pastas.isNotEmpty) 'f': [for (final p in pastas) p.json],
        if (arquivos.isNotEmpty) 'a': [for (final a in arquivos) a.json],
      };

  factory Pasta.json(Map m) => Pasta(
        id: (m['i'] as num).toInt(),
        nome: '${m['n']}',
        pai: (m['p'] as num? ?? 0).toInt(),
        pastas: [for (final p in (m['f'] as List? ?? const [])) Pasta.json(p as Map)],
        arquivos: [for (final a in (m['a'] as List? ?? const [])) Arquivo.json(a as Map)],
      );

  /// Monta a árvore a partir do "listfolder" do pCloud (só o que interessa:
  /// mídias, materiais e pastas que tenham alguma coisa).
  factory Pasta.de(Map m, {int pai = 0}) {
    final id = (m['folderid'] as num? ?? 0).toInt();
    final p = Pasta(id: id, nome: id == 0 ? 'Meu pCloud' : '${m['name']}', pai: pai);
    for (final x in (m['contents'] as List? ?? const [])) {
      final c = x as Map;
      if (c['isfolder'] == true) {
        final sub = Pasta.de(c, pai: id);
        if (sub.totalMidias > 0 || sub.materiais.isNotEmpty || sub.pastas.isNotEmpty) p.pastas.add(sub);
      } else {
        final a = Arquivo.de(c);
        if (a.midia || a.material) p.arquivos.add(a);
      }
    }
    p.pastas.sort((a, b) => comparaNatural(a.nome, b.nome));
    p.arquivos.sort((a, b) => comparaNatural(a.nome, b.nome));
    return p;
  }
}

/// Um link pronto para tocar (expira depois de algumas horas).
class Link {
  final Uri url;
  final bool hls;
  final DateTime criado;
  Link(this.url, {this.hls = false}) : criado = DateTime.now();
  bool get velho => DateTime.now().difference(criado) > const Duration(hours: 3);
}

class PCloud extends ChangeNotifier {
  PCloud._();
  static final PCloud i = PCloud._();

  String? host, chave, email;

  /// 'access_token' (login pelo site) ou 'auth' (login com senha).
  String tipoChave = 'access_token';

  /// Pasta escolhida como "pasta das aulas" (0 = a conta inteira).
  int raizId = 0;
  String raizNome = 'Meu pCloud';

  Pasta? arvore;
  final Map<int, Pasta> _pastas = {};
  final Map<int, Arquivo> _arquivos = {};

  bool carregado = false, atualizando = false;
  String? erro;
  DateTime? atualizadoEm;

  /// Dados de exemplo (prints e testes), sem internet.
  bool demo = false;

  bool get conectado => demo || chave != null;

  Pasta? pasta(int id) => _pastas[id];
  Arquivo? arquivo(int id) => _arquivos[id];

  /// Caminho da pasta até a raiz das aulas ("Curso › Módulo 2").
  List<Pasta> caminho(int pastaId) {
    final r = <Pasta>[];
    var p = _pastas[pastaId];
    while (p != null) {
      r.insert(0, p);
      if (p.id == raizId) break;
      p = _pastas[p.pai];
    }
    return r;
  }

  /// O curso (pasta de primeiro nível dentro da pasta das aulas) de um arquivo.
  Pasta? cursoDe(Arquivo a) {
    final c = caminho(a.pasta);
    if (c.length >= 2) return c[1];
    return c.isEmpty ? null : c.first;
  }

  void _indexar() {
    _pastas.clear();
    _arquivos.clear();
    void v(Pasta p) {
      _pastas[p.id] = p;
      for (final a in p.arquivos) {
        _arquivos[a.id] = a;
      }
      p.pastas.forEach(v);
    }

    final a = arvore;
    if (a != null) v(a);
  }

  void usarArvore(Pasta p) {
    arvore = p;
    _indexar();
    notifyListeners();
  }

  Future<void> carregar() async {
    if (carregado) return;
    final sp = await SharedPreferences.getInstance();
    host = sp.getString('pc.host');
    chave = sp.getString('pc.chave');
    tipoChave = sp.getString('pc.tipo') ?? 'access_token';
    email = sp.getString('pc.email');
    raizId = sp.getInt('pc.raiz') ?? 0;
    raizNome = sp.getString('pc.raizNome') ?? 'Meu pCloud';
    try {
      final s = sp.getString('pc.arvore');
      if (s != null) {
        arvore = Pasta.json(jsonDecode(s) as Map);
        _indexar();
      }
      final t = sp.getInt('pc.atualizado');
      if (t != null) atualizadoEm = DateTime.fromMillisecondsSinceEpoch(t);
    } catch (_) {}
    carregado = true;
    notifyListeners();
  }

  // ─────────────────────────── chamadas ───────────────────────────

  final _web = http.Client();

  Future<Map<String, dynamic>> _chamar(String metodo, Map<String, String> p,
      {String? noHost, bool semChave = false, bool post = false, bool deslogar = false}) async {
    final h = noHost ?? host ?? 'api.pcloud.com';
    final q = {...p};
    if (!semChave) {
      if (chave == null) throw PCloudErro(1000, traduzir(1000, ''));
      q[tipoChave] = chave!;
    }
    final Map<String, dynamic> m;
    try {
      final r = post
          ? await _web.post(Uri.https(h, '/$metodo'), body: q).timeout(const Duration(seconds: 45))
          : await _web.get(Uri.https(h, '/$metodo', q)).timeout(const Duration(seconds: 45));
      m = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } on TimeoutException {
      throw const PCloudErro(-1, 'O pCloud demorou para responder. Tente de novo.');
    } on SocketException {
      throw const PCloudErro(-1, 'Sem conexão com a internet.');
    } on http.ClientException {
      throw const PCloudErro(-1, 'Sem conexão com a internet.');
    } on FormatException {
      throw const PCloudErro(-1, 'Resposta inesperada do pCloud. Tente de novo.');
    }
    final res = (m['result'] as num? ?? 0).toInt();
    if (res != 0) {
      // só a lista das pastas decide que a chave não vale mais (falha em vídeo convertido não desconecta)
      if (deslogar && !semChave && (res == 1000 || res == 2094 || res == 2095)) {
        await sair(manterArvore: true);
      }
      ultimaResposta = m;
      throw PCloudErro(res, traduzir(res, '${m['error'] ?? 'Erro do pCloud'}'));
    }
    return m;
  }

  /// Última resposta de erro do pCloud (para o login em duas etapas).
  Map<String, dynamic>? ultimaResposta;

  static String traduzir(int c, String original) => '${_texto(c, original)} [código $c]';

  static String _texto(int c, String original) => switch (c) {
        1000 => 'O pCloud pediu login ("$original")',
        2094 || 2095 => 'A conexão com o pCloud não vale mais. Entre de novo.',
        2000 => 'E-mail ou senha incorretos.',
        2297 || 2064 => 'Digite o código da verificação em duas etapas.',
        1022 => 'Senha certa! Agora digite o código de verificação (do app autenticador, SMS ou do e-mail que o pCloud mandou).',
        2012 => 'Código inválido ou vencido. Confira e tente de novo.',
        2003 => 'Sem permissão para abrir este arquivo.',
        2005 || 2009 => 'Esse arquivo ou pasta não existe mais no pCloud.',
        2044 => 'Esse arquivo não é um vídeo.',
        4000 => 'Muitas tentativas de entrar. Espere alguns minutos e tente de novo.',
        5002 => 'O pCloud está instável agora. Tente de novo em instantes.',
        _ => original,
      };

  // ─────────────────────────── login ───────────────────────────

  /// Página do pCloud onde a pessoa entra e toca em "Permitir".
  static Uri get urlLogin => Uri.https('my.pcloud.com', '/oauth2/authorize', {
        'client_id': pcloudClientId,
        'response_type': 'token',
        'redirect_uri': pcloudRetorno,
      });

  /// Lê o retorno do site: "pace-pcloud://oauth#access_token=...&hostname=...".
  Future<void> entrarRetorno(String link) async {
    final i = link.indexOf('#');
    final q = i >= 0 ? link.substring(i + 1) : (Uri.tryParse(link)?.query ?? '');
    final p = Uri.splitQueryString(q);
    if (p['error'] != null) throw PCloudErro(-3, 'O pCloud recusou o acesso (${p['error']}).');
    final t = p['access_token'];
    if (t == null || t.isEmpty) throw const PCloudErro(-3, 'O pCloud não devolveu o acesso. Tente de novo.');
    var h = p['hostname'];
    if (h == null || !h.endsWith('pcloud.com')) h = p['locationid'] == '2' ? 'eapi.pcloud.com' : 'api.pcloud.com';
    // confere em qual servidor a chave vale
    String? valido, mail;
    for (final x in [h, h == 'api.pcloud.com' ? 'eapi.pcloud.com' : 'api.pcloud.com']) {
      try {
        final r = await _chamar('userinfo', {'access_token': t}, noHost: x, semChave: true);
        valido = x;
        mail = r['email'] as String?;
        break;
      } catch (_) {}
    }
    await _guardarLogin(valido ?? h, t, 'access_token', mail);
  }

  /// Usa a chave de sessão do site do pCloud (login feito na janela do site, dentro do app).
  Future<void> entrarComChaveDoSite(String chaveSite, {String? host}) async {
    final hosts = [
      if (host != null && host.endsWith('pcloud.com') && host.contains('api')) host,
      'api.pcloud.com',
      'eapi.pcloud.com',
    ];
    PCloudErro? ultimo;
    for (final h in hosts.toSet()) {
      try {
        final r = await _chamar('userinfo', {'auth': chaveSite}, noHost: h, semChave: true);
        await _guardarLogin(h, chaveSite, 'auth', r['email'] as String?);
        return;
      } on PCloudErro catch (e) {
        ultimo = e;
        if (e.codigo == -1) rethrow;
      }
    }
    throw ultimo ?? const PCloudErro(-7, 'Não consegui usar o login do site.');
  }

  /// Entra com e-mail e senha. Tenta EUA e Europa e, em cada um, o login por "digest"
  /// (a senha não trafega) e, se o pCloud não aceitar, a senha direta (por conexão segura).
  Future<void> entrarSenha(String mail, String senha) async {
    final usuario = mail.trim().toLowerCase();
    final erros = <String>[];
    PCloudErro? util;
    const extras = {
      'getauth': '1',
      'authexpire': '31536000',
      'authinactiveexpire': '15552000',
      'device': 'Minhas Aulas (Android)',
    };
    for (final h in const ['api.pcloud.com', 'eapi.pcloud.com']) {
      final regiao = h.startsWith('e') ? 'Europa' : 'EUA';
      final tentativas = <(String, Future<Map<String, dynamic>> Function())>[
        (
          'digest',
          () async {
            final d = await _chamar('getdigest', const {}, noHost: h, semChave: true);
            final digest = '${d['digest']}';
            final hu = sha1.convert(utf8.encode(usuario)).toString();
            final pd = sha1.convert(utf8.encode('$senha$hu$digest')).toString();
            return _chamar('userinfo', {...extras, 'username': usuario, 'digest': digest, 'passworddigest': pd}, noHost: h, semChave: true);
          }
        ),
        ('senha', () => _chamar('userinfo', {...extras, 'username': usuario, 'password': senha}, noHost: h, semChave: true, post: true)),
        ('senha-url', () => _chamar('userinfo', {...extras, 'username': usuario, 'password': senha}, noHost: h, semChave: true)),
      ];
      for (final (nome, t) in tentativas) {
        try {
          final r = await t();
          final auth = r['auth'];
          if (auth == null || '$auth'.isEmpty) {
            erros.add('$regiao/$nome: sem chave');
            continue;
          }
          await _guardarLogin(h, '$auth', 'auth', (r['email'] as String?) ?? usuario);
          return;
        } on PCloudErro catch (e) {
          erros.add('$regiao/$nome: ${e.codigo}');
          if (e.codigo == 1022 && nome != 'digest') {
            // senha certa: o pCloud quer um código de verificação (duas etapas ou e-mail de aparelho novo)
            _comCodigo = (h, usuario, senha, nome == 'senha');
            throw PCloudErro(1022, traduzir(1022, ''));
          }
          if (e.codigo == 2297 || e.codigo == 2064) {
            // conta com verificação em duas etapas: o pCloud manda uma chave temporária
            final tok = ultimaResposta?['token'];
            _duasEtapas = (h, tok == null ? null : '$tok', usuario);
            throw PCloudErro(2297, traduzir(2297, ''));
          }
          if (e.codigo == 4000 || e.codigo == -1) rethrow;
          if (e.codigo == 2000) util ??= e;
        }
      }
    }
    if (util != null) throw PCloudErro(2000, '${_texto(2000, '')} [${erros.join(' · ')}]');
    throw PCloudErro(-5, 'O pCloud não aceitou o login [${erros.join(' · ')}]');
  }

  (String, String?, String)? _duasEtapas;
  (String, String, String, bool)? _comCodigo; // servidor, e-mail, senha (só na memória), por POST
  bool get esperandoCodigo => _duasEtapas != null || _comCodigo != null;

  /// Segunda etapa: o código do app autenticador / SMS / e-mail.
  Future<void> entrarCodigo(String codigo) async {
    final cc = _comCodigo;
    if (cc != null) {
      final (h, usuario, senha, post) = cc;
      final r = await _chamar(
          'userinfo',
          {
            'getauth': '1',
            'authexpire': '31536000',
            'authinactiveexpire': '15552000',
            'device': 'Minhas Aulas (Android)',
            'username': usuario,
            'password': senha,
            'code': codigo.trim(),
            'trustdevice': '1',
          },
          noHost: h,
          semChave: true,
          post: post);
      final auth = r['auth'];
      if (auth == null || '$auth'.isEmpty) throw const PCloudErro(-6, 'O pCloud não devolveu a chave de acesso.');
      _comCodigo = null;
      await _guardarLogin(h, '$auth', 'auth', (r['email'] as String?) ?? usuario);
      return;
    }
    final d = _duasEtapas;
    if (d == null) throw const PCloudErro(-6, 'Entre com e-mail e senha de novo.');
    final (h, tok, usuario) = d;
    if (tok == null) throw const PCloudErro(-6, 'O pCloud não mandou a chave da segunda etapa.');
    final r = await _chamar('tfa_login', {'token': tok, 'code': codigo.trim(), 'trustdevice': '1', 'getauth': '1'}, noHost: h, semChave: true);
    final auth = r['auth'] ?? r['token'];
    if (auth == null) throw const PCloudErro(-6, 'O pCloud não devolveu a chave de acesso.');
    _duasEtapas = null;
    await _guardarLogin(h, '$auth', 'auth', (r['email'] as String?) ?? usuario);
  }

  Future<void> _guardarLogin(String h, String c, String tipo, String? mail) async {
    host = h;
    chave = c;
    tipoChave = tipo;
    email = mail;
    final sp = await SharedPreferences.getInstance();
    await sp.setString('pc.host', h);
    await sp.setString('pc.chave', c);
    await sp.setString('pc.tipo', tipo);
    if (mail != null) await sp.setString('pc.email', mail);
    notifyListeners();
    await atualizar();
  }

  Future<void> sair({bool manterArvore = false}) async {
    final sp = await SharedPreferences.getInstance();
    if (!manterArvore && chave != null && tipoChave == 'auth') {
      try {
        await _chamar('logout', const {});
      } catch (_) {}
    }
    for (final k in ['pc.host', 'pc.chave', 'pc.tipo', 'pc.email']) {
      await sp.remove(k);
    }
    host = chave = email = null;
    if (!manterArvore) {
      await sp.remove('pc.arvore');
      arvore = null;
      _indexar();
    }
    notifyListeners();
  }

  // ─────────────────────────── pastas ───────────────────────────

  /// Busca no pCloud tudo o que há na pasta das aulas (com as de dentro).
  Future<void> atualizar() async {
    if (demo || chave == null || atualizando) return;
    atualizando = true;
    erro = null;
    notifyListeners();
    try {
      final r = await _chamar('listfolder', {'folderid': '$raizId', 'recursive': '1'}, deslogar: true);
      final p = Pasta.de(r['metadata'] as Map);
      if (raizId != 0) raizNome = p.nome;
      arvore = p;
      _indexar();
      atualizadoEm = DateTime.now();
      final sp = await SharedPreferences.getInstance();
      await sp.setString('pc.arvore', jsonEncode(p.json));
      await sp.setInt('pc.atualizado', atualizadoEm!.millisecondsSinceEpoch);
    } on PCloudErro catch (e) {
      erro = e.msg;
      if (e.codigo == 2005 && raizId != 0) {
        // a pasta das aulas foi apagada: volta para a conta inteira
        await definirRaiz(0, 'Meu pCloud');
      }
    } catch (_) {
      erro = 'Não consegui atualizar agora.';
    } finally {
      atualizando = false;
      notifyListeners();
    }
  }

  /// Lista só as pastas de uma pasta (para escolher a pasta das aulas).
  Future<List<(int, String)>> subpastas(int id) async {
    if (demo) return [(1, 'Cursos'), (2, 'Documentos'), (3, 'Fotos')];
    final r = await _chamar('listfolder', {'folderid': '$id', 'nofiles': '1'});
    final l = [
      for (final x in ((r['metadata'] as Map)['contents'] as List? ?? const []))
        if ((x as Map)['isfolder'] == true) ((x['folderid'] as num).toInt(), '${x['name']}'),
    ];
    l.sort((a, b) => comparaNatural(a.$2, b.$2));
    return l;
  }

  Future<void> definirRaiz(int id, String nome) async {
    raizId = id;
    raizNome = nome;
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('pc.raiz', id);
    await sp.setString('pc.raizNome', nome);
    arvore = null;
    _indexar();
    notifyListeners();
    await atualizar();
  }

  // ─────────────────────────── links ───────────────────────────

  Uri _montar(Map<String, dynamic> r) {
    final hosts = (r['hosts'] as List).cast<String>();
    return Uri.parse('https://${hosts.first}${r['path']}');
  }

  /// O arquivo original, sem conversão (melhor qualidade).
  Future<Link> linkOriginal(Arquivo a) async {
    final r = await _chamar('getfilelink', {'fileid': '${a.id}'});
    return Link(_montar(r));
  }

  /// Versão convertida pelo pCloud, em HLS (permite avançar e voltar sem baixar tudo).
  Future<Link> linkConvertido(Arquivo a, int altura, {bool simples = false}) async {
    final q = qualidade(altura, a.proporcao);
    final r = await _chamar('gethlslink', {
      'fileid': '${a.id}',
      'resolution': q.resolucao,
      if (!simples) 'vbitrate': '${q.vbitrate}',
      if (!simples) 'abitrate': '${q.abitrate}',
    });
    return Link(_montar(r), hls: true);
  }

  /// Conversão HLS deixando o pCloud escolher tudo (sem resolução/taxa forçadas).
  /// Costuma funcionar em arquivos "difíceis" (MKV, H.265) onde a versão com parâmetros falha.
  Future<Link> linkConvertidoAuto(Arquivo a) async {
    final r = await _chamar('gethlslink', {'fileid': '${a.id}'});
    return Link(_montar(r), hls: true);
  }

  /// Versões já convertidas que o pCloud guarda (arquivo comum, não HLS):
  /// pega a de altura mais próxima, sem passar da pedida.
  Future<Link> linkVariante(Arquivo a, int altura) async {
    final r = await _chamar('getvideolinks', {'fileid': '${a.id}'});
    bool audioOk(Map v) {
      final ac = '${v['audiocodec'] ?? ''}'.toLowerCase();
      return ac.isEmpty || ac.contains('aac') || ac.contains('mp3') || ac.contains('mp4a');
    }

    final todas = [
      for (final v in (r['variants'] as List? ?? const []))
        if ((v as Map)['isoriginal'] != true && v['hosts'] != null) v,
    ];
    // prefere variantes com áudio compatível (AAC/MP3); senão, qualquer convertida
    final vs = todas.where(audioOk).toList().isNotEmpty ? todas.where(audioOk).toList() : todas;
    if (vs.isEmpty) throw const PCloudErro(-4, 'o pCloud não tem versões convertidas deste vídeo');
    int alt(Map v) => (v['height'] as num? ?? 0).toInt();
    vs.sort((x, y) => alt(y).compareTo(alt(x)));
    final ok = vs.where((v) => alt(v) <= altura + 8).toList();
    final v = ok.isNotEmpty ? ok.first : vs.last;
    return Link(_montar(Map<String, dynamic>.from(v)));
  }

  /// Link para abrir um material (PDF etc.) no navegador.
  Future<Uri> linkMaterial(Arquivo a) async => _montar(await _chamar('getfilelink', {'fileid': '${a.id}'}));

  // ─────────────────────────── miniaturas ───────────────────────────

  final Map<int, String> _capas = {};
  final Set<int> _semCapa = {};
  final Set<int> _pedidas = {};
  Timer? _lote;
  final ValueNotifier<int> capasMudaram = ValueNotifier(0);

  /// Miniatura de um vídeo (busca em lote, com cache).
  String? capa(int id) {
    final c = _capas[id];
    if (c != null || demo || chave == null || _semCapa.contains(id)) return c;
    if (_pedidas.add(id)) {
      _lote ??= Timer(const Duration(milliseconds: 120), _buscarCapas);
    }
    return null;
  }

  Future<void> _buscarCapas() async {
    _lote = null;
    final ids = _pedidas.where((x) => !_capas.containsKey(x) && !_semCapa.contains(x)).take(80).toList();
    _pedidas.removeAll(ids);
    if (ids.isEmpty) return;
    try {
      final r = await _chamar('getthumbslinks', {'fileids': ids.join(','), 'size': '480x270', 'crop': '1', 'type': 'jpg'});
      for (final t in (r['thumbs'] as List? ?? const [])) {
        final m = t as Map;
        final id = (m['fileid'] as num?)?.toInt();
        if (id == null) continue;
        if ((m['result'] as num? ?? 1).toInt() == 0 && m['hosts'] != null) {
          _capas[id] = 'https://${(m['hosts'] as List).first}${m['path']}';
        } else {
          _semCapa.add(id);
        }
      }
      for (final id in ids) {
        if (!_capas.containsKey(id)) _semCapa.add(id);
      }
    } catch (_) {
      _semCapa.addAll(ids);
    }
    capasMudaram.value++;
    if (_pedidas.isNotEmpty) _lote ??= Timer(const Duration(milliseconds: 50), _buscarCapas);
  }
}

/// Configuração de uma qualidade convertida.
class Qualidade {
  final String resolucao;
  final int vbitrate, abitrate;
  const Qualidade(this.resolucao, this.vbitrate, this.abitrate);
}

/// Resolução (respeitando a proporção do vídeo e o limite do pCloud, 1280x960) e taxas.
Qualidade qualidade(int altura, double proporcao) {
  var h = altura;
  var w = (h * proporcao / 2).round() * 2;
  if (w > 1280) {
    w = 1280;
    h = (1280 / proporcao / 2).round() * 2;
  }
  if (h > 960) {
    h = 960;
    w = (960 * proporcao / 2).round() * 2;
  }
  final (vb, ab) = switch (altura) {
    >= 720 => (2600, 128),
    >= 480 => (1200, 96),
    >= 360 => (700, 96),
    >= 240 => (380, 64),
    _ => (180, 48),
  };
  return Qualidade('${w}x$h', vb, ab);
}
