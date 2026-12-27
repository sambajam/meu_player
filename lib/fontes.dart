import 'dart:convert';
import 'dart:io';

import 'package:xml/xml.dart';

const String radioBrowserUrl =
    'https://de1.api.radio-browser.info/json/stations/search';
const String audiusApiUrl = 'https://api.audius.co/v1';
const String audiusAppName = 'JamPlayer';
const String itunesSearchUrl = 'https://itunes.apple.com/search';
const String archiveSearchUrl = 'https://archive.org/advancedsearch.php';
const String archiveMetadataUrl = 'https://archive.org/metadata';
const String archiveDownloadUrl = 'https://archive.org/download';
const String jioSaavnApiUrl = 'https://saavnx.vercel.app';
const String jioSaavnBuscaUrl = '$jioSaavnApiUrl/api/search/songs';
const List<String> jioSaavnEspelhos = [
  'https://saavnx.vercel.app',
  'https://saavn.sumit.co',
];
const String jioSaavnTermoDestaque = 'top hits';
const String bandcampBuscaUrl =
    'https://bandcamp.com/api/bcsearch_public_api/1/autocomplete_elastic';
const String bandcampTermoDestaque = 'indie';
const String soundCloudBaseUrl = 'https://soundcloud.com';
const String soundCloudApiUrl = 'https://api-v2.soundcloud.com';
const String soundCloudTermoDestaque = 'lofi';
const String youtubeMusicBuscaUrl =
    'https://music.youtube.com/youtubei/v1/search';
const String youtubeMusicPlayerUrl =
    'https://www.youtube.com/youtubei/v1/player';
const String youtubeMusicTermoDestaque = 'top hits';
const String youtubeMusicClientVersion = '1.20240101.00.00';
const String youtubeMusicSongsParams = 'EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D';
const String youtubeIosClientVersion = '20.10.4';
const String youtubeIosUserAgent =
    'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_2_1 like '
    'Mac OS X;) ';
const String youtubeVrClientVersion = '1.60.19';
const String youtubeVrUserAgent =
    'com.google.android.apps.youtube.vr.oculus/1.60.19 '
    '(Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip';
const String userAgentApp = 'JamPlayer/1.0';
const String userAgentNavegador =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) '
    'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36';

String _decodificarEntidades(String texto) => texto
    .replaceAll('&quot;', '"')
    .replaceAll('&#039;', "'")
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>');

String _texto(Object? valor) {
  if (valor == null) return '';
  if (valor is List) {
    return valor
        .map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .join(', ');
  }
  return valor.toString().trim();
}

String _primeiroTexto(XmlElement elemento, String nome) {
  final lista = elemento.findElements(nome);
  if (lista.isEmpty) return '';
  return lista.first.innerText.trim();
}

class Musica {
  Musica({required this.caminho, required this.titulo});

  final String caminho;
  final String titulo;

  factory Musica.doArquivo(String caminho) {
    final nome = caminho.split(Platform.pathSeparator).last;
    final ponto = nome.lastIndexOf('.');
    final titulo = ponto > 0 ? nome.substring(0, ponto) : nome;
    return Musica(caminho: caminho, titulo: titulo);
  }
}

class Estacao {
  Estacao({
    required this.nome,
    required this.url,
    required this.tags,
    required this.pais,
    required this.favicon,
  });

  final String nome;
  final String url;
  final String tags;
  final String pais;
  final String favicon;
}

List<Estacao> parsearEstacoes(String corpo) {
  final dados = jsonDecode(corpo);
  if (dados is! List) return [];
  final estacoes = <Estacao>[];
  for (final item in dados) {
    if (item is! Map) continue;
    final nome = (item['name'] ?? '').toString().trim();
    final resolvida = (item['url_resolved'] ?? '').toString().trim();
    final url = resolvida.isNotEmpty
        ? resolvida
        : (item['url'] ?? '').toString().trim();
    if (nome.isEmpty || url.isEmpty) continue;
    if (!url.startsWith('http')) continue;
    estacoes.add(
      Estacao(
        nome: nome,
        url: url,
        tags: (item['tags'] ?? '').toString().trim(),
        pais: (item['country'] ?? '').toString().trim(),
        favicon: (item['favicon'] ?? '').toString().trim(),
      ),
    );
  }
  return estacoes;
}

