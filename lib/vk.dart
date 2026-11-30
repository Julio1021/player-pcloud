// Conexão com o VK: login (pela página oficial do VK, dentro do app), álbuns,
// comunidades, vídeos (com cache no celular) e os links diretos para o player.
//
// O VK só entrega o endereço do arquivo de vídeo para alguns apps. Por isso o login
// usa a identificação de um app que tem esse acesso (como fazem os apps não oficiais).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pcloud.dart';
import 'util.dart';

class VkErro implements Exception {
  final int codigo;
  final String msg;
  const VkErro(this.codigo, this.msg);
  @override
  String toString() => msg;
}


class AlbumVk {
  final int dono; // negativo = comunidade
  final int id; // 0 = todos os vídeos do dono
  final String titulo;
  final int total;
  final String? capa;
  const AlbumVk({required this.dono, required this.id, required this.titulo, this.total = 0, this.capa});

  String get chave => '${dono}_$id';

  Map<String, dynamic> get json => {'o': dono, 'i': id, 't': titulo, 'n': total, if (capa != null) 'c': capa};
  factory AlbumVk.json(Map m) => AlbumVk(
        dono: (m['o'] as num).toInt(),
        id: (m['i'] as num).toInt(),
        titulo: '${m['t']}',
        total: (m['n'] as num? ?? 0).toInt(),
        capa: m['c'] as String?,
      );
}

class ComunidadeVk {
  final int id; // positivo (o dono dos vídeos é -id)
  final String nome;
  final String? foto;
  const ComunidadeVk(this.id, this.nome, this.foto);
  Map<String, dynamic> get json => {'i': id, 'n': nome, if (foto != null) 'f': foto};
  factory ComunidadeVk.json(Map m) => ComunidadeVk((m['i'] as num).toInt(), '${m['n']}', m['f'] as String?);
}

/// Escolhe a melhor imagem de uma lista do VK ([{url,width,height}]), perto da largura pedida.
String? _imagem(Object? lista, {int largura = 480}) {
  if (lista is! List || lista.isEmpty) return null;
  Map? melhor;
  for (final x in lista) {
    if (x is! Map || x['url'] == null) continue;
    final w = (x['width'] as num? ?? 0).toInt();
    if (melhor == null) {
      melhor = x;
      continue;
    }
    final mw = (melhor['width'] as num? ?? 0).toInt();
    final bom = w >= largura && (mw < largura || w < mw);
    final maior = mw < largura && w > mw;
    if (bom || maior) melhor = x;
  }
  return melhor?['url'] as String?;
}

class Vk extends ChangeNotifier {
  Vk._();
  static final Vk i = Vk._();

  String? token;
  int usuario = 0;
  String? nome, foto;

  bool carregado = false, atualizando = false;
  String? erro;

  /// O VK entregou os vídeos sem o endereço do arquivo (modo de conexão sem acesso).
  bool semArquivos = false;

  List<AlbumVk> albuns = [];
  List<ComunidadeVk> comunidades = [];

  bool get conectado => token != null;

  /// Identificação usada nas chamadas à API (a do app pelo qual entramos).
  String? _agente;
  String get agente => _agente ?? clientesDiretos[clientePreferido < 0 ? 0 : clientePreferido].$4;

  /// Nome do app de conexão em uso (pela identificação guardada, senão o escolhido).
  String get nomeClienteAtual {
    if (_agente != null) {
      for (final c in clientesDiretos) {
        if (c.$4 == _agente) return c.$1;
      }
    }
    return clientePreferido < 0 ? 'Automático' : clientesDiretos[clientePreferido].$1;
  }

  // ─────────────────────────── guardar ───────────────────────────

