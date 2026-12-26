import 'package:flutter_test/flutter_test.dart';

import 'package:meu_player/fontes.dart';
import 'package:meu_player/main.dart';

void main() {
  test('formata a duração no padrão minuto:segundo', () {
    expect(formatarDuracao(null), '0:00');
    expect(formatarDuracao(const Duration(seconds: 5)), '0:05');
    expect(formatarDuracao(const Duration(minutes: 3, seconds: 7)), '3:07');
    expect(formatarDuracao(const Duration(minutes: 61, seconds: 0)), '61:00');
  });

  test('converte durações em texto para segundos', () {
    expect(parsearDuracaoEmSegundos(''), 0);
    expect(parsearDuracaoEmSegundos('abc'), 0);
    expect(parsearDuracaoEmSegundos('0:05'), 5);
    expect(parsearDuracaoEmSegundos('3:07'), 187);
    expect(parsearDuracaoEmSegundos('01:02:03'), 3723);
    expect(parsearDuracaoEmSegundos('125.4'), 125);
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
      'https://api.audius.co/v1/tracks/JNXQ74Z/stream?app_name=JamPlayer',
    );
  });

  test('lê faixas do JioSaavn e ignora entradas inválidas', () {
    const corpo = '''
    {
      "success": true,
      "data": {
        "total": 3,
        "results": [
          {
            "id": "rjkrTnma",
            "name": "Kesariya (From &quot;Brahmastra&quot;)",
            "duration": 268,
            "image": [
              {"quality": "50x50", "url": "https://exemplo.com/50.jpg"},
              {"quality": "500x500", "url": "https://exemplo.com/500.jpg"}
            ],
            "artists": {"primary": [{"name": "Pritam"}, {"name": "Arijit Singh"}]},
            "downloadUrl": [
              {"quality": "96kbps", "url": "https://exemplo.com/96.mp4"},
              {"quality": "320kbps", "url": "https://exemplo.com/320.mp4"}
            ]
          },
          {"id": "", "name": "Sem id", "downloadUrl": [{"quality": "320kbps", "url": "https://exemplo.com/a.mp4"}]},
          {"id": "SEMURL", "name": "Sem áudio", "downloadUrl": []},
          {"id": "SIMPLES", "name": "Simples", "downloadUrl": [{"quality": "160kbps", "url": "https://exemplo.com/160.mp4"}]}
        ]
      }
    }
    ''';
    final faixas = parsearFaixasJioSaavn(corpo);
    expect(faixas.length, 2);
    expect(faixas[0].id, 'rjkrTnma');
    expect(faixas[0].titulo, 'Kesariya (From "Brahmastra")');
    expect(faixas[0].artista, 'Pritam, Arijit Singh');
    expect(faixas[0].duracaoSegundos, 268);
    expect(faixas[0].capa, 'https://exemplo.com/500.jpg');
    expect(faixas[0].url, 'https://exemplo.com/320.mp4');
    expect(
      faixas[0].tituloComArtista,
      'Kesariya (From "Brahmastra") — Pritam, Arijit Singh',
    );
    expect(faixas[1].id, 'SIMPLES');
    expect(faixas[1].artista, '');
    expect(faixas[1].tituloComArtista, 'Simples');
    expect(faixas[1].duracaoSegundos, 0);
    expect(faixas[1].capa, '');
    expect(faixas[1].url, 'https://exemplo.com/160.mp4');
    expect(parsearFaixasJioSaavn('[]'), isEmpty);
    expect(parsearFaixasJioSaavn('{"data": "erro"}'), isEmpty);
    expect(parsearFaixasJioSaavn('{"data": {"results": "erro"}}'), isEmpty);
  });

  test('monta a URL de busca do JioSaavn', () {
    expect(jioSaavnBuscaUrl, 'https://saavn.sumit.co/api/search/songs');
    expect(jioSaavnTermoDestaque, 'top hits');
  });

  test('lê podcasts da resposta do iTunes e ignora entradas sem feed', () {
    const corpo = '''
    {
      "resultCount": 3,
      "results": [
        {
          "collectionId": 123,
          "collectionName": "Pod A",
          "artistName": "Artista A",
          "feedUrl": "https://exemplo.com/a.xml",
          "artworkUrl600": "https://exemplo.com/a.jpg",
          "artworkUrl100": "https://exemplo.com/a100.jpg"
        },
        {"collectionName": "Sem feed", "feedUrl": ""},
        {
          "collectionId": 456,
          "collectionName": "Pod B",
          "artistName": "Artista B",
          "feedUrl": "http://exemplo.com/b.xml",
          "artworkUrl100": "https://exemplo.com/b100.jpg"
        }
      ]
    }
    ''';
    final podcasts = parsearPodcasts(corpo);
    expect(podcasts.length, 2);
    expect(podcasts[0].id, '123');
    expect(podcasts[0].titulo, 'Pod A');
    expect(podcasts[0].artista, 'Artista A');
    expect(podcasts[0].feedUrl, 'https://exemplo.com/a.xml');
    expect(podcasts[0].capa, 'https://exemplo.com/a.jpg');
    expect(podcasts[1].id, '456');
    expect(podcasts[1].capa, 'https://exemplo.com/b100.jpg');
    expect(parsearPodcasts('{"erro": true}'), isEmpty);
  });

  test('lê episódios de um feed RSS de podcast', () {
    const rss = '''<?xml version="1.0" encoding="UTF-8"?>
    <rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd">
      <channel>
        <title>Canal</title>
        <itunes:image href="https://exemplo.com/canal.jpg"/>
        <item>
          <title>Episódio 1</title>
          <enclosure url="https://exemplo.com/ep1.mp3" length="123" type="audio/mpeg"/>
          <itunes:duration>01:02:03</itunes:duration>
          <itunes:image href="https://exemplo.com/ep1.jpg"/>
        </item>
        <item>
          <title>Vídeo</title>
          <enclosure url="https://exemplo.com/video.mp4" type="video/mp4"/>
        </item>
        <item>
          <title>Sem áudio</title>
        </item>
        <item>
          <title>Episódio 2</title>
          <enclosure url="http://exemplo.com/ep2.mp3" type=""/>
          <itunes:duration>125</itunes:duration>
        </item>
      </channel>
    </rss>
    ''';
    final episodios = parsearEpisodiosRss(
      rss,
      capaPadrao: 'https://exemplo.com/padrao.jpg',
    );
    expect(episodios.length, 2);
    expect(episodios[0].titulo, 'Episódio 1');
    expect(episodios[0].url, 'https://exemplo.com/ep1.mp3');
    expect(episodios[0].duracaoSegundos, 3723);
    expect(episodios[0].capa, 'https://exemplo.com/ep1.jpg');
    expect(episodios[1].titulo, 'Episódio 2');
    expect(episodios[1].url, 'http://exemplo.com/ep2.mp3');
    expect(episodios[1].duracaoSegundos, 125);
    expect(episodios[1].capa, 'https://exemplo.com/canal.jpg');
  });

  test('lê itens do Internet Archive e normaliza título e criador', () {
    const corpo = '''
    {
      "response": {
        "numFound": 4,
        "docs": [
          {"identifier": "DWK123", "title": "Curses From Past Times (LP)", "creator": "ProleteR"},
          {"identifier": "abc", "title": ["Título", "Extra"], "creator": ["A", "B"]},
          {"title": "Sem id"},
          {"identifier": "so-id"}
        ]
      }
    }
    ''';
    final itens = parsearItensAcervo(corpo);
    expect(itens.length, 3);
    expect(itens[0].id, 'DWK123');
    expect(itens[0].titulo, 'Curses From Past Times (LP)');
    expect(itens[0].criador, 'ProleteR');
    expect(itens[0].capa, 'https://archive.org/services/img/DWK123');
    expect(itens[1].titulo, 'Título, Extra');
    expect(itens[1].criador, 'A, B');
    expect(itens[2].titulo, 'so-id');
    expect(itens[2].criador, '');
    expect(parsearItensAcervo('{"response": {}}'), isEmpty);
    expect(parsearItensAcervo('[]'), isEmpty);
  });

  test('lê faixas MP3 do Internet Archive e ordena pelo número da faixa', () {
    const corpo = '''
    {
      "files": [
        {"name": "02-b.mp3", "title": "Segunda", "artist": "Art", "length": "04:29", "format": "VBR MP3", "track": "02"},
        {"name": "cover.jpg", "format": "JPEG"},
        {"name": "01-a.mp3", "format": "MP3", "length": "125.4", "track": "01"},
        {"name": "03-c.mp3", "title": "", "format": "128Kbps MP3"}
      ]
    }
    ''';
    final faixas = parsearFaixasAcervo(corpo, idItem: 'DWK123');
    expect(faixas.length, 3);
    expect(faixas[0].titulo, '01-a');
    expect(faixas[0].duracaoSegundos, 125);
    expect(faixas[0].url, 'https://archive.org/download/DWK123/01-a.mp3');
    expect(faixas[1].titulo, 'Segunda');
    expect(faixas[1].artista, 'Art');
    expect(faixas[1].duracaoSegundos, 269);
    expect(faixas[2].titulo, '03-c');
    expect(
      urlFaixaAcervo('abc', 'Pasta/Meu Áudio.mp3'),
      'https://archive.org/download/abc/Pasta/Meu%20%C3%81udio.mp3',
    );
    expect(parsearFaixasAcervo('{"files": []}', idItem: 'x'), isEmpty);
  });

  testWidgets(
    'Mostra o estado vazio e as abas Arquivos, Rádio, Audius, JioSaavn, Podcast e Acervo',
    (tester) async {
      await tester.pumpWidget(const JamPlayerApp());

      expect(find.text('JamPlayer'), findsOneWidget);
      expect(find.textContaining('Nenhuma música ainda.'), findsOneWidget);
      expect(find.text('Adicionar músicas'), findsOneWidget);
      expect(find.text('Arquivos'), findsOneWidget);
      expect(find.text('Rádio'), findsOneWidget);
      expect(find.text('Audius'), findsOneWidget);
      expect(find.text('JioSaavn'), findsOneWidget);
      expect(find.text('Podcast'), findsOneWidget);
      expect(find.text('Acervo'), findsOneWidget);
    },
  );
}