class FaixaAudius {
  FaixaAudius({
    required this.id,
    required this.titulo,
    required this.artista,
    required this.duracaoSegundos,
    required this.capa,
  });

  final String id;
  final String titulo;
  final String artista;
  final int duracaoSegundos;
  final String capa;

  String get tituloComArtista =>
      artista.isEmpty ? titulo : '$titulo — $artista';

  Duration get duracao => Duration(seconds: duracaoSegundos);
}

List<FaixaAudius> parsearFaixasAudius(String corpo) {
  final dados = jsonDecode(corpo);
  if (dados is! Map) return [];
  final lista = dados['data'];
  if (lista is! List) return [];
  final faixas = <FaixaAudius>[];
  for (final item in lista) {
    if (item is! Map) continue;
    final id = (item['id'] ?? '').toString().trim();
    final titulo = (item['title'] ?? '').toString().trim();
    if (id.isEmpty || titulo.isEmpty) continue;
    if (item['is_available'] == false) continue;
    final usuario = item['user'];
    final artista = usuario is Map
        ? (usuario['name'] ?? '').toString().trim()
        : '';
    final arte = item['artwork'];
    var capa = '';
    if (arte is Map) {
      capa = (arte['480x480'] ?? arte['150x150'] ?? '').toString().trim();
    }
    final duracaoBruta = item['duration'];
    final duracao = duracaoBruta is num
        ? duracaoBruta.toInt()
        : int.tryParse('$duracaoBruta') ?? 0;
    faixas.add(
      FaixaAudius(
        id: id,
        titulo: titulo,
        artista: artista,
        duracaoSegundos: duracao < 0 ? 0 : duracao,
        capa: capa.startsWith('http') ? capa : '',
      ),
    );
  }
  return faixas;
}

String urlAudiusStream(String id) =>
    '$audiusApiUrl/tracks/$id/stream?app_name=$audiusAppName';

class FaixaJioSaavn {
  FaixaJioSaavn({
    required this.id,
    required this.titulo,
    required this.artista,
    required this.duracaoSegundos,
    required this.capa,
    required this.url,
  });

  final String id;
  final String titulo;
  final String artista;
  final int duracaoSegundos;
  final String capa;
  final String url;

  String get tituloComArtista =>
      artista.isEmpty ? titulo : '$titulo — $artista';

  Duration get duracao => Duration(seconds: duracaoSegundos);
}

String _escolherCapa(Map item) {
  final imagens = item['image'];
  if (imagens is String && imagens.startsWith('http')) return imagens.trim();
  if (imagens is! List) return '';
  var capa = '';
  for (final imagem in imagens) {
    if (imagem is! Map) continue;
    final url = _texto(imagem['url']);
    if (!url.startsWith('http')) continue;
    final qualidade = _texto(imagem['quality']);
    if (capa.isEmpty || qualidade == '500x500') capa = url;
  }
  return capa;
}

String _escolherDownload(Map item) {
  final fontes = item['downloadUrl'] ?? item['downloadUrls'];
  final lista = fontes is List ? fontes : (fontes is Map ? [fontes] : const []);
  var url = '';
  for (final fonte in lista) {
    if (fonte is! Map) continue;
    final endereco = _texto(fonte['url']);
    if (!endereco.startsWith('http')) continue;
    final qualidade = _texto(fonte['quality']).toLowerCase();
    if (url.isEmpty || qualidade == '320kbps') url = endereco;
  }
  return url;
}

