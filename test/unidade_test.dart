import 'package:aulas/pcloud.dart';
import 'package:aulas/util.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ordem natural', () {
    final l = ['Aula 10.mp4', 'Aula 2.mp4', 'aula 1.mp4', 'Aula 02b.mp4', 'Ápice.mp4', 'Aula 3.mp4'];
    l.sort(comparaNatural);
    expect(l, ['Ápice.mp4', 'aula 1.mp4', 'Aula 2.mp4', 'Aula 02b.mp4', 'Aula 3.mp4', 'Aula 10.mp4']);
  });

  test('qualidade respeita a proporção e o limite do pCloud', () {
    expect(qualidade(720, 16 / 9).resolucao, '1280x720');
    expect(qualidade(480, 16 / 9).resolucao, '854x480');
    expect(qualidade(720, 4 / 3).resolucao, '960x720');
    expect(qualidade(720, 21 / 9).resolucao, '1280x548');
  });

  test('árvore do listfolder', () {
    final p = Pasta.de({
      'folderid': 5,
      'name': 'Cursos',
      'contents': [
        {'isfolder': true, 'folderid': 6, 'name': 'Vazia', 'contents': []},
        {
          'isfolder': true,
          'folderid': 7,
          'name': 'Curso A',
          'contents': [
            {'fileid': 1, 'name': 'Aula 10.mp4', 'parentfolderid': 7, 'contenttype': 'video/mp4', 'duration': '600.5', 'width': 1280, 'height': 720},
            {'fileid': 2, 'name': 'Aula 9.mkv', 'parentfolderid': 7, 'contenttype': 'video/x-matroska'},
            {'fileid': 3, 'name': 'apostila.pdf', 'parentfolderid': 7, 'contenttype': 'application/pdf'},
            {'fileid': 4, 'name': 'foto.jpg', 'parentfolderid': 7, 'contenttype': 'image/jpeg'},
          ],
        },
      ],
    });
    expect(p.pastas.length, 1);
    final c = p.pastas.first;
    expect(c.midias.map((a) => a.nome), ['Aula 9.mkv', 'Aula 10.mp4']);
    expect(c.materiais.length, 1);
    expect(c.midias.last.duracaoD, const Duration(milliseconds: 600500));
    expect(Pasta.json(p.json).todasMidias.length, 2);
  });
}
