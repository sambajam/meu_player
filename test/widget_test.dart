import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meu_player/fontes.dart';
import 'package:meu_player/ia_musica.dart';
import 'package:meu_player/reconhecimento.dart';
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

  test('lê letras do LRCLIB e ignora instrumentais e vazias', () {
    const corpo = """
    [
      {"id": 1, "instrumental": false, "plainLyrics": "Linha 1\\nLinha 2", "syncedLyrics": "[00:01.00] Linha 1"},
      {"id": 2, "instrumental": true, "plainLyrics": "Sem letra"},
      {"id": 3, "instrumental": false, "plainLyrics": "", "syncedLyrics": "[00:01.00] Só sincronizada\\n[00:02.00] Outra"},
      {"id": 4, "instrumental": false, "plainLyrics": "", "syncedLyrics": ""}
    ]
    """;
    final letras = parsearLetrasLrclib(corpo);
    expect(letras.length, 2);
    expect(letras[0].texto, 'Linha 1\nLinha 2');
    expect(letras[0].sincronizada, '[00:01.00] Linha 1');
    expect(letras[1].texto, 'Só sincronizada\nOutra');
    expect(parsearLetrasLrclib('{}'), isEmpty);
    expect(parsearLetrasLrclib('[]'), isEmpty);
    expect(removerTemposLrc('[00:01.00] Oi\n[00:02.00] Tchau'), 'Oi\nTchau');
  });

  test('lê letra do lyrics.ovh e remove o cabeçalho', () {
    const corpo =
        '{"lyrics": "Paroles de la chanson Yellow par Coldplay\\r\\nLook at the stars\\r\\nLook how they shine"}';
    expect(
      parsearLetraLyricsOvh(corpo),
      'Look at the stars\r\nLook how they shine',
    );
    expect(parsearLetraLyricsOvh('[]'), '');
    expect(parsearLetraLyricsOvh('{"erro": true}'), '');
  });

  test('monta as URLs das fontes de letras', () {
    expect(lrclibBuscaUrl, 'https://lrclib.net/api/search');
    expect(lyricsOvhUrl, 'https://api.lyrics.ovh/v1');
  });

  test('interpreta a resposta do Shazam', () {
    const corpo = """
    {
      "matches": [],
      "track": {
        "key": "123",
        "title": "Yellow",
        "subtitle": "Coldplay",
        "images": {"background": "https://exemplo.com/fundo.jpg", "coverart": "https://exemplo.com/capa.jpg", "coverarthq": "https://exemplo.com/capa-hq.jpg"},
        "sections": [{"metadata": [{"title": "Album", "text": "Parachutes"}]}]
      }
    }
    """;
    final musica = parsearRespostaShazam(corpo);
    expect(musica, isNotNull);
    expect(musica!.titulo, 'Yellow');
    expect(musica.artista, 'Coldplay');
    expect(musica.album, 'Parachutes');
    expect(musica.capa, 'https://exemplo.com/capa-hq.jpg');
    expect(musica.tituloComArtista, 'Yellow — Coldplay');
    expect(parsearRespostaShazam('{"matches": []}'), isNull);
    expect(parsearRespostaShazam('[]'), isNull);
  });

  test('gera assinatura do Shazam e reamostra PCM de 44,1 kHz', () {
    final pcm = Uint8List(16000 * 2);
    final dados = ByteData.sublistView(pcm);
    for (var i = 0; i < 16000; i++) {
      dados.setInt16(i * 2, ((i % 200) - 100) * 200, Endian.little);
    }
    final assinatura = gerarAssinaturaShazam(pcm);
    expect(assinatura, startsWith('data:audio/vnd.shazam.sig;base64,'));
    final reamostrado = reamostrarPcm16(pcm, 44100, 16000);
    expect(reamostrado.length, lessThan(pcm.length));
    expect(reamostrado.length.isEven, isTrue);
  });

  test('lê faixas do Bandcamp e ignora entradas inválidas', () {
    const corpo = '''
    {
      "auto": {
        "results": [
          {
            "type": "t",
            "id": 3724332189,
            "name": "If You Say the Word &amp; More",
            "band_name": "Radiohead",
            "album_name": "KID A MNESIA",
            "item_url_path": "https://radiohead.bandcamp.com/track/if-you-say-the-word",
            "img": "https://f4.bcbits.com/img/3185643660_3.jpg"
          },
          {
            "type": "a",
            "id": 1,
            "name": "Álbum",
            "band_name": "Artista",
            "item_url_path": "https://artista.bandcamp.com/album/album",
            "img": "https://f4.bcbits.com/img/1_3.jpg"
          },
          {"type": "t", "id": 2, "name": "", "item_url_path": "https://x.bandcamp.com/track/y"},
          {
            "type": "t",
            "id": 3,
            "name": "Sem imagem",
            "band_name": "",
            "album_name": null,
            "url": "https://x.bandcamp.comhttps://x.bandcamp.com/track/sem-imagem"
          }
        ]
      }
    }
    ''';
    final faixas = parsearFaixasBandcamp(corpo);
    expect(faixas.length, 2);
    expect(faixas[0].id, '3724332189');
    expect(faixas[0].titulo, 'If You Say the Word & More');
    expect(faixas[0].artista, 'Radiohead');
    expect(faixas[0].album, 'KID A MNESIA');
    expect(faixas[0].capa, 'https://f4.bcbits.com/img/3185643660_10.jpg');
    expect(
      faixas[0].paginaUrl,
      'https://radiohead.bandcamp.com/track/if-you-say-the-word',
    );
    expect(
      faixas[0].tituloComArtista,
      'If You Say the Word & More — Radiohead',
    );
    expect(faixas[1].titulo, 'Sem imagem');
    expect(faixas[1].artista, '');
    expect(faixas[1].capa, '');
    expect(faixas[1].paginaUrl, 'https://x.bandcamp.com/track/sem-imagem');
    expect(parsearFaixasBandcamp('[]'), isEmpty);
    expect(parsearFaixasBandcamp('{"auto": {}}'), isEmpty);
  });

  test('extrai o stream MP3 da página do Bandcamp', () {
    const html = '''
    <div data-audiourl="{&quot;mp3-128&quot;:&quot;https://bandcamp.com/stream_redirect?enc=mp3-128&amp;track_id=1&amp;t=abc&quot;}"></div>
    ''';
    expect(
      extrairStreamBandcamp(html),
      'https://bandcamp.com/stream_redirect?enc=mp3-128&track_id=1&t=abc',
    );
    expect(extrairStreamBandcamp('<div></div>'), '');
  });

  test('lê faixas do SoundCloud e marca prévias de 30s', () {
    const corpo = '''
    {
      "collection": [
        {
          "kind": "track",
          "id": 2444399448,
          "title": "Faixa Completa",
          "full_duration": 268863,
          "duration": 268863,
          "streamable": true,
          "artwork_url": "https://i1.sndcdn.com/artworks-abc-large.png",
          "user": {"username": "Artista A"},
          "media": {"transcodings": [{"snipped": false, "url": "https://api-v2.soundcloud.com/media/x/hls"}]}
        },
        {
          "kind": "track",
          "id": 265069081,
          "title": "Só Prévia",
          "full_duration": 238640,
          "duration": 30000,
          "streamable": true,
          "artwork_url": "https://i1.sndcdn.com/artworks-xyz-t300x300.jpg",
          "user": null,
          "media": {"transcodings": [{"snipped": true, "url": "https://api-v2.soundcloud.com/media/y/progressive"}]}
        },
        {"kind": "playlist", "id": 1, "title": "Lista"},
        {"kind": "track", "id": 2, "title": "Sem stream", "streamable": false},
        {"kind": "track", "id": "", "title": "Sem id"}
      ]
    }
    ''';
    final faixas = parsearFaixasSoundCloud(corpo);
    expect(faixas.length, 2);
    expect(faixas[0].id, '2444399448');
    expect(faixas[0].titulo, 'Faixa Completa');
    expect(faixas[0].artista, 'Artista A');
    expect(faixas[0].duracaoSegundos, 268);
    expect(faixas[0].previa, isFalse);
    expect(faixas[0].capa, 'https://i1.sndcdn.com/artworks-abc-t500x500.png');
    expect(faixas[0].tituloComArtista, 'Faixa Completa — Artista A');
    expect(faixas[1].titulo, 'Só Prévia');
    expect(faixas[1].artista, '');
    expect(faixas[1].duracaoSegundos, 30);
    expect(faixas[1].previa, isTrue);
    expect(faixas[1].capa, 'https://i1.sndcdn.com/artworks-xyz-t500x500.jpg');
    expect(parsearFaixasSoundCloud('[]'), isEmpty);
    expect(parsearFaixasSoundCloud('{"collection": "erro"}'), isEmpty);
  });

  test('lê faixas do YouTube Music e ignora renderers inválidos', () {
    const corpo = '''
    {
      "contents": {
        "twoColumnSearchResultsRenderer": {
          "primaryContents": {
            "sectionListRenderer": {
              "contents": [
                {
                  "musicShelfRenderer": {
                    "contents": [
                      {
                        "musicResponsiveListItemRenderer": {
                          "playlistItemData": {"videoId": "K3B8-klo5xc"},
                          "thumbnail": {"musicThumbnailRenderer": {"thumbnail": {"thumbnails": [
                            {"url": "https://i.ytimg.com/vi/K3B8-klo5xc/hqdefault.jpg", "width": 400, "height": 225}
                          ]}}},
                          "flexColumns": [
                            {"musicResponsiveListItemFlexColumnRenderer": {"text": {"runs": [{"text": "Kesariya (Dance Mix)"}]}}},
                            {"musicResponsiveListItemFlexColumnRenderer": {"text": {"runs": [
                              {"text": "Sony Music India"},
                              {"text": " • "},
                              {"text": "Brahmastra"},
                              {"text": " • "},
                              {"text": "4:07"}
                            ]}}}
                          ]
                        }
                      },
                      {
                        "musicResponsiveListItemRenderer": {
                          "flexColumns": [
                            {"musicResponsiveListItemFlexColumnRenderer": {"text": {"runs": [{"text": "Sem id"}]}}}
                          ]
                        }
                      }
                    ]
                  }
                }
              ]
            }
          }
        }
      }
    }
    ''';
    final faixas = parsearFaixasYouTubeMusic(corpo);
    expect(faixas.length, 1);
    expect(faixas[0].id, 'K3B8-klo5xc');
    expect(faixas[0].titulo, 'Kesariya (Dance Mix)');
    expect(faixas[0].artista, 'Sony Music India');
    expect(faixas[0].album, 'Brahmastra');
    expect(faixas[0].duracaoSegundos, 247);
    expect(faixas[0].capa, 'https://i.ytimg.com/vi/K3B8-klo5xc/hqdefault.jpg');
    expect(
      faixas[0].tituloComArtista,
      'Kesariya (Dance Mix) — Sony Music India',
    );
    expect(parsearFaixasYouTubeMusic('{}'), isEmpty);
    expect(parsearFaixasYouTubeMusic('[]'), isEmpty);
  });

  test('escolhe o melhor áudio do player do YouTube Music', () {
    const corpo = '''
    {
      "playabilityStatus": {"status": "OK"},
      "streamingData": {
        "adaptiveFormats": [
          {"itag": 251, "mimeType": "audio/webm; codecs=opus", "bitrate": 136544, "url": "https://exemplo.com/251"},
          {"itag": 140, "mimeType": "audio/mp4; codecs=mp4a.40.2", "bitrate": 130677, "url": "https://exemplo.com/140"},
          {"itag": 137, "mimeType": "video/mp4", "bitrate": 2000000, "url": "https://exemplo.com/video"}
        ]
      }
    }
    ''';
    expect(extrairAudioYouTube(corpo), 'https://exemplo.com/140');
    expect(extrairAudioYouTube('{"streamingData": {}}'), '');
    expect(extrairAudioYouTube('[]'), '');
  });

  test('lê a próxima página do SoundCloud e mapeia filtros', () {
    expect(
      parsearProximaSoundCloud(
        '{"next_href": "https://api-v2.soundcloud.com/search/tracks?offset=30"}',
      ),
      'https://api-v2.soundcloud.com/search/tracks?offset=30',
    );
    expect(parsearProximaSoundCloud('{"collection": []}'), isNull);
    expect(parsearProximaSoundCloud('{"next_href": null}'), isNull);
    expect(idiomaConteudo('hi'), 'hindi');
    expect(idiomaConteudo('pt'), 'portuguese');
    expect(idiomaConteudo('xx'), '');
    expect(idiomaConteudo('en'), 'english');
    final filtros = Filtros();
    expect(filtros.vazio, isTrue);
    filtros.genero = 'rock';
    final copia = Filtros.copia(filtros);
    expect(copia.eIgual(filtros), isTrue);
    copia.ano = '2024';
    expect(copia.eIgual(filtros), isFalse);
    expect(filtros.vazio, isFalse);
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
    'Mostra o estado vazio e as abas de conteúdo',
    (tester) async {
      await tester.pumpWidget(const JamPlayerApp());

      expect(find.text('JamPlayer'), findsOneWidget);
      expect(find.textContaining('Nenhuma música ainda.'), findsOneWidget);
      expect(find.text('Adicionar músicas'), findsOneWidget);
      expect(find.text('Arquivos'), findsOneWidget);
      expect(find.text('Rádio'), findsOneWidget);
      expect(find.text('Audius'), findsOneWidget);
      expect(find.text('Podcast'), findsOneWidget);
      expect(find.text('Acervo'), findsOneWidget);
      expect(find.text('Bandcamp'), findsOneWidget);
      expect(find.text('SoundCloud'), findsOneWidget);
      expect(find.text('YouTube Music'), findsOneWidget);
      expect(find.text('AI-Music'), findsOneWidget);
      expect(find.text('Reconhecer'), findsOneWidget);
      expect(
        iaIdiomasLetra.map((idioma) => idioma.$1),
        [
          'Brazilian Portuguese',
          'American English',
          'Swedish',
          'Spanish',
          'French',
          'Italian',
        ],
      );
      expect(find.byTooltip('Configurações'), findsOneWidget);
      expect(find.byTooltip('Buscar'), findsNothing);
    },
  );

  testWidgets(
    'Troca o idioma para inglês e mostra o botão de busca como ícone',
    (tester) async {
      await tester.pumpWidget(const JamPlayerApp());

      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Idioma do aplicativo'), findsOneWidget);
      expect(find.text('Filtros de conteúdo'), findsOneWidget);

      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('App language'), findsOneWidget);

      await tester.tap(find.text('Apply filters'));
      await tester.pumpAndSettle();

      expect(find.text('Arquivos'), findsNothing);
      expect(find.text('Files'), findsOneWidget);
      expect(find.text('Radio'), findsOneWidget);
      expect(find.text('Add music'), findsOneWidget);
      expect(find.byTooltip('Settings'), findsOneWidget);
    },
  );
}