List<FaixaJioSaavn> parsearFaixasJioSaavn(String corpo) {
  final dados = jsonDecode(corpo);
  if (dados is! Map) return [];
  final data = dados['data'];
  if (data is! Map) return [];
  final lista = data['results'];
  if (lista is! List) return [];
  final faixas = <FaixaJioSaavn>[];
  for (final item in lista) {
    if (item is! Map) continue;
    final id = _texto(item['id']);
    final titulo = _decodificarEntidades(_texto(item['name'] ?? item['title']));
    final url = _escolherDownload(item);
    if (id.isEmpty || titulo.isEmpty || url.isEmpty) continue;
    final artistas = item['artists'];
    final primarios = artistas is Map ? artistas['primary'] : null;
    final nomes = <String>[];
    if (primarios is List) {
      for (final artista in primarios) {
        if (artista is! Map) continue;
        final nome = _decodificarEntidades(_texto(artista['name']));
        if (nome.isNotEmpty) nomes.add(nome);
      }
    }
    final duracaoBruta = item['duration'];
    final duracao = duracaoBruta is num
        ? duracaoBruta.toInt()
        : int.tryParse('$duracaoBruta') ?? 0;
    faixas.add(
      FaixaJioSaavn(
        id: id,
        titulo: titulo,
        artista: nomes.join(', '),
        duracaoSegundos: duracao < 0 ? 0 : duracao,
        capa: _escolherCapa(item),
        url: url,
      ),
    );
  }
  return faixas;
}

class FaixaBandcamp {
  FaixaBandcamp({
    required this.id,
    required this.titulo,
    required this.artista,
    required this.album,
    required this.capa,
    required this.paginaUrl,
  });

  final String id;
  final String titulo;
  final String artista;
  final String album;
  final String capa;
  final String paginaUrl;

  String get tituloComArtista =>
      artista.isEmpty ? titulo : '$titulo — $artista';
}

List<FaixaBandcamp> parsearFaixasBandcamp(String corpo) {
  final dados = jsonDecode(corpo);
  if (dados is! Map) return [];
  final auto = dados['auto'];
  final lista = auto is Map ? auto['results'] : null;
  if (lista is! List) return [];
  final faixas = <FaixaBandcamp>[];
  for (final item in lista) {
    if (item is! Map) continue;
    if (_texto(item['type']) != 't') continue;
    final titulo = _decodificarEntidades(_texto(item['name']));
    if (titulo.isEmpty) continue;
    var pagina = _texto(item['item_url_path']);
    if (pagina.isEmpty) pagina = _texto(item['url']);
    final duplo = pagina.lastIndexOf('https://');
    if (duplo > 0) pagina = pagina.substring(duplo);
    if (!pagina.startsWith('http')) continue;
    final id = _texto(item['id']);
    var capa = _texto(item['img']);
    if (capa.startsWith('http')) {
      capa = capa.replaceAll('_3.jpg', '_10.jpg');
    }
    faixas.add(
      FaixaBandcamp(
        id: id.isNotEmpty ? id : pagina,
        titulo: titulo,
        artista: _texto(item['band_name']),
        album: _texto(item['album_name']),
        capa: capa.startsWith('http') ? capa : '',
        paginaUrl: pagina,
      ),
    );
  }
  return faixas;
}

class FaixaSoundCloud {
  FaixaSoundCloud({
    required this.id,
    required this.titulo,
    required this.artista,
    required this.duracaoSegundos,
    required this.capa,
    required this.previa,
  });

  final String id;
  final String titulo;
  final String artista;
  final int duracaoSegundos;
  final String capa;
  final bool previa;

  String get tituloComArtista =>
      artista.isEmpty ? titulo : '$titulo — $artista';

  Duration get duracao => Duration(seconds: duracaoSegundos);
}

String _capaSoundCloud(Object? arte) {
  var url = _texto(arte);
  if (!url.startsWith('http')) return '';
  url = url.replaceAll('-large.', '-t500x500.');
  url = url.replaceAll('-t300x300.', '-t500x500.');
  return url;
}

