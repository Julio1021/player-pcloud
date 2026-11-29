// Informações de uma aula que valem para as duas origens (pCloud e VK).
import 'pcloud.dart';
import 'vk.dart';

/// Curso (pCloud: pasta de primeiro nível; VK: o álbum).
String nomeCurso(Arquivo a) => a.doVk ? a.grupo : (PCloud.i.cursoDe(a)?.nome ?? PCloud.i.pasta(a.pasta)?.nome ?? '');

/// Pasta/álbum onde a aula está.
String nomePasta(Arquivo a) => a.doVk ? a.grupo : (PCloud.i.pasta(a.pasta)?.nome ?? '');

/// Caminho para mostrar em cima do título.
List<String> trilha(Arquivo a) {
  if (a.doVk) return [if (a.grupo.isNotEmpty) a.grupo];
  final c = PCloud.i.caminho(a.pasta);
  if (c.length > 1) return [for (final p in c.sublist(1)) p.nome];
  return [for (final p in c) p.nome];
}

/// As aulas "vizinhas" (mesma pasta ou mesmo álbum), na ordem.
List<Arquivo> filaDe(Arquivo a) {
  if (a.doVk) return Vk.i.filaDe(a) ?? [a];
  return PCloud.i.pasta(a.pasta)?.midias ?? [a];
}

/// Uma aula pelo número (para "continuar assistindo").
Arquivo? aulaPorId(int id) => id < 0 ? Vk.i.arquivo(id) : PCloud.i.arquivo(id);

/// Miniatura.
String? capaDe(Arquivo a) => a.capaUrl ?? (a.video ? PCloud.i.capa(a.id) : null);
