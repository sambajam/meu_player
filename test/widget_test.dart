import 'package:flutter_test/flutter_test.dart';

import 'package:meu_player/main.dart';

void main() {
  test('formata a duração no padrão minuto:segundo', () {
    expect(formatarDuracao(null), '0:00');
    expect(formatarDuracao(const Duration(seconds: 5)), '0:05');
    expect(formatarDuracao(const Duration(minutes: 3, seconds: 7)), '3:07');
    expect(formatarDuracao(const Duration(minutes: 61, seconds: 0)), '61:00');
  });

  test('lê estações da resposta da API e ignora entradas inválidas', () {
    const corpo = '''
    [
      {"name": "Rádio Jazz", "url_resolved": "https://exemplo.com/jazz", "tags": "jazz", "country": "Brasil", "favicon": ""},
      {"name": "Sem URL", "url_resolved": "", "url": ""},
      {"name": "Rádio HTTP", "url_resolved": "", "url": "http://exemplo.com/aac", "tags": "rock", "country": "EUA"},
      {"name": "", "url_resolved": "https://exemplo.com/vazia"}
    ]
    ''';
    final estacoes = parsearEstacoes(corpo);
    expect(estacoes.length, 2);
    expect(estacoes[0].nome, 'Rádio Jazz');
    expect(estacoes[0].url, 'https://exemplo.com/jazz');
    expect(estacoes[1].nome, 'Rádio HTTP');
    expect(estacoes[1].url, 'http://exemplo.com/aac');
  });

  test('retorna lista vazia quando a resposta não é uma lista', () {
    expect(parsearEstacoes('{"erro": true}'), isEmpty);
  });

  test('lê faixas do Audius e ignora entradas inválidas', () {
    const corpo = '''
    {
      "data": [
        {
          "id": "JNXQ74Z",
          "title": "Faixa Boa",
          "duration": 215,
          "is_available": true,
          "user": {"name": "Artista A"},
          "artwork": {"150x150": "https://exemplo.com/150.jpg", "480x480": "https://exemplo.com/480.jpg"}
        },
        {"id": "", "title": "Sem id", "user": {"name": "X"}},
        {"id": "ABC", "title": "", "user": {"name": "X"}},
        {"id": "DEF", "title": "Indisponível", "is_available": false},
        {"id": "GHI", "title": "Sem duração", "user": null, "artwork": null}
      ]
    }
    ''';
    final faixas = parsearFaixasAudius(corpo);
    expect(faixas.length, 2);
    expect(faixas[0].id, 'JNXQ74Z');
    expect(faixas[0].titulo, 'Faixa Boa');
    expect(faixas[0].artista, 'Artista A');
    expect(faixas[0].duracaoSegundos, 215);
    expect(faixas[0].capa, 'https://exemplo.com/480.jpg');
    expect(faixas[0].tituloComArtista, 'Faixa Boa — Artista A');
    expect(faixas[1].id, 'GHI');
    expect(faixas[1].artista, '');
    expect(faixas[1].tituloComArtista, 'Sem duração');
    expect(faixas[1].duracaoSegundos, 0);
    expect(faixas[1].capa, '');
  });

  test('retorna lista vazia quando a resposta do Audius não tem data', () {
    expect(parsearFaixasAudius('[]'), isEmpty);
    expect(parsearFaixasAudius('{"data": "erro"}'), isEmpty);
  });

  test('monta a URL de stream do Audius com o nome do app', () {
    expect(
      urlAudiusStream('JNXQ74Z'),
      'https://api.audius.co/v1/tracks/JNXQ74Z/stream?app_name=MeuPlayer',
    );
  });

  testWidgets('Mostra o estado vazio e as abas Arquivos, Rádio e Audius', (
    tester,
  ) async {
    await tester.pumpWidget(const MeuPlayerApp());

    expect(find.text('Meu Player'), findsOneWidget);
    expect(find.textContaining('Nenhuma música ainda.'), findsOneWidget);
    expect(find.text('Adicionar músicas'), findsOneWidget);
    expect(find.text('Arquivos'), findsOneWidget);
    expect(find.text('Rádio'), findsOneWidget);
    expect(find.text('Audius'), findsOneWidget);
  });
}