List<FaixaSoundCloud> parsearFaixasSoundCloud(String corpo) {
  final dados = jsonDecode(corpo);
  if (dados is! Map) return [];
  final lista = dados['collection'];
  if (lista is! List) return [];
  final faixas = <FaixaSoundCloud>[];
  for (final item in lista) {
    if (item is! Map) continue;
    final tipo = _texto(item['kind']);
    if (tipo.isNotEmpty && tipo != 'track') continue;
    if (item['streamable'] == false) continue;
    final id = _texto(item['id']);
    final titulo = _decodificarEntidades(_texto(item['title']));
    if (id.isEmpty || titulo.isEmpty) continue;
    final usuario = item['user'];
    final artista = usuario is Map ? _texto(usuario['username']) : '';
    final media = item['media'];
    final transcodings = media is Map ? media['transcodings'] : null;
    var temCompleta = false;
    if (transcodings is List) {
      for (final transcoding in transcodings) {
        if (transcoding is Map && transcoding['snipped'] != true) {
          temCompleta = true;
          break;
        }
      }
    }
    final duracaoBruta = temCompleta
        ? (item['full_duration'] ?? item['duration'])
        : item['duration'];
    final duracaoMs = duracaoBruta is num
        ? duracaoBruta.toInt()
        : int.tryParse('$duracaoBruta') ?? 0;
    final duracao = duracaoMs ~/ 1000;
    faixas.add(
      FaixaSoundCloud(
        id: id,
        titulo: titulo,
        artista: artista,
        duracaoSegundos: duracao < 0 ? 0 : duracao,
        capa: _capaSoundCloud(item['artwork_url']),
        previa: !temCompleta,
      ),
    );
  }
  return faixas;
}

class Podcast {
  Podcast({
    required this.id,
    required this.titulo,
    required this.artista,
    required this.feedUrl,
    required this.capa,
  });

  final String id;
  final String titulo;
  final String artista;
  final String feedUrl;
  final String capa;
}

List<Podcast> parsearPodcasts(String corpo) {
  final dados = jsonDecode(corpo);
  if (dados is! Map) return [];
  final lista = dados['results'];
  if (lista is! List) return [];
  final podcasts = <Podcast>[];
  for (final item in lista) {
    if (item is! Map) continue;
    final titulo = _texto(item['collectionName']);
    final feedUrl = _texto(item['feedUrl']);
    if (titulo.isEmpty || !feedUrl.startsWith('http')) continue;
    final id = _texto(item['collectionId']);
    final capa = _texto(item['artworkUrl600'] ?? item['artworkUrl100'] ?? '');
    podcasts.add(
      Podcast(
        id: id.isNotEmpty ? id : feedUrl,
        titulo: titulo,
        artista: _texto(item['artistName']),
        feedUrl: feedUrl,
        capa: capa.startsWith('http') ? capa : '',
      ),
    );
  }
  return podcasts;
}

String extrairStreamBandcamp(String html) {
  final padrao = RegExp(r'data-audiourl="([^"]+)"');
  for (final encontrado in padrao.allMatches(html)) {
    final texto = encontrado
        .group(1)!
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&');
    try {
      final dados = jsonDecode(texto);
      if (dados is Map) {
        final url = _texto(dados['mp3-128']);
        if (url.startsWith('http')) return url;
      }
    } catch (_) {
      continue;
    }
  }
  return '';
}

class EpisodioPodcast {
  EpisodioPodcast({
    required this.titulo,
    required this.url,
    required this.duracaoSegundos,
    required this.capa,
  });

  final String titulo;
  final String url;
  final int duracaoSegundos;
  final String capa;

  Duration get duracao => Duration(seconds: duracaoSegundos);
}

int parsearDuracaoEmSegundos(String texto) {
  final limpo = texto.trim();
  if (limpo.isEmpty) return 0;
  if (limpo.contains(':')) {
    final partes = limpo
        .split(':')
        .map((parte) => int.tryParse(parte.trim()) ?? 0)
        .toList();
    var total = 0;
    for (final parte in partes) {
      total = total * 60 + parte;
    }
    return total;
  }
  final numero = double.tryParse(limpo);
  if (numero == null || numero < 0) return 0;
  return numero.round();
}

