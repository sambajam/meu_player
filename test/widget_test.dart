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

  testWidgets('Mostra o estado vazio e as abas Arquivos e Rádio', (
    tester,
  ) async {
    await tester.pumpWidget(const MeuPlayerApp());

    expect(find.text('Meu Player'), findsOneWidget);
    expect(find.textContaining('Nenhuma música ainda.'), findsOneWidget);
    expect(find.text('Adicionar músicas'), findsOneWidget);
    expect(find.text('Arquivos'), findsOneWidget);
    expect(find.text('Rádio'), findsOneWidget);
  });
}