  Future<void> carregar() async {
    if (carregado) return;
    final sp = await SharedPreferences.getInstance();
    token = sp.getString('vk.token');
    usuario = sp.getInt('vk.usuario') ?? 0;
    nome = sp.getString('vk.nome');
    foto = sp.getString('vk.foto');
    clientePreferido = sp.getInt('vk.cliente') ?? -1;
    _agente = sp.getString('vk.agente');
    semArquivos = sp.getBool('vk.semArquivos') ?? false;
    try {
      albuns = [for (final x in jsonDecode(sp.getString('vk.albuns') ?? '[]') as List) AlbumVk.json(x as Map)];
      comunidades = [for (final x in jsonDecode(sp.getString('vk.comunidades') ?? '[]') as List) ComunidadeVk.json(x as Map)];
      for (final x in jsonDecode(sp.getString('vk.recentes') ?? '[]') as List) {
        final a = Arquivo.json(x as Map);
        _recentes[a.id] = a;
      }
    } catch (_) {}
    carregado = true;
    notifyListeners();
    unawaited(_lerCaches());
  }

  Future<void> _salvarListas() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('vk.albuns', jsonEncode([for (final a in albuns) a.json]));
    await sp.setString('vk.comunidades', jsonEncode([for (final c in comunidades) c.json]));
  }

  // ───────────────── login pela página oficial do VK (webview) ─────────────────
  static const retorno = 'https://oauth.vk.com/blank.html';

  /// Página oficial de login do VK, com a identificação do app [ci].
  /// Obs.: "VK para Android" (0) é recusado aqui pelo VK; use Kate Mobile e afins.
  Uri urlLogin({int ci = 1}) => Uri.https('oauth.vk.com', '/authorize', {
        'client_id': clientesDiretos[ci].$2,
        'scope': 'video,groups,offline,friends',
        'redirect_uri': retorno,
        'display': 'mobile',
        'response_type': 'token',
        'revoke': '1',
        'v': _versao,
      });

  /// Guarda qual app foi usado no login pela página (para as chamadas à API).
  Future<void> definirAgentePorCliente(int ci) async {
    _agente = clientesDiretos[ci].$4;
    final sp = await SharedPreferences.getInstance();
    await sp.setString('vk.agente', _agente!);
  }

  /// Lê o retorno ".../blank.html#access_token=...&user_id=...".
  Future<void> entrarRetorno(String url) async {
    final i = url.indexOf('#');
    final p = Uri.splitQueryString(i >= 0 ? url.substring(i + 1) : (Uri.tryParse(url)?.query ?? ''));
    if (p['error'] != null) throw VkErro(-3, 'O VK recusou o acesso (${p['error_description'] ?? p['error']}).');
    final t = p['access_token'];
    if (t == null || t.isEmpty) throw const VkErro(-3, 'O VK não devolveu o acesso. Tente de novo.');
    token = t;
    usuario = int.tryParse(p['user_id'] ?? '') ?? 0;
    final sp = await SharedPreferences.getInstance();
    await sp.setString('vk.token', t);
    await sp.setInt('vk.usuario', usuario);
    semArquivos = false;
    await sp.setBool('vk.semArquivos', false);
    notifyListeners();
    await atualizar();
    await _testarArquivos();
  }

  // ───────────────── login com e-mail/telefone e senha ─────────────────
  //
  // Alguns apps têm acesso direto aos arquivos de vídeo do VK. O login por senha
  // usa a identificação de um desses apps. Se um não for aceito, tenta o seguinte.
  static const clientesDiretos = [
    ('VK para Android', '2274003', 'hHbZxrka2uZ6jB1inYsH', 'VKAndroidApp/8.30-15500 (Android 13; SDK 33; arm64-v8a; Minhas Aulas; pt; 2400x1080)'),
    ('Kate Mobile', '2685278', 'lxhD8OD7dMsqtXIm5IUY', 'KateMobileAndroid/109.1 lite-550 (Android 13; SDK 33; arm64-v8a; Minhas Aulas; pt)'),
    ('VK Messenger', '6146827', 'qVxWRF1CwHERuIrKBnqe', 'VKMessenger/1.0 (Android 13; Minhas Aulas)'),
    ('VK para iPhone', '3140623', 'VeWdmVclDCtn6ihuP1nt', 'VKClient/1.0 (iPhone; iOS 16; Minhas Aulas)'),
    ('VK para iPad', '3682744', 'mY6CDUswIVdJLCD3j15n', 'VKClient/1.0 (iPad; iOS 16; Minhas Aulas)'),
    ('VK para Windows', '3697615', 'AlVXZFMUqyrnABp8ncuU', 'VKWindows/1.0 (Windows 10; Minhas Aulas)'),
    ('VK Admin', '6121396', 'bRLpL4VXAp9Cd0OSncore', 'VKAndroidApp/8.30-15500 (Android 13; SDK 33; arm64-v8a; Minhas Aulas; pt; 2400x1080)'),
  ];

  /// App de conexão escolhido no login por senha (-1 = tentar todos, automático).
  int clientePreferido = -1;

  // Estado enquanto o login por senha espera um código ou um captcha.
  String? _loginEmail, _loginSenha, _captchaSid;
  int _loginCliente = 0;
  String? captchaImg; // imagem do captcha para mostrar
  bool pedeCodigo = false;
  bool codigoPorApp = false; // true = app autenticador; false = SMS
  String? telefoneMascara;
  String? validacaoUrl; // página do VK para confirmar (pode abrir o app VK instalado)

  bool get emLogin => _loginEmail != null;

  Future<String> _deviceId() async {
    final sp = await SharedPreferences.getInstance();
    var d = sp.getString('vk.device');
    if (d == null) {
      final r = Random.secure();
      d = List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
      await sp.setString('vk.device', d);
    }
    return d;
  }

  /// Chama o endereço de login direto do VK. Devolve o JSON ou avisa (código/captcha).
  Future<Map<String, dynamic>> _tokenDireto(int ci, {String? codigo, String? captcha, bool forcarSms = false}) async {
    final (_, id, secret, ua) = clientesDiretos[ci];
    final q = {
      'grant_type': 'password',
      'client_id': id,
      'client_secret': secret,
      'username': _loginEmail!,
      'password': _loginSenha!,
      '2fa_supported': '1',
      'scope': 'video,groups,offline,friends',
      'device_id': await _deviceId(),
      'v': _versao,
      'lang': 'pt',
      if (codigo != null) 'code': codigo,
      if (forcarSms) 'force_sms': '1',
      if (_captchaSid != null && captcha != null) ...{'captcha_sid': _captchaSid!, 'captcha_key': captcha},
    };
    final Map<String, dynamic> m;
    try {
      final r = await _web.get(Uri.https('oauth.vk.com', '/token', q), headers: {'User-Agent': ua}).timeout(const Duration(seconds: 40));
      m = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } on TimeoutException {
      throw const VkErro(-1, 'O VK demorou para responder. Tente de novo.');
    } on SocketException {
      throw const VkErro(-1, 'Sem conexão com a internet.');
    } on http.ClientException {
      throw const VkErro(-1, 'Sem conexão com a internet.');
    } on FormatException {
      throw const VkErro(-1, 'Resposta inesperada do VK. Tente de novo.');
    }
    return m;
  }

  /// Entra com e-mail/telefone e senha. Chame sem [codigo]/[captcha] no começo;
  /// se o VK pedir, o app mostra o campo e você chama de novo com o valor.
  Future<void> entrarSenhaVk(String login, String senha, {String? codigo, String? captcha, bool forcarSms = false, bool revalidar = false}) async {
    final jaNoMeio = emLogin && (codigo != null || captcha != null || forcarSms || revalidar);
    _loginEmail = login.trim();
    _loginSenha = senha;
    VkErro? ultimo;
    // qual app usar: o escolhido, ou todos a partir do 0 (automático)
    final escolhido = clientePreferido;
    final fim = clientesDiretos.length;
    var ci = jaNoMeio ? _loginCliente : (escolhido >= 0 ? escolhido : 0);
    for (; ci < fim; ci++) {
      _loginCliente = ci;
      final m = await _tokenDireto(ci, codigo: codigo, captcha: captcha, forcarSms: forcarSms);
      final erro = m['error'];
      if (erro == null && m['access_token'] != null) {
        pedeCodigo = false;
        captchaImg = _captchaSid = null;
        await _guardarTokenDireto('${m['access_token']}', (m['user_id'] as num?)?.toInt() ?? 0, clientesDiretos[ci].$4);
        return;
      }
      final desc = '${m['error_description'] ?? erro}';
      switch ('$erro') {
        case 'need_validation':
          final tipo = '${m['validation_type'] ?? ''}';
          pedeCodigo = true;
          codigoPorApp = tipo.contains('app') || tipo.contains('2fa_app');
          telefoneMascara = m['phone_mask'] as String?;
          validacaoUrl = m['redirect_uri'] as String? ?? m['validation_url'] as String?;
          captchaImg = _captchaSid = null;
          notifyListeners();
          throw const VkErro(-20, 'código');
        case 'need_captcha':
          _captchaSid = '${m['captcha_sid']}';
          captchaImg = '${m['captcha_img']}';
          notifyListeners();
          throw const VkErro(-21, 'captcha');
        case 'invalid_client':
          // esse app não serve; no automático tenta o próximo, se foi escolhido para.
          ultimo = const VkErro(-23, 'Este app de conexão não foi aceito pelo VK. Tente outro em "App de conexão".');
          if (escolhido >= 0) throw ultimo;
          continue;
        default:
          throw VkErro(-23, _erroLogin('$erro', desc));
      }
    }
    throw ultimo ?? const VkErro(-23, 'Não consegui entrar no VK.');
  }

  /// Pede ao VK o envio do código por SMS (quando o padrão é app autenticador).
  Future<void> enviarSms() async {
    if (!emLogin) return;
    try {
      await entrarSenhaVk(_loginEmail!, _loginSenha!, forcarSms: true);
    } on VkErro catch (e) {
      if (e.codigo != -20) rethrow; // -20 é o esperado (volta a pedir o código)
    }
  }

  /// Depois de confirmar na página/app do VK: tenta terminar o login no mesmo app
  /// (a sessão já foi validada), sem precisar digitar código.
  Future<void> concluirValidacao() async {
    if (!emLogin) throw const VkErro(-6, 'Comece o login de novo.');
    await entrarSenhaVk(_loginEmail!, _loginSenha!, revalidar: true);
  }

  Future<void> escolherCliente(int c) async {
    clientePreferido = c;
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('vk.cliente', c);
    notifyListeners();
  }

  void cancelarLoginSenha() {
    _loginEmail = _loginSenha = _captchaSid = captchaImg = telefoneMascara = validacaoUrl = null;
    pedeCodigo = false;
    notifyListeners();
  }

  static String _erroLogin(String erro, String desc) {
    final t = '$erro $desc'.toLowerCase();
    // bloqueio por muitas tentativas: recusa antes de checar a senha e dura horas
    if (t.contains('flood') || t.contains('muitas tentativas') || t.contains('too many')) {
      return 'O VK bloqueou o login por senha nesta conta por excesso de tentativas (passa em algumas horas). Use "Entrar pela página do VK" aqui embaixo — é outro caminho e não cai nesse bloqueio.';
    }
    return switch (erro) {
      'invalid_request' || 'invalid_grant' =>
        desc.contains('captcha') ? 'O VK pediu um captcha. Tente de novo.' : 'E-mail/telefone ou senha incorretos.',
      'invalid_user' => 'E-mail/telefone ou senha incorretos.',
      'need_owner_confirmation' => 'O VK precisa que você confirme a entrada no app oficial ou no site. Faça isso e tente de novo.',
      'account_banned' => 'Esta conta do VK está bloqueada.',
      _ => '$desc ($erro)',
    };
  }

  Future<void> _guardarTokenDireto(String tok, int uid, String ua) async {
    token = tok;
    usuario = uid;
    _agente = ua;
    _loginEmail = _loginSenha = _captchaSid = captchaImg = telefoneMascara = validacaoUrl = null;
    pedeCodigo = false;
    semArquivos = false;
    final sp = await SharedPreferences.getInstance();
    await sp.setString('vk.token', tok);
    await sp.setInt('vk.usuario', uid);
    await sp.setString('vk.agente', ua);
    await sp.setBool('vk.semArquivos', false);
    notifyListeners();
    await atualizar();
    await _testarArquivos();
  }

  Future<void> sair() async {
    final sp = await SharedPreferences.getInstance();
    for (final k in ['vk.token', 'vk.usuario', 'vk.nome', 'vk.foto', 'vk.albuns', 'vk.comunidades', 'vk.semArquivos', 'vk.agente']) {
      await sp.remove(k);
    }
    token = nome = foto = _agente = null;
    usuario = 0;
    albuns = [];
    comunidades = [];
    _listas.clear();
    try {
      final d = await _pasta();
      if (d.existsSync()) d.deleteSync(recursive: true);
    } catch (_) {}
    notifyListeners();
  }

  // ─────────────────────────── chamadas ───────────────────────────

  static const _versao = '5.199';
  final _web = http.Client();
  DateTime _ultima = DateTime(2000);

  Future<dynamic> _api(String metodo, [Map<String, String> p = const {}]) async {
    final t = token;
    if (t == null) throw const VkErro(5, 'Conecte o VK primeiro.');
    for (var tentativa = 0;; tentativa++) {
      // o VK aceita até 3 chamadas por segundo
      final espera = const Duration(milliseconds: 360) - DateTime.now().difference(_ultima);
      if (espera > Duration.zero) await Future.delayed(espera);
      _ultima = DateTime.now();
      final Map<String, dynamic> m;
      try {
        final r = await _web.get(
          Uri.https('api.vk.com', '/method/$metodo', {...p, 'access_token': t, 'v': _versao, 'lang': 'pt'}),
          headers: {'User-Agent': agente},
        ).timeout(const Duration(seconds: 40));
        m = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      } on TimeoutException {
        throw const VkErro(-1, 'O VK demorou para responder. Tente de novo.');
      } on SocketException {
        throw const VkErro(-1, 'Sem conexão com a internet.');
      } on http.ClientException {
        throw const VkErro(-1, 'Sem conexão com a internet.');
      } on FormatException {
        throw const VkErro(-1, 'Resposta inesperada do VK. Tente de novo.');
      }
      final e = m['error'];
      if (e is Map) {
        final c = (e['error_code'] as num? ?? 0).toInt();
        if (c == 6 && tentativa < 4) {
          await Future.delayed(Duration(milliseconds: 500 * (tentativa + 1)));
          continue;
        }
        if (c == 5) {
          await sair();
          throw const VkErro(5, 'A conexão com o VK expirou. Conecte de novo.');
        }
        throw VkErro(c, _traduzir(c, '${e['error_msg'] ?? 'Erro do VK'}'));
      }
      return m['response'];
    }
  }

  static String _traduzir(int c, String original) => switch (c) {
        14 => 'O VK pediu uma verificação (captcha). Abra o VK no navegador, depois tente de novo. [código 14]',
        15 || 204 => 'Este vídeo ou álbum é privado. [código $c]',
        17 => 'O VK pediu uma confirmação de segurança. Conecte de novo. [código 17]',
        18 => 'Esta conta do VK foi apagada ou bloqueada. [código 18]',
        29 => 'O VK limitou as consultas por hoje. Tente mais tarde. [código 29]',
        30 => 'Este perfil é privado. [código 30]',
        _ => '$original [código $c]',
      };

  // ─────────────────────────── perfil, álbuns, comunidades ───────────────────────────

  Future<void> atualizar() async {
    if (!conectado || atualizando) return;
    atualizando = true;
    erro = null;
    notifyListeners();
    try {
      final u = await _api('users.get', {'fields': 'photo_100'}) as List;
      if (u.isNotEmpty) {
        final m = u.first as Map;
        nome = '${m['first_name'] ?? ''} ${m['last_name'] ?? ''}'.trim();
        foto = m['photo_100'] as String?;
        usuario = (m['id'] as num? ?? usuario).toInt();
        final sp = await SharedPreferences.getInstance();
        await sp.setString('vk.nome', nome!);
        if (foto != null) await sp.setString('vk.foto', foto!);
      }
      albuns = await albunsDe(usuario);
      try {
        final g = await _api('groups.get', {'extended': '1', 'count': '500', 'fields': 'photo_100'}) as Map;
        comunidades = [
          for (final x in (g['items'] as List? ?? const []))
            ComunidadeVk((x['id'] as num).toInt(), '${x['name']}', x['photo_100'] as String?),
        ]..sort((a, b) => comparaNatural(a.nome, b.nome));
      } on VkErro catch (_) {
        // sem permissão para comunidades: segue só com os álbuns
      }
      await _salvarListas();
    } on VkErro catch (e) {
      erro = e.msg;
    } catch (_) {
      erro = 'Não consegui atualizar o VK agora.';
    } finally {
      atualizando = false;
      notifyListeners();
    }
  }

  /// Álbuns de um usuário ou comunidade (dono negativo), com "Todos os vídeos" no começo.
  Future<List<AlbumVk>> albunsDe(int dono) async {
    final r = <AlbumVk>[];
    var offset = 0;
    while (true) {
      final m = await _api('video.getAlbums', {
        'owner_id': '$dono',
        'extended': '1',
        'need_system': '1',
        'count': '100',
        'offset': '$offset',
      }) as Map;
      final itens = (m['items'] as List? ?? const []);
      for (final x in itens) {
        final a = x as Map;
        final id = (a['id'] as num).toInt();
        final n = (a['count'] as num? ?? 0).toInt();
        if (n == 0) continue;
        r.add(AlbumVk(dono: dono, id: id, titulo: '${a['title']}', total: n, capa: _imagem(a['image']) ?? a['photo_320'] as String?));
      }
      offset += itens.length;
      final total = (m['count'] as num? ?? 0).toInt();
      if (itens.isEmpty || offset >= total) break;
    }
    // os "de sistema" (ids negativos: Enviados, Adicionados) primeiro; o resto em ordem natural
    final sistema = r.where((a) => a.id < 0).toList();
    final normais = r.where((a) => a.id >= 0).toList()..sort((a, b) => comparaNatural(a.titulo, b.titulo));
    final todos = <AlbumVk>[];
    try {
      final c = await _api('video.get', {'owner_id': '$dono', 'count': '1'}) as Map;
      final n = (c['count'] as num? ?? 0).toInt();
      if (n > 0) {
        todos.add(AlbumVk(
            dono: dono,
            id: 0,
            titulo: dono == usuario ? 'Todos os meus vídeos' : 'Todos os vídeos',
            total: n,
            capa: (c['items'] as List?)?.isNotEmpty == true ? _imagem((c['items'] as List).first['image']) : null));
      }
    } catch (_) {}
    return [...todos, ...sistema, ...normais];
  }

  // ─────────────────────────── vídeos (com cache) ───────────────────────────

  final Map<String, List<Arquivo>> _listas = {};
  final Map<int, Arquivo> _recentes = {};

  List<Arquivo>? lista(AlbumVk a) => _listas[a.chave];
  List<Arquivo>? listaPorChave(String chave) => _listas[chave];

  Future<Directory> _pasta() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/vk');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  Future<void> _lerCaches() async {
    try {
      final d = await _pasta();
      for (final f in d.listSync().whereType<File>()) {
        final n = f.uri.pathSegments.last;
        if (!n.startsWith('album_') || !n.endsWith('.json')) continue;
        final chave = n.substring(6, n.length - 5);
        if (_listas.containsKey(chave)) continue;
        try {
          _listas[chave] = [for (final x in jsonDecode(await f.readAsString()) as List) Arquivo.json(x as Map)];
        } catch (_) {}
      }
      notifyListeners();
    } catch (_) {}
  }

  Arquivo _deVideo(Map v, String grupo, String grupoChave) {
    final dono = (v['owner_id'] as num).toInt();
    final id = (v['id'] as num).toInt();
    final files = v['files'];
    final alturas = <int>[];
    if (files is Map) {
      for (final k in files.keys) {
        final m = RegExp(r'^mp4_(\d+)$').firstMatch('$k');
        if (m != null) alturas.add(int.parse(m.group(1)!));
      }
    }
    alturas.sort((a, b) => b.compareTo(a));
    final plataforma = v['platform'];
    final w = (v['width'] as num? ?? 0).toInt(), h = (v['height'] as num? ?? 0).toInt();
    return Arquivo(
      id: Arquivo.idVk(dono, id),
      nome: '${v['title'] ?? 'Vídeo'}'.trim(),
      pasta: 0,
      tipo: 'video/mp4',
      duracao: (v['duration'] as num? ?? 0).toDouble(),
      largura: w,
      altura: alturas.isNotEmpty ? alturas.first : h,
      fonte: 'vk',
      vkDono: dono,
      vkId: id,
      vkChave: v['access_key'] as String?,
      capaUrl: _imagem(v['image']) ?? v['photo_320'] as String?,
      linkExterno: plataforma != null && files is! Map ? '${v['player'] ?? 'https://vk.com/video${dono}_$id'}' : null,
      grupo: grupo,
      grupoChave: grupoChave,
      alturas: alturas,
    );
  }

  /// Todos os vídeos de um álbum. Usa o que está guardado, a menos que [recarregar].
  /// [progresso] avisa quantos já vieram (os álbuns grandes vêm em várias partes).
  Future<List<Arquivo>> videos(AlbumVk al, {bool recarregar = false, void Function(int feitos, int total)? progresso}) async {
    final guardado = _listas[al.chave];
    if (guardado != null && !recarregar) return guardado;
    final r = <Arquivo>[];
    var offset = 0;
    var total = al.total;
    while (true) {
      final m = await _api('video.get', {
        'owner_id': '${al.dono}',
        if (al.id != 0) 'album_id': '${al.id}',
        'count': '200',
        'offset': '$offset',
      }) as Map;
      final itens = (m['items'] as List? ?? const []);
      for (final v in itens) {
        if (v is Map && v['id'] != null && v['owner_id'] != null) r.add(_deVideo(v, al.titulo, al.chave));
      }
      offset += itens.length;
      total = (m['count'] as num? ?? total).toInt();
      progresso?.call(r.length, total);
      if (itens.isEmpty || offset >= total) break;
    }
    _listas[al.chave] = r;
    _conferirArquivos(r);
    notifyListeners();
    try {
      final f = File('${(await _pasta()).path}/album_${al.chave}.json');
      await f.writeAsString(jsonEncode([for (final a in r) a.json]));
    } catch (_) {}
    return r;
  }

  void _conferirArquivos(List<Arquivo> l) {
    final proprios = l.where((a) => !a.externo).take(20).toList();
    if (proprios.length < 3) return;
    final sem = proprios.every((a) => a.alturas.isEmpty);
    if (sem != semArquivos) {
      semArquivos = sem;
      SharedPreferences.getInstance().then((sp) => sp.setBool('vk.semArquivos', sem));
    }
  }

  Future<void> _testarArquivos() async {
    try {
      final m = await _api('video.get', {'owner_id': '$usuario', 'count': '10'}) as Map;
      final l = [for (final v in (m['items'] as List? ?? const [])) _deVideo(v as Map, '', '')];
      _conferirArquivos(l);
      notifyListeners();
    } catch (_) {}
  }

  /// Busca no VK todo.
  Future<List<Arquivo>> buscar(String q) async {
    final m = await _api('video.search', {'q': q, 'count': '60', 'adult': '0', 'sort': '2'}) as Map;
    return [
      for (final v in (m['items'] as List? ?? const []))
        if (v is Map && v['id'] != null) _deVideo(v, 'Busca no VK', 'busca'),
    ];
  }

  // ─────────────────────────── tocar ───────────────────────────

  final Map<int, (Map, DateTime)> _arquivosFrescos = {};

  /// Pede ao VK os endereços atuais do vídeo (eles vencem depois de algumas horas).
  Future<Map> _arquivos(Arquivo a) async {
    final c = _arquivosFrescos[a.id];
    if (c != null && DateTime.now().difference(c.$2) < const Duration(minutes: 40)) return c.$1;
    final ref = '${a.vkDono}_${a.vkId}${a.vkChave != null ? '_${a.vkChave}' : ''}';
    final m = await _api('video.get', {'videos': ref}) as Map;
    final itens = m['items'] as List? ?? const [];
    if (itens.isEmpty) throw const VkErro(-8, 'O VK não encontrou este vídeo (pode ter sido apagado).');
    final f = (itens.first as Map)['files'];
    if (f is! Map || f.isEmpty) {
      throw const VkErro(-9, 'O VK não liberou o arquivo deste vídeo para o app. Tente outro modo de conexão nos Ajustes.');
    }
    _arquivosFrescos[a.id] = (f, DateTime.now());
    return f;
  }

  /// Arquivo MP4 na altura pedida (ou a mais próxima abaixo).
  Future<Link> link(Arquivo a, int altura) async {
    final f = await _arquivos(a);
    final hs = <int>[];
    for (final k in f.keys) {
      final m = RegExp(r'^mp4_(\d+)$').firstMatch('$k');
      if (m != null) hs.add(int.parse(m.group(1)!));
    }
    if (hs.isEmpty) return linkHls(a);
    hs.sort((x, y) => y.compareTo(x));
    final h = hs.firstWhere((x) => x <= altura, orElse: () => hs.last);
    return Link(Uri.parse('${f['mp4_$h']}'));
  }

  /// Fluxo adaptativo (HLS) do VK, se houver.
  Future<Link> linkHls(Arquivo a) async {
    final f = await _arquivos(a);
    final u = f['hls'] ?? f['hls_ondemand'];
    if (u == null) throw const VkErro(-9, 'O VK não tem outra versão deste vídeo.');
    return Link(Uri.parse('$u'), hls: true);
  }

  void esquecerLinks(Arquivo a) => _arquivosFrescos.remove(a.id);

  // ─────────────────────────── recentes (para "continuar") ───────────────────────────

  Arquivo? arquivo(int id) {
    final r = _recentes[id];
    if (r != null) return r;
    for (final l in _listas.values) {
      for (final a in l) {
        if (a.id == id) return a;
      }
    }
    return null;
  }

  Future<void> lembrar(Arquivo a) async {
    _recentes.remove(a.id);
    _recentes[a.id] = a;
    while (_recentes.length > 400) {
      _recentes.remove(_recentes.keys.first);
    }
    final sp = await SharedPreferences.getInstance();
    await sp.setString('vk.recentes', jsonEncode([for (final x in _recentes.values) x.json]));
  }

  /// Para os prints de exemplo.
  void guardarLista(AlbumVk al, List<Arquivo> l) {
    _listas[al.chave] = l;
    notifyListeners();
  }

  /// A lista (álbum) de onde o vídeo veio, se estiver guardada.
  List<Arquivo>? filaDe(Arquivo a) => _listas[a.grupoChave];
}