List<EpisodioPodcast> parsearEpisodiosRss(
  String corpo, {
  String capaPadrao = '',
}) {
  final documento = XmlDocument.parse(corpo);
  var capaCanal = capaPadrao.startsWith('http') ? capaPadrao : '';
  final canais = documento.findAllElements('channel');
  if (canais.isNotEmpty) {
    final imagens = canais.first.findElements('itunes:image');
    if (imagens.isNotEmpty) {
      final href = imagens.first.getAttribute('href')?.trim() ?? '';
      if (href.startsWith('http')) capaCanal = href;
    }
  }
  final episodios = <EpisodioPodcast>[];
  for (final item in documento.findAllElements('item')) {
    final titulo = _primeiroTexto(item, 'title');
    final enclosures = item.findElements('enclosure');
    if (enclosures.isEmpty) continue;
    final enclosure = enclosures.first;
    final url = enclosure.getAttribute('url')?.trim() ?? '';
    if (url.isEmpty || !url.startsWith('http')) continue;
    final tipo = enclosure.getAttribute('type')?.trim().toLowerCase() ?? '';
    if (tipo.isNotEmpty &&
        !tipo.startsWith('audio') &&
        tipo != 'application/octet-stream') {
      continue;
    }
    if (titulo.isEmpty) continue;
    var capa = capaCanal;
    final imagens = item.findElements('itunes:image');
    if (imagens.isNotEmpty) {
      final href = imagens.first.getAttribute('href')?.trim() ?? '';
      if (href.startsWith('http')) capa = href;
    }
    episodios.add(
      EpisodioPodcast(
        titulo: titulo,
        url: url,
        duracaoSegundos: parsearDuracaoEmSegundos(
          _primeiroTexto(item, 'itunes:duration'),
        ),
        capa: capa,
      ),
    );
  }
  return episodios;
}

class ItemAcervo {
  ItemAcervo({required this.id, required this.titulo, required this.criador});

  final String id;
  final String titulo;
  final String criador;

  String get capa => 'https://archive.org/services/img/$id';
}

List<ItemAcervo> parsearItensAcervo(String corpo) {
  final dados = jsonDecode(corpo);
  if (dados is! Map) return [];
  final resposta = dados['response'];
  if (resposta is! Map) return [];
  final docs = resposta['docs'];
  if (docs is! List) return [];
  final itens = <ItemAcervo>[];
  for (final item in docs) {
    if (item is! Map) continue;
    final id = _texto(item['identifier']);
    if (id.isEmpty) continue;
    final titulo = _texto(item['title']);
    itens.add(
      ItemAcervo(
        id: id,
        titulo: titulo.isEmpty ? id : titulo,
        criador: _texto(item['creator']),
      ),
    );
  }
  return itens;
}

class FaixaAcervo {
  FaixaAcervo({
    required this.idItem,
    required this.nomeArquivo,
    required this.titulo,
    required this.artista,
    required this.duracaoSegundos,
    required this.ordem,
  });

  final String idItem;
  final String nomeArquivo;
  final String titulo;
  final String artista;
  final int duracaoSegundos;
  final int ordem;

  String get url => urlFaixaAcervo(idItem, nomeArquivo);

  Duration get duracao => Duration(seconds: duracaoSegundos);
}

String urlFaixaAcervo(String idItem, String nomeArquivo) {
  final id = Uri.encodeComponent(idItem);
  final caminho = nomeArquivo.split('/').map(Uri.encodeComponent).join('/');
  return '$archiveDownloadUrl/$id/$caminho';
}

List<FaixaAcervo> parsearFaixasAcervo(String corpo, {required String idItem}) {
  final dados = jsonDecode(corpo);
  if (dados is! Map) return [];
  final arquivos = dados['files'];
  if (arquivos is! List) return [];
  final faixas = <FaixaAcervo>[];
  for (var i = 0; i < arquivos.length; i++) {
    final arquivo = arquivos[i];
    if (arquivo is! Map) continue;
    final nome = _texto(arquivo['name']);
    if (nome.isEmpty) continue;
    final formato = _texto(arquivo['format']).toLowerCase();
    if (!nome.toLowerCase().endsWith('.mp3')) continue;
    if (!formato.contains('mp3')) continue;
    var titulo = _texto(arquivo['title']);
    if (titulo.isEmpty) {
      titulo = nome
          .split('/')
          .last
          .replaceAll(RegExp(r'\.mp3$', caseSensitive: false), '');
    }
    final track = int.tryParse(_texto(arquivo['track']).split('/').first);
    faixas.add(
      FaixaAcervo(
        idItem: idItem,
        nomeArquivo: nome,
        titulo: titulo,
        artista: _texto(arquivo['artist']),
        duracaoSegundos: parsearDuracaoEmSegundos(_texto(arquivo['length'])),
        ordem: track ?? (i + 1),
      ),
    );
  }
  faixas.sort((a, b) => a.ordem.compareTo(b.ordem));
  return faixas;
}

String formatarDuracao(Duration? duracao) {
  if (duracao == null || duracao.isNegative) return '0:00';
  final minutos = duracao.inMinutes;
  final segundos = duracao.inSeconds.remainder(60);
  return '$minutos:${segundos.toString().padLeft(2, '0')}';
}

class FaixaYouTubeMusic {
  FaixaYouTubeMusic({
    required this.id,
    required this.titulo,
    required this.artista,
    required this.album,
    required this.duracaoSegundos,
    required this.capa,
  });

  final String id;
  final String titulo;
  final String artista;
  final String album;
  final int duracaoSegundos;
  final String capa;

  String get tituloComArtista =>
      artista.isEmpty ? titulo : '$titulo — $artista';

  Duration get duracao => Duration(seconds: duracaoSegundos);
}

String _textoColunaYouTube(Object? coluna) {
  if (coluna is! Map) return '';
  final conteudo = coluna['musicResponsiveListItemFlexColumnRenderer'];
  if (conteudo is! Map) return '';
  final texto = conteudo['text'];
  if (texto is! Map) return '';
  final runs = texto['runs'];
  if (runs is List) {
    return runs
        .whereType<Map>()
        .map((run) => _texto(run['text']))
        .where((parte) => parte.isNotEmpty)
        .join();
  }
  return _texto(texto['simpleText']);
}

FaixaYouTubeMusic? _lerFaixaYouTube(Map renderer) {
  final colunas = renderer['flexColumns'];
  final titulo = colunas is List && colunas.isNotEmpty
      ? _textoColunaYouTube(colunas[0])
      : '';
  if (titulo.isEmpty) return null;
  var id = '';
  final dadosItem = renderer['playlistItemData'];
  if (dadosItem is Map) id = _texto(dadosItem['videoId']);
  if (id.isEmpty) {
    final encontrado = RegExp(
      r'"videoId":"([A-Za-z0-9_-]{11})"',
    ).firstMatch(jsonEncode(renderer));
    if (encontrado != null) id = encontrado.group(1) ?? '';
  }
  if (id.isEmpty) return null;
  final detalhes = <String>[];
  if (colunas is List && colunas.length > 1) {
    final segunda = _textoColunaYouTube(colunas[1]);
    detalhes.addAll(
      segunda
          .split('•')
          .map((parte) => parte.trim())
          .where((parte) => parte.isNotEmpty),
    );
  }
  var duracao = 0;
  String artista = '';
  String album = '';
  for (final parte in detalhes) {
    if (RegExp(r'^\d+(\.?:\d+)+$').hasMatch(parte)) {
      duracao = parsearDuracaoEmSegundos(parte);
      continue;
    }
    if (artista.isEmpty) {
      artista = parte;
    } else if (album.isEmpty) {
      album = parte;
    }
  }
  var capa = '';
  final thumbnail = renderer['thumbnail'];
  if (thumbnail is Map) {
    final musicThumb = thumbnail['musicThumbnailRenderer'];
    if (musicThumb is Map) {
      final thumb = musicThumb['thumbnail'];
      final thumbnails = thumb is Map ? thumb['thumbnails'] : null;
      if (thumbnails is List) {
        for (final item in thumbnails) {
          if (item is! Map) continue;
          final url = _texto(item['url']);
          if (url.startsWith('http')) capa = url;
        }
      }
    }
  }
  if (capa.isEmpty) capa = 'https://i.ytimg.com/vi/$id/hqdefault.jpg';
  return FaixaYouTubeMusic(
    id: id,
    titulo: titulo,
    artista: artista,
    album: album,
    duracaoSegundos: duracao,
    capa: capa,
  );
}

List<FaixaYouTubeMusic> parsearFaixasYouTubeMusic(String corpo) {
  final dados = jsonDecode(corpo);
  final faixas = <FaixaYouTubeMusic>[];
  final vistos = <String>{};
  void visitar(Object? no) {
    if (no is Map) {
      final renderer = no['musicResponsiveListItemRenderer'];
      if (renderer is Map) {
        final faixa = _lerFaixaYouTube(renderer);
        if (faixa != null && vistos.add(faixa.id)) faixas.add(faixa);
        return;
      }
      for (final valor in no.values) {
        visitar(valor);
      }
    } else if (no is List) {
      for (final valor in no) {
        visitar(valor);
      }
    }
  }

  visitar(dados);
  return faixas;
}

String extrairAudioYouTube(String corpo) {
  final dados = jsonDecode(corpo);
  if (dados is! Map) return '';
  final streaming = dados['streamingData'];
  if (streaming is! Map) return '';
  final candidatos = <(int, String)>[];
  void considerar(Object? lista) {
    if (lista is! List) return;
    for (final item in lista) {
      if (item is! Map) continue;
      final mime = _texto(item['mimeType']);
      if (!mime.startsWith('audio/')) continue;
      final url = _texto(item['url']);
      if (!url.startsWith('http')) continue;
      final itag = item['itag'] is num ? (item['itag'] as num).toInt() : 0;
      final bitrate = item['bitrate'] is num
          ? (item['bitrate'] as num).toInt()
          : 0;
      var pontuacao = bitrate ~/ 1000;
      if (mime.contains('mp4')) pontuacao += 500;
      if (itag == 140) pontuacao += 1000;
      candidatos.add((pontuacao, url));
    }
  }

  considerar(streaming['adaptiveFormats']);
  considerar(streaming['formats']);
  if (candidatos.isEmpty) return '';
  candidatos.sort((a, b) => b.$1.compareTo(a.$1));
  return candidatos.first.$2;
}

String? parsearProximaSoundCloud(String corpo) {
  final dados = jsonDecode(corpo);
  if (dados is! Map) return null;
  final proxima = _texto(dados['next_href']);
  if (!proxima.startsWith('http')) return null;
  return proxima;
}

String idiomaJioSaavn(String codigo) {
  const mapa = <String, String>{
    'pt': 'portuguese',
    'en': 'english',
    'hi': 'hindi',
    'es': 'spanish',
    'fr': 'french',
    'de': 'german',
    'it': 'italian',
    'ja': 'japanese',
    'ko': 'korean',
    'ar': 'arabic',
    'bn': 'bengali',
    'ta': 'tamil',
    'te': 'telugu',
    'pa': 'punjabi',
  };
  return mapa[codigo] ?? '';
}

String idiomaRadioBrowser(String codigo) {
  const mapa = <String, String>{
    'pt': 'portuguese',
    'en': 'english',
    'hi': 'hindi',
    'es': 'spanish',
    'fr': 'french',
    'de': 'german',
    'it': 'italian',
    'ja': 'japanese',
    'ko': 'korean',
    'ar': 'arabic',
  };
  return mapa[codigo] ?? '';
}

class Filtros {
  String regiao = '';
  String idioma = '';
  String genero = '';
  String ano = '';

  Filtros();

  Filtros.copia(Filtros outro)
    : regiao = outro.regiao,
      idioma = outro.idioma,
      genero = outro.genero,
      ano = outro.ano;

  bool get vazio =>
      regiao.isEmpty && idioma.isEmpty && genero.isEmpty && ano.isEmpty;

  bool eIgual(Filtros outro) =>
      regiao == outro.regiao &&
      idioma == outro.idioma &&
      genero == outro.genero &&
      ano == outro.ano;
}
