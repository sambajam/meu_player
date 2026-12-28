import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'fontes.dart';
import 'ia_musica.dart';
import 'reconhecimento.dart';
import 'textos.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.sambajam.meu_player.channel.audio',
    androidNotificationChannelName: 'Reprodução de áudio',
    androidNotificationOngoing: true,
  );
  runApp(const JamPlayerApp());
}

enum FonteMidia {
  nenhuma,
  arquivo,
  radio,
  audius,
  podcast,
  acervo,
  bandcamp,
  soundcloud,
  youtubeMusic,
  ia,
}

const int _limitePagina = 30;

const List<(String, String, String)> _opcoesRegiao = [
  ('BR', 'Brasil', 'Brazil'),
  ('US', 'Estados Unidos', 'United States'),
  ('GB', 'Reino Unido', 'United Kingdom'),
  ('PT', 'Portugal', 'Portugal'),
  ('ES', 'Espanha', 'Spain'),
  ('MX', 'México', 'Mexico'),
  ('AR', 'Argentina', 'Argentina'),
  ('FR', 'França', 'France'),
  ('DE', 'Alemanha', 'Germany'),
  ('IT', 'Itália', 'Italy'),
  ('IN', 'Índia', 'India'),
  ('JP', 'Japão', 'Japan'),
  ('KR', 'Coreia do Sul', 'South Korea'),
  ('CA', 'Canadá', 'Canada'),
  ('AU', 'Austrália', 'Australia'),
];

const List<(String, String, String)> _opcoesIdioma = [
  ('pt', 'Português', 'Portuguese'),
  ('en', 'Inglês', 'English'),
  ('es', 'Espanhol', 'Spanish'),
  ('hi', 'Híndi', 'Hindi'),
  ('fr', 'Francês', 'French'),
  ('de', 'Alemão', 'German'),
  ('it', 'Italiano', 'Italian'),
  ('ja', 'Japonês', 'Japanese'),
  ('ko', 'Coreano', 'Korean'),
  ('ar', 'Árabe', 'Arabic'),
];

const List<(String, String, String)> _opcoesGenero = [
  ('pop', 'Pop', 'Pop'),
  ('rock', 'Rock', 'Rock'),
  ('hip-hop', 'Hip-hop', 'Hip-hop'),
  ('electronic', 'Eletrônica', 'Electronic'),
  ('jazz', 'Jazz', 'Jazz'),
  ('classical', 'Clássica', 'Classical'),
  ('indie', 'Indie', 'Indie'),
  ('lofi', 'Lo-fi', 'Lo-fi'),
  ('sertanejo', 'Sertanejo', 'Sertanejo'),
  ('mpb', 'MPB', 'MPB'),
  ('bollywood', 'Bollywood', 'Bollywood'),
  ('metal', 'Metal', 'Metal'),
  ('reggae', 'Reggae', 'Reggae'),
  ('blues', 'Blues', 'Blues'),
  ('funk', 'Funk', 'Funk'),
];

Future<Letras?> buscarLetras(String titulo, String artista) async {
  final limpoTitulo = titulo.trim();
  if (limpoTitulo.isEmpty) return null;
  final limpoArtista = artista.trim();
  const cabecalhos = {'User-Agent': userAgentLetras};
  Future<List<Letras>> procurar(Map<String, String> parametros) async {
    final uri = Uri.parse(
      lrclibBuscaUrl,
    ).replace(queryParameters: parametros);
    final resposta = await http.get(uri, headers: cabecalhos);
    if (resposta.statusCode != 200) return [];
    return parsearLetrasLrclib(resposta.body);
  }

  final parametros = <String, String>{'track_name': limpoTitulo};
  if (limpoArtista.isNotEmpty) parametros['artist_name'] = limpoArtista;
  var lista = await procurar(parametros);
  if (lista.isEmpty) {
    lista = await procurar({
      'q': [limpoArtista, limpoTitulo]
          .where((parte) => parte.isNotEmpty)
          .join(' '),
    });
  }
  if (lista.isNotEmpty) return lista.first;
  if (limpoArtista.isNotEmpty) {
    try {
      final resposta = await http.get(
        Uri.parse(
          '$lyricsOvhUrl/${Uri.encodeComponent(limpoArtista)}/'
          '${Uri.encodeComponent(limpoTitulo)}',
        ),
        headers: cabecalhos,
      );
      if (resposta.statusCode == 200) {
        final texto = parsearLetraLyricsOvh(resposta.body);
        if (texto.isNotEmpty) return Letras(texto: texto);
      }
    } catch (_) {
      // Sem letra na segunda fonte.
    }
  }
  return null;
}

class JamPlayerApp extends StatelessWidget {
  const JamPlayerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JamPlayer',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const PlayerPage(),
    );
  }
}

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key});

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  final AudioPlayer _player = AudioPlayer();
  final List<Musica> _musicas = [];
  final List<Estacao> _estacoes = [];
  final List<FaixaAudius> _faixasAudius = [];
  final List<FaixaBandcamp> _faixasBandcamp = [];
  final List<FaixaSoundCloud> _faixasSoundCloud = [];
  final List<FaixaYouTubeMusic> _faixasYouTubeMusic = [];
  final TextEditingController _buscaController = TextEditingController();
  final TextEditingController _buscaAudiusController = TextEditingController();
  final TextEditingController _buscaPodcastController = TextEditingController();
  final TextEditingController _buscaAcervoController = TextEditingController();
  final TextEditingController _buscaBandcampController =
      TextEditingController();
  final TextEditingController _buscaSoundCloudController =
      TextEditingController();
  final TextEditingController _buscaYouTubeMusicController =
      TextEditingController();

  // Letras.
  final Map<String, Letras?> _cacheLetras = {};

  // Reconhecedor de música.
  final ReconhecedorMusica _reconhecedor = ReconhecedorMusica();
  bool _ouvindo = false;
  bool _identificando = false;
  MusicaReconhecida? _reconhecida;
  String? _erroReconhecer;

  // AI-Music.
  final TextEditingController _iaEstiloController = TextEditingController();
  final TextEditingController _iaLetrasController = TextEditingController();
  final TextEditingController _iaConceitoController = TextEditingController();
  bool _iaCover = false;
  bool _iaInstrumental = false;
  bool _iaAcapela = false;
  String _iaIdiomaLetra = 'Brazilian Portuguese';
  String _iaModo = 'full';
  String _iaArquivoOrigem = '';
  IaAnaliseFonte? _iaAnalise;
  bool _iaGerandoMusica = false;
  bool _iaGerandoLetra = false;
  bool _iaAnalisando = false;
  String _iaStatus = '';
  String? _iaErro;
  final List<(String, String)> _iaResultados = [];

  final List<Podcast> _podcasts = [];
  Podcast? _podcastAberto;
  final List<EpisodioPodcast> _episodios = [];

  final List<ItemAcervo> _itensAcervo = [];
  ItemAcervo? _itemAcervoAberto;
  final List<FaixaAcervo> _faixasAcervo = [];

  int _aba = 0;
  FonteMidia _fonte = FonteMidia.nenhuma;
  int? _indiceAtual;
  String? _tituloAtual;
  String? _urlEstacaoAtual;
  bool _carregandoEstacoes = false;
  bool _buscouEstacoes = false;
  bool _carregandoAudius = false;
  bool _buscouAudius = false;
  bool _carregandoBandcamp = false;
  bool _buscouBandcamp = false;
  bool _carregandoSoundCloud = false;
  bool _buscouSoundCloud = false;
  bool _carregandoYouTubeMusic = false;
  bool _buscouYouTubeMusic = false;
  String? _soundCloudClientId;
  bool _carregandoPodcasts = false;
  bool _buscouPodcasts = false;
  bool _carregandoEpisodios = false;
  bool _carregandoAcervo = false;
  bool _buscouAcervo = false;
  bool _carregandoFaixas = false;
  final Map<int, String> _erros = {};

  MediaItem? _itemAtual;
  bool _telaCheia = false;
  double _arrastoAgoraTocando = 0;

  String? get _erro => _erros[_aba];

  Textos _textos = Textos.pt;
  Filtros _filtros = Filtros();

  // Paginação (scroll infinito).
  bool _carregandoMais = false;
  bool _temMaisEstacoes = false;
  bool _temMaisAudius = false;
  bool _temMaisSoundCloud = false;
  bool _temMaisPodcasts = false;
  bool _temMaisAcervo = false;
  String? _proximaSoundCloud;
  String _termoEstacoes = '';
  String _consultaAudius = '';
  String _consultaBandcamp = '';
  String _consultaSoundCloud = '';
  String _consultaYouTubeMusic = '';
  String _termoPodcasts = '';
  String _consultaAcervo = '';

  Textos get _t => _textos;

  bool get _aoVivo => _fonte == FonteMidia.radio;

  static const _cabecalhos = {'User-Agent': userAgentApp};

  @override
  void dispose() {
    _buscaController.dispose();
    _buscaAudiusController.dispose();
    _buscaPodcastController.dispose();
    _buscaAcervoController.dispose();
    _buscaBandcampController.dispose();
    _buscaSoundCloudController.dispose();
    _buscaYouTubeMusicController.dispose();
    _iaEstiloController.dispose();
    _iaLetrasController.dispose();
    _iaConceitoController.dispose();
    _reconhecedor.dispose();
    _player.dispose();
    super.dispose();
  }

  void _mostrarErro(String mensagem) {
    if (!mounted) return;
    setState(() => _erros[_aba] = mensagem);
  }

  String _textoFiltros(String termo, {bool incluirAno = true}) {
    final partes = <String>[];
    if (termo.trim().isNotEmpty) partes.add(termo.trim());
    if (_filtros.genero.isNotEmpty) partes.add(_filtros.genero);
    if (incluirAno && _filtros.ano.isNotEmpty) partes.add(_filtros.ano);
    return partes.join(' ');
  }

  Uri? _uriCapa(String capa) =>
      capa.startsWith('http') ? Uri.tryParse(capa) : null;

  Future<void> _adicionarMusicas() async {
    try {
      final arquivos = await FilePicker.pickFiles(type: FileType.audio);
      final caminhos = arquivos
          .map((arquivo) => arquivo.path)
          .whereType<String>()
          .toList();
      if (caminhos.isEmpty) return;
      setState(() {
        _erros.remove(0);
        _musicas.addAll(caminhos.map(Musica.doArquivo));
      });
    } catch (e) {
      _mostrarErro(_t.erroAbrirArquivos(e));
    }
  }

  Future<void> _tocar({
    required UriAudioSource source,
    required FonteMidia fonte,
    required String titulo,
    required int? indice,
    String? urlEstacao,
    String? nomeParaErro,
  }) async {
    try {
      await _player.setAudioSource(source);
      if (!mounted) return;
      setState(() {
        _fonte = fonte;
        _indiceAtual = indice;
        _tituloAtual = titulo;
        _itemAtual = source.tag is MediaItem ? source.tag as MediaItem : null;
        _urlEstacaoAtual = urlEstacao;
        _erros.remove(_aba);
      });
      await _player.play();
    } catch (e) {
      _mostrarErro(_t.erroTocar(nomeParaErro ?? titulo, e));
    }
  }

  Future<void> _tocarMusica(int indice) async {
    final musica = _musicas[indice];
    await _tocar(
      source: AudioSource.file(
        musica.caminho,
        tag: MediaItem(
          id: 'arquivo:${musica.caminho}',
          album: _t.arquivos,
          title: musica.titulo,
        ),
      ),
      fonte: FonteMidia.arquivo,
      titulo: musica.titulo,
      indice: indice,
    );
  }

  Future<void> _tocarEstacao(Estacao estacao) async {
    await _tocar(
      source: AudioSource.uri(
        Uri.parse(estacao.url),
        tag: MediaItem(
          id: 'radio:${estacao.url}',
          album: _t.radio,
          title: estacao.nome,
          artist: _t.aoVivo,
        ),
      ),
      fonte: FonteMidia.radio,
      titulo: estacao.nome,
      indice: null,
      urlEstacao: estacao.url,
    );
  }

  Future<void> _tocarFaixaAudius(int indice) async {
    final faixa = _faixasAudius[indice];
    await _tocar(
      source: AudioSource.uri(
        Uri.parse(urlAudiusStream(faixa.id)),
        tag: MediaItem(
          id: 'audius:${faixa.id}',
          album: 'Audius',
          title: faixa.titulo,
          artist: faixa.artista,
          artUri: _uriCapa(faixa.capa),
        ),
      ),
      fonte: FonteMidia.audius,
      titulo: faixa.tituloComArtista,
      indice: indice,
      nomeParaErro: faixa.titulo,
    );
  }

  Future<void> _tocarFaixaBandcamp(int indice) async {
    final faixa = _faixasBandcamp[indice];
    try {
      final url = await _resolverStreamBandcamp(faixa);
      if (!mounted) return;
      await _tocar(
        source: AudioSource.uri(
          Uri.parse(url),
          tag: MediaItem(
            id: 'bandcamp:${faixa.id}',
            album: 'Bandcamp',
            title: faixa.titulo,
            artist: faixa.artista,
            artUri: _uriCapa(faixa.capa),
          ),
        ),
        fonte: FonteMidia.bandcamp,
        titulo: faixa.tituloComArtista,
        indice: indice,
        nomeParaErro: faixa.titulo,
      );
    } catch (e) {
      _mostrarErro(_t.erroTocar(faixa.titulo, e));
    }
  }

  Future<String> _resolverStreamBandcamp(FaixaBandcamp faixa) async {
    final resposta = await http.get(
      Uri.parse(faixa.paginaUrl),
      headers: const {'User-Agent': userAgentNavegador},
    );
    if (resposta.statusCode != 200) {
      throw Exception(_t.erroPaginaBandcamp(resposta.statusCode));
    }
    final url = extrairStreamBandcamp(resposta.body);
    if (url.isEmpty) {
      throw Exception(_t.erroSemAudioPagina);
    }
    return url;
  }

  Future<void> _tocarFaixaSoundCloud(int indice) async {
    final faixa = _faixasSoundCloud[indice];
    try {
      final url = await _resolverStreamSoundCloud(faixa);
      if (!mounted) return;
      await _tocar(
        source: AudioSource.uri(
          Uri.parse(url),
          tag: MediaItem(
            id: 'soundcloud:${faixa.id}',
            album: 'SoundCloud',
            title: faixa.titulo,
            artist: faixa.artista,
            artUri: _uriCapa(faixa.capa),
          ),
        ),
        fonte: FonteMidia.soundcloud,
        titulo: faixa.tituloComArtista,
        indice: indice,
        nomeParaErro: faixa.titulo,
      );
    } catch (e) {
      _mostrarErro(_t.erroTocar(faixa.titulo, e));
    }
  }

  Future<void> _tocarFaixaYouTubeMusic(int indice) async {
    final faixa = _faixasYouTubeMusic[indice];
    try {
      final url = await _resolverStreamYouTubeMusic(faixa.id);
      if (!mounted) return;
      await _tocar(
        source: AudioSource.uri(
          Uri.parse(url),
          tag: MediaItem(
            id: 'youtube:${faixa.id}',
            album: 'YouTube Music',
            title: faixa.titulo,
            artist: faixa.artista,
            artUri: _uriCapa(faixa.capa),
          ),
        ),
        fonte: FonteMidia.youtubeMusic,
        titulo: faixa.tituloComArtista,
        indice: indice,
        nomeParaErro: faixa.titulo,
      );
    } catch (e) {
      _mostrarErro(_t.erroTocar(faixa.titulo, e));
    }
  }

  Future<String> _resolverStreamYouTubeMusic(String id) async {
    final idioma = _filtros.idioma.isNotEmpty ? _filtros.idioma : 'pt';
    final regiao = _filtros.regiao.isNotEmpty ? _filtros.regiao : 'BR';
    final clientes = <(Map<String, Object>, String)>[
      (
        {
          'clientName': 'IOS_PRODUCER',
          'clientVersion': youtubeProducerClientVersion,
          'deviceMake': 'Apple',
          'deviceModel': 'iPhone16,2',
          'userAgent': youtubeProducerUserAgent,
          'osName': 'iPhone',
          'osVersion': '18.3.2.22D82',
          'hl': idioma,
          'gl': regiao,
        },
        youtubeProducerUserAgent,
      ),
      (
        {
          'clientName': 'IOS',
          'clientVersion': youtubeIosClientVersion,
          'deviceMake': 'Apple',
          'deviceModel': 'iPhone16,2',
          'osName': 'iPhone',
          'osVersion': '18.2.1.22D68',
          'hl': idioma,
          'gl': regiao,
        },
        youtubeIosUserAgent,
      ),
      (
        {
          'clientName': 'ANDROID_VR',
          'clientVersion': youtubeVrClientVersion,
          'androidSdkVersion': 32,
          'deviceModel': 'Quest 3',
          'osName': 'Android',
          'osVersion': '12L',
          'hl': idioma,
          'gl': regiao,
        },
        youtubeVrUserAgent,
      ),
    ];
    var ultimoCodigo = 0;
    for (final cliente in clientes) {
      final resposta = await http.post(
        Uri.parse('$youtubeMusicPlayerUrl?prettyPrint=false'),
        headers: {'Content-Type': 'application/json', 'User-Agent': cliente.$2},
        body: jsonEncode({
          'context': {'client': cliente.$1},
          'videoId': id,
          'contentCheckOk': true,
          'racyCheckOk': true,
        }),
      );
      ultimoCodigo = resposta.statusCode;
      if (resposta.statusCode != 200) continue;
      final url = extrairAudioYouTube(resposta.body);
      if (url.isNotEmpty) return url;
    }
    if (ultimoCodigo != 0 && ultimoCodigo != 200) {
      throw Exception(_t.erroYouTubePlayer(ultimoCodigo));
    }
    throw Exception(_t.erroYouTubeSemAudio);
  }

  Future<String> _obterClientIdSoundCloud() async {
    final emCache = _soundCloudClientId;
    if (emCache != null) return emCache;
    final pagina = await http.get(
      Uri.parse('$soundCloudBaseUrl/'),
      headers: const {'User-Agent': userAgentNavegador},
    );
    if (pagina.statusCode != 200) {
      throw Exception(_t.erroSoundCloudCodigo(pagina.statusCode));
    }
    final assets = RegExp(
      r'https://a-v2\.sndcdn\.com/assets/[A-Za-z0-9_\-]+\.js',
    ).allMatches(pagina.body).map((m) => m.group(0)!).toSet().toList();
    final limite = assets.length < 30 ? assets.length : 30;
    for (var i = 0; i < limite; i++) {
      final resposta = await http.get(
        Uri.parse(assets[i]),
        headers: const {
          'User-Agent': userAgentNavegador,
          'Referer': '$soundCloudBaseUrl/',
        },
      );
      if (resposta.statusCode != 200) continue;
      final encontrado = RegExp(
        r'client_id:"([A-Za-z0-9]{20,})"',
      ).firstMatch(resposta.body);
      if (encontrado != null) {
        _soundCloudClientId = encontrado.group(1)!;
        return _soundCloudClientId!;
      }
    }
    throw Exception(_t.erroSoundCloudChave);
  }

  Future<String> _resolverStreamSoundCloud(FaixaSoundCloud faixa) async {
    var clientId = await _obterClientIdSoundCloud();
    Map? dadosFaixa;
    for (var tentativa = 0; tentativa < 2; tentativa++) {
      final uri = Uri.parse(
        '$soundCloudApiUrl/tracks/${Uri.encodeComponent(faixa.id)}',
      ).replace(queryParameters: {'client_id': clientId});
      final resposta = await http.get(uri, headers: _cabecalhos);
      if (resposta.statusCode == 200) {
        final dados = jsonDecode(resposta.body);
        if (dados is Map) {
          dadosFaixa = dados;
          break;
        }
      }
      _soundCloudClientId = null;
      clientId = await _obterClientIdSoundCloud();
    }
    if (dadosFaixa == null) {
      throw Exception(_t.erroSoundCloudDados);
    }
    final media = dadosFaixa['media'];
    final transcodings = media is Map ? media['transcodings'] : null;
    if (transcodings is! List) {
      throw Exception(_t.erroSemAudio);
    }
    final lista = transcodings
        .whereType<Map>()
        .where((t) => t['url'] is String)
        .toList();
    if (lista.isEmpty) throw Exception(_t.erroSemAudio);
    bool progressivo(Map t) {
      final formato = t['format'];
      return formato is Map && formato['protocol'] == 'progressive';
    }

    Map? escolhido;
    for (final teste in <bool Function(Map)>[
      (t) => progressivo(t) && t['snipped'] != true,
      (t) => t['snipped'] != true,
      progressivo,
      (t) => true,
    ]) {
      for (final transcoding in lista) {
        if (teste(transcoding)) {
          escolhido = transcoding;
          break;
        }
      }
      if (escolhido != null) break;
    }
    final urlBase = Uri.parse(escolhido!['url'] as String);
    final parametros = Map<String, String>.from(urlBase.queryParameters)
      ..['client_id'] = clientId;
    final autorizacao = (dadosFaixa['track_authorization'] ?? '').toString();
    if (autorizacao.isNotEmpty) {
      parametros['track_authorization'] = autorizacao;
    }
    final resposta = await http.get(
      urlBase.replace(queryParameters: parametros),
      headers: _cabecalhos,
    );
    if (resposta.statusCode != 200) {
      throw Exception(_t.erroStreamCodigo(resposta.statusCode));
    }
    final dados = jsonDecode(resposta.body);
    final url = dados is Map ? (dados['url'] ?? '').toString() : '';
    if (!url.startsWith('http')) {
      throw Exception(_t.erroSemEnderecoAudio);
    }
    return url;
  }

  Future<void> _tocarEpisodio(int indice) async {
    final episodio = _episodios[indice];
    final podcast = _podcastAberto;
    await _tocar(
      source: AudioSource.uri(
        Uri.parse(episodio.url),
        tag: MediaItem(
          id: 'podcast:${episodio.url}',
          album: podcast?.titulo ?? 'Podcast',
          title: episodio.titulo,
          artist: podcast?.artista ?? '',
          artUri: _uriCapa(episodio.capa),
        ),
      ),
      fonte: FonteMidia.podcast,
      titulo: episodio.titulo,
      indice: indice,
    );
  }

  Future<void> _tocarFaixaAcervo(int indice) async {
    final faixa = _faixasAcervo[indice];
    final item = _itemAcervoAberto;
    await _tocar(
      source: AudioSource.uri(
        Uri.parse(faixa.url),
        tag: MediaItem(
          id: 'acervo:${faixa.idItem}/${faixa.nomeArquivo}',
          album: item?.titulo ?? 'Internet Archive',
          title: faixa.titulo,
          artist: faixa.artista.isNotEmpty ? faixa.artista : item?.criador,
          artUri: _uriCapa(item?.capa ?? ''),
        ),
      ),
      fonte: FonteMidia.acervo,
      titulo: faixa.titulo,
      indice: indice,
    );
  }

  Future<void> _alternarReproducao() async {
    if (_player.playing) {
      await _player.pause();
      return;
    }
    if (!_telaCheia && _itemAtual != null) {
      setState(() => _telaCheia = true);
    }
    await _player.play();
  }

  Future<void> _paraAnterior() async {
    switch (_fonte) {
      case FonteMidia.arquivo:
        if (_musicas.isNotEmpty) {
          final atual = _indiceAtual ?? 0;
          await _tocarMusica(atual > 0 ? atual - 1 : _musicas.length - 1);
        }
      case FonteMidia.audius:
        if (_faixasAudius.isNotEmpty) {
          final atual = _indiceAtual ?? 0;
          await _tocarFaixaAudius(
            atual > 0 ? atual - 1 : _faixasAudius.length - 1,
          );
        }
      case FonteMidia.bandcamp:
        if (_faixasBandcamp.isNotEmpty) {
          final atual = _indiceAtual ?? 0;
          await _tocarFaixaBandcamp(
            atual > 0 ? atual - 1 : _faixasBandcamp.length - 1,
          );
        }
      case FonteMidia.soundcloud:
        if (_faixasSoundCloud.isNotEmpty) {
          final atual = _indiceAtual ?? 0;
          await _tocarFaixaSoundCloud(
            atual > 0 ? atual - 1 : _faixasSoundCloud.length - 1,
          );
        }
      case FonteMidia.youtubeMusic:
        if (_faixasYouTubeMusic.isNotEmpty) {
          final atual = _indiceAtual ?? 0;
          await _tocarFaixaYouTubeMusic(
            atual > 0 ? atual - 1 : _faixasYouTubeMusic.length - 1,
          );
        }
      case FonteMidia.podcast:
        if (_episodios.isNotEmpty) {
          final atual = _indiceAtual ?? 0;
          await _tocarEpisodio(atual > 0 ? atual - 1 : _episodios.length - 1);
        }
      case FonteMidia.acervo:
        if (_faixasAcervo.isNotEmpty) {
          final atual = _indiceAtual ?? 0;
          await _tocarFaixaAcervo(
            atual > 0 ? atual - 1 : _faixasAcervo.length - 1,
          );
        }
      case FonteMidia.radio:
      case FonteMidia.nenhuma:
      case FonteMidia.ia:
        break;
    }
  }

  Future<void> _paraProxima() async {
    switch (_fonte) {
      case FonteMidia.arquivo:
        if (_musicas.isNotEmpty) {
          final atual = _indiceAtual ?? _musicas.length - 1;
          await _tocarMusica(atual < _musicas.length - 1 ? atual + 1 : 0);
        }
      case FonteMidia.audius:
        if (_faixasAudius.isNotEmpty) {
          final atual = _indiceAtual ?? _faixasAudius.length - 1;
          await _tocarFaixaAudius(
            atual < _faixasAudius.length - 1 ? atual + 1 : 0,
          );
        }
      case FonteMidia.bandcamp:
        if (_faixasBandcamp.isNotEmpty) {
          final atual = _indiceAtual ?? _faixasBandcamp.length - 1;
          await _tocarFaixaBandcamp(
            atual < _faixasBandcamp.length - 1 ? atual + 1 : 0,
          );
        }
      case FonteMidia.soundcloud:
        if (_faixasSoundCloud.isNotEmpty) {
          final atual = _indiceAtual ?? _faixasSoundCloud.length - 1;
          await _tocarFaixaSoundCloud(
            atual < _faixasSoundCloud.length - 1 ? atual + 1 : 0,
          );
        }
      case FonteMidia.youtubeMusic:
        if (_faixasYouTubeMusic.isNotEmpty) {
          final atual = _indiceAtual ?? _faixasYouTubeMusic.length - 1;
          await _tocarFaixaYouTubeMusic(
            atual < _faixasYouTubeMusic.length - 1 ? atual + 1 : 0,
          );
        }
      case FonteMidia.podcast:
        if (_episodios.isNotEmpty) {
          final atual = _indiceAtual ?? _episodios.length - 1;
          await _tocarEpisodio(atual < _episodios.length - 1 ? atual + 1 : 0);
        }
      case FonteMidia.acervo:
        if (_faixasAcervo.isNotEmpty) {
          final atual = _indiceAtual ?? _faixasAcervo.length - 1;
          await _tocarFaixaAcervo(
            atual < _faixasAcervo.length - 1 ? atual + 1 : 0,
          );
        }
      case FonteMidia.radio:
      case FonteMidia.nenhuma:
      case FonteMidia.ia:
        break;
    }
  }

  Map<String, String> _parametrosEstacoes(String termo) {
    final parametros = <String, String>{
      'limit': '$_limitePagina',
      'hidebroken': 'true',
      'order': 'clickcount',
      'reverse': 'true',
    };
    if (termo.trim().isNotEmpty) parametros['name'] = termo.trim();
    if (_filtros.regiao.isNotEmpty) parametros['countrycode'] = _filtros.regiao;
    final idioma = idiomaConteudo(_filtros.idioma);
    if (idioma.isNotEmpty) parametros['language'] = idioma;
    if (_filtros.genero.isNotEmpty) parametros['tag'] = _filtros.genero;
    return parametros;
  }

  Future<void> _carregarEstacoes(String busca) async {
    final termo = busca.trim();
    _termoEstacoes = termo;
    setState(() {
      _carregandoEstacoes = true;
      _temMaisEstacoes = false;
      _erros.remove(1);
    });
    try {
      final uri = Uri.parse(
        radioBrowserUrl,
      ).replace(queryParameters: _parametrosEstacoes(termo));
      final resposta = await http.get(uri, headers: _cabecalhos);
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoEstacoes = false;
          _buscouEstacoes = true;
          _erros[1] = _t.erroCodigo(_t.radio, resposta.statusCode);
        });
        return;
      }
      final estacoes = parsearEstacoes(resposta.body);
      setState(() {
        _estacoes
          ..clear()
          ..addAll(estacoes);
        _carregandoEstacoes = false;
        _buscouEstacoes = true;
        _temMaisEstacoes = estacoes.length >= _limitePagina;
        if (estacoes.isEmpty) {
          _erros[1] = _t.nenhumEstacao(termo);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregandoEstacoes = false;
        _buscouEstacoes = true;
        _erros[1] = _t.erroSemConexao(_t.radio, e);
      });
    }
  }

  Future<void> _carregarMaisEstacoes() async {
    if (_carregandoMais || !_temMaisEstacoes) return;
    setState(() => _carregandoMais = true);
    try {
      final parametros = _parametrosEstacoes(_termoEstacoes)
        ..['offset'] = '${_estacoes.length}';
      final uri = Uri.parse(
        radioBrowserUrl,
      ).replace(queryParameters: parametros);
      final resposta = await http.get(uri, headers: _cabecalhos);
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoMais = false;
          _temMaisEstacoes = false;
        });
        return;
      }
      final novas = parsearEstacoes(resposta.body);
      setState(() {
        _estacoes.addAll(novas);
        _carregandoMais = false;
        _temMaisEstacoes = novas.length >= _limitePagina;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _carregandoMais = false;
        _temMaisEstacoes = false;
      });
    }
  }

  Uri _uriAudius(String consulta, int offset) {
    final parametros = <String, String>{
      'app_name': audiusAppName,
      'limit': '$_limitePagina',
      'offset': '$offset',
    };
    if (consulta.isEmpty) {
      if (_filtros.genero.isNotEmpty) parametros['genre'] = _filtros.genero;
      return Uri.parse(
        '$audiusApiUrl/tracks/trending',
      ).replace(queryParameters: parametros);
    }
    return Uri.parse('$audiusApiUrl/tracks/search').replace(
      queryParameters: {...parametros, 'query': consulta},
    );
  }

  Future<void> _carregarAudius(String busca) async {
    final base = busca.trim();
    final consulta = _textoFiltros(base);
    _consultaAudius = consulta;
    final usarDestaques = consulta.isEmpty;
    setState(() {
      _carregandoAudius = true;
      _temMaisAudius = false;
      _erros.remove(2);
    });
    try {
      final resposta = await http.get(
        _uriAudius(consulta, 0),
        headers: _cabecalhos,
      );
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoAudius = false;
          _buscouAudius = true;
          _erros[2] = _t.erroCodigo('Audius', resposta.statusCode);
        });
        return;
      }
      final faixas = parsearFaixasAudius(resposta.body);
      setState(() {
        _faixasAudius
          ..clear()
          ..addAll(faixas);
        _carregandoAudius = false;
        _buscouAudius = true;
        _temMaisAudius = faixas.length >= _limitePagina;
        if (faixas.isEmpty) {
          _erros[2] = usarDestaques
              ? _t.semDestaqueMusica('Audius')
              : _t.nenhumAudius(base);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregandoAudius = false;
        _buscouAudius = true;
        _erros[2] = _t.erroSemConexao('Audius', e);
      });
    }
  }

  Future<void> _carregarMaisAudius() async {
    if (_carregandoMais || !_temMaisAudius) return;
    setState(() => _carregandoMais = true);
    try {
      final resposta = await http.get(
        _uriAudius(_consultaAudius, _faixasAudius.length),
        headers: _cabecalhos,
      );
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoMais = false;
          _temMaisAudius = false;
        });
        return;
      }
      final novas = parsearFaixasAudius(resposta.body);
      setState(() {
        final ids = _faixasAudius.map((f) => f.id).toSet();
        _faixasAudius.addAll(novas.where((f) => ids.add(f.id)));
        _carregandoMais = false;
        _temMaisAudius = novas.length >= _limitePagina;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _carregandoMais = false;
        _temMaisAudius = false;
      });
    }
  }

  Future<void> _carregarBandcamp(String busca) async {
    final digitou = busca.trim().isNotEmpty;
    final base = digitou ? busca.trim() : bandcampTermoDestaque;
    _consultaBandcamp = _textoFiltros(base);
    setState(() {
      _carregandoBandcamp = true;
      _erros.remove(5);
    });
    try {
      final resposta = await http.post(
        Uri.parse(bandcampBuscaUrl),
        headers: const {
          'User-Agent': userAgentNavegador,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'search_text': _consultaBandcamp,
          'search_filter': 't',
          'full_page': true,
          'fan_id': null,
        }),
      );
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoBandcamp = false;
          _buscouBandcamp = true;
          _erros[5] = _t.erroCodigo('Bandcamp', resposta.statusCode);
        });
        return;
      }
      final faixas = parsearFaixasBandcamp(resposta.body);
      setState(() {
        _faixasBandcamp
          ..clear()
          ..addAll(faixas);
        _carregandoBandcamp = false;
        _buscouBandcamp = true;
        if (faixas.isEmpty) {
          _erros[5] = digitou
              ? _t.nenhumBandcamp(busca.trim())
              : _t.semDestaqueMusica('Bandcamp');
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregandoBandcamp = false;
        _buscouBandcamp = true;
        _erros[5] = _t.erroSemConexao('Bandcamp', e);
      });
    }
  }

  Future<void> _carregarSoundCloud(String busca) async {
    final digitou = busca.trim().isNotEmpty;
    final base = digitou ? busca.trim() : soundCloudTermoDestaque;
    _consultaSoundCloud = _textoFiltros(base);
    setState(() {
      _carregandoSoundCloud = true;
      _temMaisSoundCloud = false;
      _proximaSoundCloud = null;
      _erros.remove(6);
    });
    try {
      String? ultimoErro;
      List<FaixaSoundCloud>? faixas;
      String? proxima;
      for (var tentativa = 0; tentativa < 2; tentativa++) {
        try {
          final clientId = await _obterClientIdSoundCloud();
          final uri = Uri.parse('$soundCloudApiUrl/search/tracks').replace(
            queryParameters: {
              'q': _consultaSoundCloud,
              'client_id': clientId,
              'limit': '$_limitePagina',
              'linked_partitioning': '1',
            },
          );
          final resposta = await http.get(uri, headers: _cabecalhos);
          if (resposta.statusCode != 200) {
            ultimoErro = 'código ${resposta.statusCode}';
            _soundCloudClientId = null;
            continue;
          }
          faixas = parsearFaixasSoundCloud(resposta.body);
          proxima = parsearProximaSoundCloud(resposta.body);
          break;
        } catch (e) {
          ultimoErro = '$e';
          _soundCloudClientId = null;
        }
      }
      if (!mounted) return;
      if (faixas == null) {
        setState(() {
          _carregandoSoundCloud = false;
          _buscouSoundCloud = true;
          _erros[6] = _t.falhaFonte('SoundCloud', ultimoErro ?? 'sem conexão');
        });
        return;
      }
      setState(() {
        _faixasSoundCloud
          ..clear()
          ..addAll(faixas!);
        _proximaSoundCloud = proxima;
        _carregandoSoundCloud = false;
        _buscouSoundCloud = true;
        _temMaisSoundCloud = proxima != null;
        if (faixas.isEmpty) {
          _erros[6] = digitou
              ? _t.nenhumSoundCloud(busca.trim())
              : _t.semDestaqueMusica('SoundCloud');
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregandoSoundCloud = false;
        _buscouSoundCloud = true;
        _erros[6] = _t.erroSemConexao('SoundCloud', e);
      });
    }
  }

  Future<void> _carregarMaisSoundCloud() async {
    if (_carregandoMais || !_temMaisSoundCloud) return;
    final proxima = _proximaSoundCloud;
    if (proxima == null) return;
    setState(() => _carregandoMais = true);
    try {
      List<FaixaSoundCloud>? faixas;
      String? novaProxima;
      for (var tentativa = 0; tentativa < 2; tentativa++) {
        try {
          final clientId = await _obterClientIdSoundCloud();
          final base = Uri.parse(proxima);
          final parametros = Map<String, String>.from(base.queryParameters)
            ..['client_id'] = clientId;
          final resposta = await http.get(
            base.replace(queryParameters: parametros),
            headers: _cabecalhos,
          );
          if (resposta.statusCode != 200) {
            _soundCloudClientId = null;
            continue;
          }
          faixas = parsearFaixasSoundCloud(resposta.body);
          novaProxima = parsearProximaSoundCloud(resposta.body);
          break;
        } catch (_) {
          _soundCloudClientId = null;
        }
      }
      if (!mounted) return;
      if (faixas == null) {
        setState(() {
          _carregandoMais = false;
          _temMaisSoundCloud = false;
        });
        return;
      }
      setState(() {
        final ids = _faixasSoundCloud.map((f) => f.id).toSet();
        _faixasSoundCloud.addAll(faixas!.where((f) => ids.add(f.id)));
        _proximaSoundCloud = novaProxima;
        _carregandoMais = false;
        _temMaisSoundCloud = novaProxima != null && faixas.isNotEmpty;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _carregandoMais = false;
        _temMaisSoundCloud = false;
      });
    }
  }

  Future<void> _carregarYouTubeMusic(String busca) async {
    final digitou = busca.trim().isNotEmpty;
    final base = digitou ? busca.trim() : youtubeMusicTermoDestaque;
    _consultaYouTubeMusic = _textoFiltros(base);
    final idioma = _filtros.idioma.isNotEmpty ? _filtros.idioma : 'pt';
    final regiao = _filtros.regiao.isNotEmpty ? _filtros.regiao : 'BR';
    setState(() {
      _carregandoYouTubeMusic = true;
      _erros.remove(7);
    });
    try {
      final resposta = await http.post(
        Uri.parse('$youtubeMusicBuscaUrl?prettyPrint=false'),
        headers: const {
          'Content-Type': 'application/json',
          'User-Agent': userAgentNavegador,
          'Origin': 'https://music.youtube.com',
          'Referer': 'https://music.youtube.com/',
        },
        body: jsonEncode({
          'context': {
            'client': {
              'clientName': 'WEB_REMIX',
              'clientVersion': youtubeMusicClientVersion,
              'hl': idioma,
              'gl': regiao,
            },
          },
          'query': _consultaYouTubeMusic,
          'params': youtubeMusicSongsParams,
        }),
      );
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoYouTubeMusic = false;
          _buscouYouTubeMusic = true;
          _erros[7] = _t.erroCodigo('YouTube Music', resposta.statusCode);
        });
        return;
      }
      final faixas = parsearFaixasYouTubeMusic(resposta.body);
      setState(() {
        _faixasYouTubeMusic
          ..clear()
          ..addAll(faixas);
        _carregandoYouTubeMusic = false;
        _buscouYouTubeMusic = true;
        if (faixas.isEmpty) {
          _erros[7] = digitou
              ? _t.nenhumYouTubeMusic(busca.trim())
              : _t.semDestaqueMusica('YouTube Music');
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregandoYouTubeMusic = false;
        _buscouYouTubeMusic = true;
        _erros[7] = _t.erroSemConexao('YouTube Music', e);
      });
    }
  }

  Map<String, String> _parametrosPodcasts(String termo, int offset) {
    final parametros = <String, String>{
      'media': 'podcast',
      'entity': 'podcast',
      'term': termo,
      'limit': '$_limitePagina',
      'offset': '$offset',
    };
    if (_filtros.regiao.isNotEmpty) parametros['country'] = _filtros.regiao;
    return parametros;
  }

  Future<void> _carregarPodcasts(String busca) async {
    final termo = busca.trim().isEmpty ? 'podcast' : busca.trim();
    _termoPodcasts = termo;
    setState(() {
      _carregandoPodcasts = true;
      _podcastAberto = null;
      _temMaisPodcasts = false;
      _erros.remove(3);
    });
    try {
      final uri = Uri.parse(
        itunesSearchUrl,
      ).replace(queryParameters: _parametrosPodcasts(termo, 0));
      final resposta = await http.get(uri, headers: _cabecalhos);
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoPodcasts = false;
          _buscouPodcasts = true;
          _erros[3] = _t.erroCodigo(_t.podcast, resposta.statusCode);
        });
        return;
      }
      final podcasts = parsearPodcasts(resposta.body);
      setState(() {
        _podcasts
          ..clear()
          ..addAll(podcasts);
        _carregandoPodcasts = false;
        _buscouPodcasts = true;
        _temMaisPodcasts = podcasts.length >= _limitePagina;
        if (podcasts.isEmpty) {
          _erros[3] = _t.nenhumPodcast(termo);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregandoPodcasts = false;
        _buscouPodcasts = true;
        _erros[3] = _t.erroSemConexao('iTunes', e);
      });
    }
  }

  Future<void> _carregarMaisPodcasts() async {
    if (_carregandoMais || !_temMaisPodcasts) return;
    setState(() => _carregandoMais = true);
    try {
      final uri = Uri.parse(itunesSearchUrl).replace(
        queryParameters: _parametrosPodcasts(_termoPodcasts, _podcasts.length),
      );
      final resposta = await http.get(uri, headers: _cabecalhos);
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoMais = false;
          _temMaisPodcasts = false;
        });
        return;
      }
      final novos = parsearPodcasts(resposta.body);
      setState(() {
        final ids = _podcasts.map((p) => p.id).toSet();
        _podcasts.addAll(novos.where((p) => ids.add(p.id)));
        _carregandoMais = false;
        _temMaisPodcasts = novos.length >= _limitePagina;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _carregandoMais = false;
        _temMaisPodcasts = false;
      });
    }
  }

  Future<void> _abrirPodcast(Podcast podcast) async {
    setState(() {
      _podcastAberto = podcast;
      _episodios.clear();
      _carregandoEpisodios = true;
      _erros.remove(3);
    });
    try {
      final resposta = await http.get(
        Uri.parse(podcast.feedUrl),
        headers: _cabecalhos,
      );
      if (!mounted || _podcastAberto?.feedUrl != podcast.feedUrl) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoEpisodios = false;
          _erros[3] = _t.erroFeedPodcast(resposta.statusCode);
        });
        return;
      }
      final episodios = parsearEpisodiosRss(
        resposta.body,
        capaPadrao: podcast.capa,
      );
      setState(() {
        _episodios
          ..clear()
          ..addAll(episodios);
        _carregandoEpisodios = false;
        if (episodios.isEmpty) {
          _erros[3] = _t.nenhumEpisodioPodcast;
        }
      });
    } catch (e) {
      if (!mounted || _podcastAberto?.feedUrl != podcast.feedUrl) return;
      setState(() {
        _carregandoEpisodios = false;
        _erros[3] = _t.erroCarregarEpisodios(e);
      });
    }
  }

  Future<void> _carregarAcervo(String busca) async {
    final termo = busca.trim().replaceAll('"', ' ');
    final base = termo.isEmpty
        ? 'mediatype:audio AND subject:music'
        : 'mediatype:audio AND (title:"$termo" OR creator:"$termo" OR subject:"$termo")';
    var consulta = base;
    final idioma = idiomaConteudo(_filtros.idioma);
    if (idioma.isNotEmpty) consulta = '$consulta AND language:($idioma)';
    if (_filtros.genero.isNotEmpty) {
      consulta = '$consulta AND subject:"${_filtros.genero}"';
    }
    if (_filtros.ano.isNotEmpty) {
      consulta = '$consulta AND year:${_filtros.ano}';
    }
    _consultaAcervo = consulta;
    setState(() {
      _carregandoAcervo = true;
      _itemAcervoAberto = null;
      _temMaisAcervo = false;
      _erros.remove(4);
    });
    try {
      final uri = Uri.parse(archiveSearchUrl).replace(
        queryParameters: {
          'q': consulta,
          'fl[]': ['identifier', 'title', 'creator'],
          'sort[]': 'downloads desc',
          'rows': '$_limitePagina',
          'start': '0',
          'output': 'json',
        },
      );
      final resposta = await http.get(uri, headers: _cabecalhos);
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoAcervo = false;
          _buscouAcervo = true;
          _erros[4] = _t.erroCodigo(_t.acervo, resposta.statusCode);
        });
        return;
      }
      final itens = parsearItensAcervo(resposta.body);
      setState(() {
        _itensAcervo
          ..clear()
          ..addAll(itens);
        _carregandoAcervo = false;
        _buscouAcervo = true;
        _temMaisAcervo = itens.length >= _limitePagina;
        if (itens.isEmpty) {
          _erros[4] = termo.isEmpty
              ? _t.semDestaqueAcervo
              : _t.nenhumAcervo(termo);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregandoAcervo = false;
        _buscouAcervo = true;
        _erros[4] = _t.erroSemConexao(_t.acervo, e);
      });
    }
  }

  Future<void> _carregarMaisAcervo() async {
    if (_carregandoMais || !_temMaisAcervo) return;
    setState(() => _carregandoMais = true);
    try {
      final uri = Uri.parse(archiveSearchUrl).replace(
        queryParameters: {
          'q': _consultaAcervo,
          'fl[]': ['identifier', 'title', 'creator'],
          'sort[]': 'downloads desc',
          'rows': '$_limitePagina',
          'start': '${_itensAcervo.length}',
          'output': 'json',
        },
      );
      final resposta = await http.get(uri, headers: _cabecalhos);
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoMais = false;
          _temMaisAcervo = false;
        });
        return;
      }
      final novos = parsearItensAcervo(resposta.body);
      setState(() {
        final ids = _itensAcervo.map((i) => i.id).toSet();
        _itensAcervo.addAll(novos.where((i) => ids.add(i.id)));
        _carregandoMais = false;
        _temMaisAcervo = novos.length >= _limitePagina;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _carregandoMais = false;
        _temMaisAcervo = false;
      });
    }
  }

  Future<void> _abrirItemAcervo(ItemAcervo item) async {
    setState(() {
      _itemAcervoAberto = item;
      _faixasAcervo.clear();
      _carregandoFaixas = true;
      _erros.remove(4);
    });
    try {
      final resposta = await http.get(
        Uri.parse('$archiveMetadataUrl/${Uri.encodeComponent(item.id)}'),
        headers: _cabecalhos,
      );
      if (!mounted || _itemAcervoAberto?.id != item.id) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoFaixas = false;
          _erros[4] = _t.erroDadosAcervo(resposta.statusCode);
        });
        return;
      }
      final faixas = parsearFaixasAcervo(resposta.body, idItem: item.id);
      setState(() {
        _faixasAcervo
          ..clear()
          ..addAll(faixas);
        _carregandoFaixas = false;
        if (faixas.isEmpty) {
          _erros[4] = _t.nenhumaFaixaItem;
        }
      });
    } catch (e) {
      if (!mounted || _itemAcervoAberto?.id != item.id) return;
      setState(() {
        _carregandoFaixas = false;
        _erros[4] = _t.erroCarregarFaixas(e);
      });
    }
  }

  void _buscarEstacoes() => _carregarEstacoes(_buscaController.text);

  void _buscarAudius() => _carregarAudius(_buscaAudiusController.text);

  void _buscarPodcasts() => _carregarPodcasts(_buscaPodcastController.text);

  void _buscarAcervo() => _carregarAcervo(_buscaAcervoController.text);

  void _buscarBandcamp() => _carregarBandcamp(_buscaBandcampController.text);

  void _buscarSoundCloud() =>
      _carregarSoundCloud(_buscaSoundCloudController.text);

  void _buscarYouTubeMusic() =>
      _carregarYouTubeMusic(_buscaYouTubeMusicController.text);

  void _selecionarAba(int indice) {
    setState(() => _aba = indice);
    if (_precisaCarregarAba(indice)) _recarregarAbaAtual();
  }

  bool _precisaCarregarAba(int indice) => switch (indice) {
    1 => !_buscouEstacoes && !_carregandoEstacoes,
    2 => !_buscouAudius && !_carregandoAudius,
    3 => !_buscouPodcasts && !_carregandoPodcasts,
    4 => !_buscouAcervo && !_carregandoAcervo,
    5 => !_buscouBandcamp && !_carregandoBandcamp,
    6 => !_buscouSoundCloud && !_carregandoSoundCloud,
    7 => !_buscouYouTubeMusic && !_carregandoYouTubeMusic,
    _ => false,
  };

  Future<void> _abrirConfiguracoes() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (contexto) => _PainelConfiguracoes(
        textos: _textos,
        filtros: Filtros.copia(_filtros),
        aoMudarIdioma: (textos) {
          if (!mounted) return;
          setState(() => _textos = textos);
        },
        aoAplicarFiltros: _aplicarFiltros,
      ),
    );
  }

  void _aplicarFiltros(Filtros novos) {
    if (novos.eIgual(_filtros)) return;
    setState(() => _filtros = novos);
    for (var indice = 1; indice <= 7; indice++) {
      _carregarAba(indice);
    }
  }

  void _recarregarAbaAtual() => _carregarAba(_aba);

  void _carregarAba(int indice) {
    switch (indice) {
      case 1:
        _carregarEstacoes(_buscaController.text);
      case 2:
        _carregarAudius(_buscaAudiusController.text);
      case 3:
        _carregarPodcasts(_buscaPodcastController.text);
      case 4:
        _carregarAcervo(_buscaAcervoController.text);
      case 5:
        _carregarBandcamp(_buscaBandcampController.text);
      case 6:
        _carregarSoundCloud(_buscaSoundCloudController.text);
      case 7:
        _carregarYouTubeMusic(_buscaYouTubeMusicController.text);
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final temFaixa = _tituloAtual != null;
    final item = _itemAtual;
    final agoraTocando = _telaCheia && item != null;
    final tecladoAberto = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: agoraTocando
          ? null
          : AppBar(
              toolbarHeight: 40,
              titleSpacing: 12,
              title: const Text(
                'JamPlayer',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
              actions: [
                if (_aba == 0)
                  IconButton(
                    tooltip: _t.adicionarMusicas,
                    iconSize: 22,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 40,
                      height: 36,
                    ),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.library_music_outlined),
                    onPressed: _adicionarMusicas,
                  ),
                IconButton(
                  tooltip: _t.configuracoes,
                  iconSize: 22,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 40,
                    height: 36,
                  ),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: _abrirConfiguracoes,
                ),
              ],
            ),
      body: agoraTocando
          ? _telaAgoraTocando(item)
          : GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusScope.of(context).unfocus(),
              child: Column(
                children: [
                  if (_erro != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                      color: Theme.of(context).colorScheme.errorContainer,
                      child: Text(
                        _erro!,
                        style: TextStyle(
                          color: Theme.of(
                            context,
                          ).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  Expanded(child: _conteudoAba()),
                  if (temFaixa && !tecladoAberto)
                    _barraDeReproducao(_tituloAtual!),
                ],
              ),
            ),
      bottomNavigationBar: agoraTocando || tecladoAberto ? null : _barraAbas(),
    );
  }

  Widget _barraAbas() {
    final cor = Theme.of(context).colorScheme;
    final abas = <(IconData, IconData, String)>[
      (Icons.music_note_outlined, Icons.music_note, _t.arquivos),
      (Icons.radio_outlined, Icons.radio, _t.radio),
      (Icons.cloud_outlined, Icons.cloud, _t.audius),
      (Icons.podcasts_outlined, Icons.podcasts, _t.podcast),
      (Icons.public_outlined, Icons.public, _t.acervo),
      (Icons.album_outlined, Icons.album, _t.bandcamp),
      (Icons.graphic_eq, Icons.graphic_eq, _t.soundCloud),
      (Icons.smart_display_outlined, Icons.smart_display, _t.youtubeMusic),
      (Icons.auto_awesome_outlined, Icons.auto_awesome, _t.aiMusic),
      (Icons.mic_none_outlined, Icons.mic, _t.reconhecer),
    ];
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: cor.surfaceContainer,
        border: Border(top: BorderSide(color: cor.outlineVariant)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            for (var i = 0; i < abas.length; i++)
              _abaBotao(
                icone: abas[i].$1,
                iconeSelecionado: abas[i].$2,
                rotulo: abas[i].$3,
                indice: i,
              ),
          ],
        ),
      ),
    );
  }

  Widget _abaBotao({
    required IconData icone,
    required IconData iconeSelecionado,
    required String rotulo,
    required int indice,
  }) {
    final cor = Theme.of(context).colorScheme;
    final selecionada = indice == _aba;
    final corIcone = selecionada
        ? cor.onSecondaryContainer
        : cor.onSurfaceVariant;
    final corTexto = selecionada ? cor.onSurface : cor.onSurfaceVariant;
    return InkWell(
      onTap: () => _selecionarAba(indice),
      child: SizedBox(
        width: 76,
        height: 52,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selecionada ? cor.secondaryContainer : null,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                selecionada ? iconeSelecionado : icone,
                size: 20,
                color: corIcone,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              rotulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                height: 1.1,
                color: corTexto,
                fontWeight: selecionada ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _conteudoAba() {
    switch (_aba) {
      case 0:
        return _abaArquivos();
      case 1:
        return _abaRadio();
      case 2:
        return _abaAudius();
      case 3:
        return _abaPodcasts();
      case 4:
        return _abaAcervo();
      case 5:
        return _abaBandcamp();
      case 6:
        return _abaSoundCloud();
      case 7:
        return _abaYouTubeMusic();
      case 8:
        return _abaIaMusica();
      default:
        return _abaReconhecer();
    }
  }

  Widget _abaArquivos() {
    if (_musicas.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.queue_music, size: 64),
              const SizedBox(height: 16),
              Text(_t.vazioArquivos, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _adicionarMusicas,
                icon: const Icon(Icons.add),
                label: Text(_t.adicionarMusicas),
              ),
            ],
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: _musicas.length,
      itemBuilder: (context, i) {
        final musica = _musicas[i];
        final selecionada = _fonte == FonteMidia.arquivo && i == _indiceAtual;
        return ListTile(
          selected: selecionada,
          leading: Icon(
            selecionada ? Icons.graphic_eq : Icons.music_note_outlined,
          ),
          title: Text(musica.titulo),
          onTap: () => _tocarMusica(i),
        );
      },
    );
  }

  Widget _barraBusca({
    required TextEditingController controller,
    required String label,
    required String hint,
    required VoidCallback onBuscar,
    required bool carregando,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 4, 2),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) {
                FocusScope.of(context).unfocus();
                onBuscar();
              },
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                labelText: label,
                hintText: hint,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton.filled(
            tooltip: _t.buscar,
            iconSize: 20,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 40, height: 40),
            onPressed: carregando
                ? null
                : () {
                    FocusScope.of(context).unfocus();
                    onBuscar();
                  },
            icon: const Icon(Icons.search),
          ),
        ],
      ),
    );
  }

  Widget _listaVazia(String texto) {
    return Expanded(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(texto, textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Widget _listaPaginada({
    required int quantidade,
    required IndexedWidgetBuilder itemBuilder,
    bool temMais = false,
    VoidCallback? onCarregarMais,
  }) {
    final mostrarRodape = temMais && onCarregarMais != null;
    return Expanded(
      child: ListView.builder(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: quantidade + (mostrarRodape ? 1 : 0),
        itemBuilder: (context, i) {
          if (i >= quantidade) {
            if (!_carregandoMais) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) onCarregarMais!();
              });
            }
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }
          return itemBuilder(context, i);
        },
      ),
    );
  }

  Widget _capa(String url, IconData icone, {bool selecionada = false}) {
    const lado = 88.0;
    final alternativo = Icon(selecionada ? Icons.graphic_eq : icone, size: 56);
    if (url.isEmpty) {
      return SizedBox(
        width: lado,
        height: lado,
        child: Center(child: alternativo),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.network(
        url,
        width: lado,
        height: lado,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => SizedBox(
          width: lado,
          height: lado,
          child: Center(child: alternativo),
        ),
      ),
    );
  }

  Widget _cabecalhoVoltar({
    required String titulo,
    String? subtitulo,
    required VoidCallback onVoltar,
  }) {
    return ListTile(
      leading: IconButton(
        tooltip: _t.voltar,
        icon: const Icon(Icons.arrow_back),
        onPressed: onVoltar,
      ),
      title: Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: subtitulo == null || subtitulo.isEmpty
          ? null
          : Text(subtitulo, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }

  Widget _abaRadio() {
    return Column(
      children: [
        _barraBusca(
          controller: _buscaController,
          label: _t.buscarEstacao,
          hint: _t.hintEstacao,
          onBuscar: _buscarEstacoes,
          carregando: _carregandoEstacoes,
        ),
        if (_carregandoEstacoes)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_estacoes.isEmpty)
          _listaVazia(_buscouEstacoes ? _t.vazioEstacoes : _t.destaqueEstacoes)
        else
          _listaPaginada(
            quantidade: _estacoes.length,
            temMais: _temMaisEstacoes,
            onCarregarMais: _carregarMaisEstacoes,
            itemBuilder: (context, i) {
              final estacao = _estacoes[i];
              final selecionada = _aoVivo && _urlEstacaoAtual == estacao.url;
              final detalhes = [
                if (estacao.tags.isNotEmpty)
                  estacao.tags.split(',').take(3).join(', '),
                if (estacao.pais.isNotEmpty) estacao.pais,
              ].join(' • ');
              return ListTile(
                selected: selecionada,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                titleAlignment: ListTileTitleAlignment.center,
                leading: _capa(
                  estacao.favicon,
                  Icons.radio_outlined,
                  selecionada: selecionada,
                ),
                title: Text(
                  estacao.nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: detalhes.isEmpty
                    ? null
                    : Text(
                        detalhes,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                onTap: () => _tocarEstacao(estacao),
              );
            },
          ),
      ],
    );
  }

  Widget _abaAudius() {
    return Column(
      children: [
        _barraBusca(
          controller: _buscaAudiusController,
          label: _t.buscarMusica,
          hint: _t.hintAudius,
          onBuscar: _buscarAudius,
          carregando: _carregandoAudius,
        ),
        if (_carregandoAudius)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_faixasAudius.isEmpty)
          _listaVazia(_buscouAudius ? _t.vazioMusicas : _t.destaqueAudius)
        else
          _listaPaginada(
            quantidade: _faixasAudius.length,
            temMais: _temMaisAudius,
            onCarregarMais: _carregarMaisAudius,
            itemBuilder: (context, i) {
              final faixa = _faixasAudius[i];
              final selecionada =
                  _fonte == FonteMidia.audius && i == _indiceAtual;
              final detalhes = [
                if (faixa.artista.isNotEmpty) faixa.artista,
                if (faixa.duracaoSegundos > 0) formatarDuracao(faixa.duracao),
              ].join(' • ');
              return ListTile(
                selected: selecionada,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                titleAlignment: ListTileTitleAlignment.center,
                leading: _capa(
                  faixa.capa,
                  Icons.music_note,
                  selecionada: selecionada,
                ),
                title: Text(
                  faixa.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: detalhes.isEmpty
                    ? null
                    : Text(
                        detalhes,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                onTap: () => _tocarFaixaAudius(i),
              );
            },
          ),
      ],
    );
  }

  Widget _abaPodcasts() {
    final podcast = _podcastAberto;
    if (podcast != null) {
      return Column(
        children: [
          _cabecalhoVoltar(
            titulo: podcast.titulo,
            subtitulo: podcast.artista,
            onVoltar: () => setState(() {
              _podcastAberto = null;
              _erros.remove(3);
            }),
          ),
          if (_carregandoEpisodios)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (_episodios.isEmpty)
            _listaVazia(_t.vazioEpisodios)
          else
            Expanded(
              child: ListView.builder(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: _episodios.length,
                itemBuilder: (context, i) {
                  final episodio = _episodios[i];
                  final selecionada =
                      _fonte == FonteMidia.podcast && i == _indiceAtual;
                  final detalhes = episodio.duracaoSegundos > 0
                      ? formatarDuracao(episodio.duracao)
                      : '';
                  return ListTile(
                    selected: selecionada,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    titleAlignment: ListTileTitleAlignment.center,
                    leading: _capa(
                      episodio.capa,
                      Icons.play_circle_outline,
                      selecionada: selecionada,
                    ),
                    title: Text(
                      episodio.titulo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: detalhes.isEmpty ? null : Text(detalhes),
                    onTap: () => _tocarEpisodio(i),
                  );
                },
              ),
            ),
        ],
      );
    }
    return Column(
      children: [
        _barraBusca(
          controller: _buscaPodcastController,
          label: _t.buscarPodcast,
          hint: _t.hintPodcast,
          onBuscar: _buscarPodcasts,
          carregando: _carregandoPodcasts,
        ),
        if (_carregandoPodcasts)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_podcasts.isEmpty)
          _listaVazia(_buscouPodcasts ? _t.vazioPodcasts : _t.destaquePodcasts)
        else
          _listaPaginada(
            quantidade: _podcasts.length,
            temMais: _temMaisPodcasts,
            onCarregarMais: _carregarMaisPodcasts,
            itemBuilder: (context, i) {
              final podcast = _podcasts[i];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                titleAlignment: ListTileTitleAlignment.center,
                leading: _capa(podcast.capa, Icons.podcasts),
                title: Text(
                  podcast.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: podcast.artista.isEmpty
                    ? null
                    : Text(
                        podcast.artista,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                onTap: () => _abrirPodcast(podcast),
              );
            },
          ),
      ],
    );
  }

  Widget _abaAcervo() {
    final item = _itemAcervoAberto;
    if (item != null) {
      return Column(
        children: [
          _cabecalhoVoltar(
            titulo: item.titulo,
            subtitulo: item.criador,
            onVoltar: () => setState(() {
              _itemAcervoAberto = null;
              _erros.remove(4);
            }),
          ),
          if (_carregandoFaixas)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (_faixasAcervo.isEmpty)
            _listaVazia(_t.vazioFaixas)
          else
            Expanded(
              child: ListView.builder(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: _faixasAcervo.length,
                itemBuilder: (context, i) {
                  final faixa = _faixasAcervo[i];
                  final selecionada =
                      _fonte == FonteMidia.acervo && i == _indiceAtual;
                  final detalhes = [
                    if (faixa.artista.isNotEmpty) faixa.artista,
                    if (faixa.duracaoSegundos > 0)
                      formatarDuracao(faixa.duracao),
                  ].join(' • ');
                  return ListTile(
                    selected: selecionada,
                    leading: Icon(
                      selecionada
                          ? Icons.graphic_eq
                          : Icons.music_note_outlined,
                    ),
                    title: Text(
                      faixa.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: detalhes.isEmpty
                        ? null
                        : Text(
                            detalhes,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                    onTap: () => _tocarFaixaAcervo(i),
                  );
                },
              ),
            ),
        ],
      );
    }
    return Column(
      children: [
        _barraBusca(
          controller: _buscaAcervoController,
          label: _t.buscarAcervo,
          hint: _t.hintAcervo,
          onBuscar: _buscarAcervo,
          carregando: _carregandoAcervo,
        ),
        if (_carregandoAcervo)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_itensAcervo.isEmpty)
          _listaVazia(_buscouAcervo ? _t.vazioAcervo : _t.destaqueAcervo)
        else
          _listaPaginada(
            quantidade: _itensAcervo.length,
            temMais: _temMaisAcervo,
            onCarregarMais: _carregarMaisAcervo,
            itemBuilder: (context, i) {
              final item = _itensAcervo[i];
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                titleAlignment: ListTileTitleAlignment.center,
                leading: _capa(item.capa, Icons.album_outlined),
                title: Text(
                  item.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: item.criador.isEmpty
                    ? null
                    : Text(
                        item.criador,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                onTap: () => _abrirItemAcervo(item),
              );
            },
          ),
      ],
    );
  }

  Widget _abaBandcamp() {
    return Column(
      children: [
        _barraBusca(
          controller: _buscaBandcampController,
          label: _t.buscarMusica,
          hint: _t.hintBandcamp,
          onBuscar: _buscarBandcamp,
          carregando: _carregandoBandcamp,
        ),
        if (_carregandoBandcamp)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_faixasBandcamp.isEmpty)
          _listaVazia(_buscouBandcamp ? _t.vazioMusicas : _t.destaqueBandcamp)
        else
          _listaPaginada(
            quantidade: _faixasBandcamp.length,
            itemBuilder: (context, i) {
              final faixa = _faixasBandcamp[i];
              final selecionada =
                  _fonte == FonteMidia.bandcamp && i == _indiceAtual;
              final detalhes = [
                if (faixa.artista.isNotEmpty) faixa.artista,
                if (faixa.album.isNotEmpty) faixa.album,
              ].join(' • ');
              return ListTile(
                selected: selecionada,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                titleAlignment: ListTileTitleAlignment.center,
                leading: _capa(
                  faixa.capa,
                  Icons.album_outlined,
                  selecionada: selecionada,
                ),
                title: Text(
                  faixa.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: detalhes.isEmpty
                    ? null
                    : Text(
                        detalhes,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                onTap: () => _tocarFaixaBandcamp(i),
              );
            },
          ),
      ],
    );
  }

  Widget _abaSoundCloud() {
    return Column(
      children: [
        _barraBusca(
          controller: _buscaSoundCloudController,
          label: _t.buscarMusica,
          hint: _t.hintSoundCloud,
          onBuscar: _buscarSoundCloud,
          carregando: _carregandoSoundCloud,
        ),
        if (_carregandoSoundCloud)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_faixasSoundCloud.isEmpty)
          _listaVazia(
            _buscouSoundCloud ? _t.vazioMusicas : _t.destaqueSoundCloud,
          )
        else
          _listaPaginada(
            quantidade: _faixasSoundCloud.length,
            temMais: _temMaisSoundCloud,
            onCarregarMais: _carregarMaisSoundCloud,
            itemBuilder: (context, i) {
              final faixa = _faixasSoundCloud[i];
              final selecionada =
                  _fonte == FonteMidia.soundcloud && i == _indiceAtual;
              final detalhes = [
                if (faixa.artista.isNotEmpty) faixa.artista,
                if (faixa.duracaoSegundos > 0) formatarDuracao(faixa.duracao),
                if (faixa.previa) _t.previa30,
              ].join(' • ');
              return ListTile(
                selected: selecionada,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                titleAlignment: ListTileTitleAlignment.center,
                leading: _capa(
                  faixa.capa,
                  Icons.cloud_outlined,
                  selecionada: selecionada,
                ),
                title: Text(
                  faixa.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: detalhes.isEmpty
                    ? null
                    : Text(
                        detalhes,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                onTap: () => _tocarFaixaSoundCloud(i),
              );
            },
          ),
      ],
    );
  }

  Widget _abaYouTubeMusic() {
    return Column(
      children: [
        _barraBusca(
          controller: _buscaYouTubeMusicController,
          label: _t.buscarMusica,
          hint: _t.hintYouTubeMusic,
          onBuscar: _buscarYouTubeMusic,
          carregando: _carregandoYouTubeMusic,
        ),
        if (_carregandoYouTubeMusic)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_faixasYouTubeMusic.isEmpty)
          _listaVazia(
            _buscouYouTubeMusic ? _t.vazioMusicas : _t.destaqueYouTubeMusic,
          )
        else
          _listaPaginada(
            quantidade: _faixasYouTubeMusic.length,
            itemBuilder: (context, i) {
              final faixa = _faixasYouTubeMusic[i];
              final selecionada =
                  _fonte == FonteMidia.youtubeMusic && i == _indiceAtual;
              final detalhes = [
                if (faixa.artista.isNotEmpty) faixa.artista,
                if (faixa.album.isNotEmpty) faixa.album,
                if (faixa.duracaoSegundos > 0) formatarDuracao(faixa.duracao),
              ].join(' • ');
              return ListTile(
                selected: selecionada,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                titleAlignment: ListTileTitleAlignment.center,
                leading: _capa(
                  faixa.capa,
                  Icons.music_video_outlined,
                  selecionada: selecionada,
                ),
                title: Text(
                  faixa.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: detalhes.isEmpty
                    ? null
                    : Text(
                        detalhes,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                onTap: () => _tocarFaixaYouTubeMusic(i),
              );
            },
          ),
      ],
    );
  }

  Future<void> _escolherAudioIa() async {
    try {
      final arquivos = await FilePicker.pickFiles(type: FileType.audio);
      final caminho = arquivos.isEmpty ? null : arquivos.first.path;
      if (caminho == null || !mounted) return;
      setState(() {
        _iaArquivoOrigem = caminho;
        _iaAnalise = null;
        _iaErro = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _iaErro = _t.erroIaMusica(e));
    }
  }

  Future<void> _analisarAudioIa() async {
    if (_iaArquivoOrigem.isEmpty) {
      setState(() => _iaErro = _t.aiSemOrigem);
      return;
    }
    setState(() {
      _iaAnalisando = true;
      _iaErro = null;
    });
    try {
      final analise = await iaAnalisarFonte(_iaArquivoOrigem);
      if (!mounted) return;
      setState(() {
        _iaAnalise = analise;
        _iaAnalisando = false;
        if (analise.letras.isNotEmpty) {
          _iaLetrasController.text = analise.letras;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _iaAnalisando = false;
        _iaErro = _t.erroIaMusica(e);
      });
    }
  }

  Future<void> _gerarLetraIa() async {
    final conceito = _iaConceitoController.text.trim();
    if (conceito.isEmpty) {
      setState(() => _iaErro = _t.aiSemConceito);
      return;
    }
    setState(() {
      _iaGerandoLetra = true;
      _iaErro = null;
    });
    try {
      final estilo = _iaEstiloController.text.trim();
      final letra = await iaEscreverLetra(
        conceito: conceito,
        estilo: estilo.isEmpty ? 'pop' : estilo,
        idioma: _iaIdiomaLetra,
        estrutura:
            'Verse – Chorus – Verse – Chorus – Bridge – Chorus – Outro',
      );
      if (!mounted) return;
      setState(() {
        _iaLetrasController.text = letra;
        _iaGerandoLetra = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _iaGerandoLetra = false;
        _iaErro = _t.erroIaMusica(e);
      });
    }
  }

  Future<void> _gerarMusicaIa() async {
    final estiloBase = _iaEstiloController.text.trim();
    if (estiloBase.isEmpty) {
      setState(() {
        _iaErro = _t.aiSemEstilo;
        _iaStatus = '';
      });
      return;
    }
    if (_iaCover && _iaArquivoOrigem.isEmpty) {
      setState(() {
        _iaErro = _t.aiSemOrigem;
        _iaStatus = '';
      });
      return;
    }
    final letras = _iaInstrumental ? '' : _iaLetrasController.text.trim();
    if (!_iaInstrumental && letras.isEmpty) {
      setState(() {
        _iaErro = _t.aiSemLetras;
        _iaStatus = '';
      });
      return;
    }
    var estilo = estiloBase;
    if (_iaInstrumental) {
      estilo = '$estilo, instrumental, no vocals';
    } else if (_iaAcapela) {
      estilo = '$estilo, a cappella, voices only, no instruments';
    }
    final modo = _iaInstrumental
        ? 'off'
        : _iaCover
        ? 'full'
        : _iaModo;
    final abc = _iaCover ? (_iaAnalise?.abc ?? '') : '';
    final arquivoOrigem = _iaCover ? _iaArquivoOrigem : '';
    setState(() {
      _iaGerandoMusica = true;
      _iaErro = null;
      _iaStatus = _t.aiGerando;
    });
    try {
      final url = await iaGerarMusica(
        estilo: estilo,
        letras: letras,
        modo: modo,
        abc: abc,
        arquivoOrigem: arquivoOrigem,
        seed: DateTime.now().millisecondsSinceEpoch % 1000000,
        aoStatus: (status) {
          if (mounted) setState(() => _iaStatus = status);
        },
      );
      if (!mounted) return;
      final titulo = estiloBase.length > 60
          ? '${estiloBase.substring(0, 60)}...'
          : estiloBase;
      setState(() {
        _iaGerandoMusica = false;
        _iaStatus = '';
        _iaResultados.add((titulo, url));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _iaGerandoMusica = false;
        _iaStatus = '';
        _iaErro = _t.erroIaMusica(e);
      });
    }
  }

  Future<void> _tocarIa(String titulo, String url) async {
    await _tocar(
      source: AudioSource.uri(
        Uri.parse(url),
        tag: MediaItem(
          id: 'ia:$url',
          album: 'AI-Music',
          title: titulo,
          artist: _t.aiMusic,
        ),
      ),
      fonte: FonteMidia.ia,
      titulo: '$titulo — AI-Music',
      indice: null,
    );
  }

  Widget _abaIaMusica() {
    final cor = Theme.of(context).colorScheme;
    final ocupado = _iaGerandoMusica || _iaAnalisando || _iaGerandoLetra;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment<bool>(
              value: false,
              label: Text(_t.aiCriarMusica, textAlign: TextAlign.center),
            ),
            ButtonSegment<bool>(
              value: true,
              label: Text(_t.aiCover, textAlign: TextAlign.center),
            ),
          ],
          selected: {_iaCover},
          onSelectionChanged: _iaGerandoMusica
              ? null
              : (selecao) => setState(() => _iaCover = selecao.first),
        ),
        const SizedBox(height: 12),
        if (_iaCover) ...[
          Text(_t.aiArquivoOrigem, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: ocupado ? null : _escolherAudioIa,
            icon: const Icon(Icons.audio_file_outlined),
            label: Text(_t.aiEscolherAudio),
          ),
          if (_iaArquivoOrigem.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _iaArquivoOrigem.split(Platform.pathSeparator).last,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: _iaArquivoOrigem.isEmpty || ocupado
                ? null
                : _analisarAudioIa,
            icon: _iaAnalisando
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.music_note),
            label: Text(_iaAnalisando ? _t.aiAnalisando : _t.aiAnalisar),
          ),
          if (_iaAnalise != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _t.aiAnaliseOk,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: cor.primary),
              ),
            ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _iaEstiloController,
          decoration: InputDecoration(
            labelText: _t.aiEstilo,
            hintText: _t.aiEstiloDica,
            border: const OutlineInputBorder(),
          ),
          maxLines: 2,
          minLines: 1,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(_t.aiInstrumental),
          value: _iaInstrumental,
          onChanged: _iaGerandoMusica
              ? null
              : (valor) => setState(() {
                  _iaInstrumental = valor;
                  if (valor) _iaAcapela = false;
                }),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(_t.aiAcapela),
          value: _iaAcapela,
          onChanged: _iaGerandoMusica
              ? null
              : (valor) => setState(() {
                  _iaAcapela = valor;
                  if (valor) _iaInstrumental = false;
                }),
        ),
        if (!_iaInstrumental) ...[
          Text(_t.aiModoLetra, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          Text(_t.aiModoLetraDica, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'full', label: Text(_t.aiModoCompleto)),
              ButtonSegment(value: 'melody', label: Text(_t.aiModoMelodia)),
              ButtonSegment(value: 'off', label: Text(_t.aiModoRapido)),
            ],
            selected: {_iaModo},
            onSelectionChanged: _iaGerandoMusica || _iaCover
                ? null
                : (selecao) => setState(() => _iaModo = selecao.first),
          ),
          const SizedBox(height: 12),
          Text(_t.aiLetras, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          TextField(
            controller: _iaLetrasController,
            decoration: InputDecoration(
              hintText: _t.aiLetrasDica,
              border: const OutlineInputBorder(),
            ),
            maxLines: 6,
            minLines: 3,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _iaConceitoController,
            decoration: InputDecoration(
              labelText: _t.aiConceito,
              hintText: _t.aiConceitoDica,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _iaIdiomaLetra,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: _t.aiIdioma,
              border: const OutlineInputBorder(),
            ),
            items: [
              for (final idioma in iaIdiomasLetra)
                DropdownMenuItem(
                  value: idioma.$1,
                  child: Text(
                    _textos.ingles ? idioma.$1 : idioma.$2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _iaGerandoLetra
                ? null
                : (valor) {
                    if (valor != null) {
                      setState(() => _iaIdiomaLetra = valor);
                    }
                  },
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: ocupado ? null : _gerarLetraIa,
              icon: _iaGerandoLetra
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.edit_note),
              label: Text(_t.aiGerarLetra),
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _iaGerandoMusica ? null : _gerarMusicaIa,
          icon: _iaGerandoMusica
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.auto_awesome),
          label: Text(_t.aiGerar),
        ),
        if (_iaGerandoMusica || _iaStatus.isNotEmpty) ...[
          const SizedBox(height: 8),
          if (_iaGerandoMusica) const LinearProgressIndicator(),
          if (_iaStatus.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _iaStatus,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
        if (_iaErro != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cor.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _iaErro!,
              style: TextStyle(color: cor.onErrorContainer),
            ),
          ),
        ],
        if (_iaResultados.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(_t.aiResultado, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          for (var i = _iaResultados.length - 1; i >= 0; i--)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.auto_awesome),
                title: Text(
                  _iaResultados[i].$1,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  tooltip: _t.tocar,
                  icon: const Icon(Icons.play_circle),
                  onPressed: () =>
                      _tocarIa(_iaResultados[i].$1, _iaResultados[i].$2),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _reconhecerMusica() async {
    if (_ouvindo || _identificando) return;
    final tocandoAntes = _player.playing;
    if (tocandoAntes) {
      await _player.pause();
    }
    setState(() {
      _ouvindo = true;
      _identificando = false;
      _reconhecida = null;
      _erroReconhecer = null;
    });
    try {
      final resultado = await _reconhecedor.reconhecer(
        segundos: 6,
        aoProcessar: () {
          if (!mounted) return;
          setState(() {
            _ouvindo = false;
            _identificando = true;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _ouvindo = false;
        _identificando = false;
        _reconhecida = resultado;
        if (resultado == null) _erroReconhecer = _t.musicaNaoReconhecida;
      });
    } catch (e) {
      if (!mounted) return;
      final mensagem = e.toString();
      setState(() {
        _ouvindo = false;
        _identificando = false;
        _erroReconhecer = mensagem.contains('permiss')
            ? _t.permissaoMicrofone
            : _t.erroReconhecer(mensagem);
      });
    } finally {
      if (tocandoAntes && mounted) {
        await _player.play();
      }
    }
  }

  void _buscarNoYouTubeMusic() {
    final reconhecida = _reconhecida;
    if (reconhecida == null) return;
    final consulta = '${reconhecida.titulo} ${reconhecida.artista}'.trim();
    _buscaYouTubeMusicController.text = consulta;
    setState(() => _aba = 7);
    _carregarYouTubeMusic(consulta);
  }

  Widget _abaReconhecer() {
    final cor = Theme.of(context).colorScheme;
    final ocupado = _ouvindo || _identificando;
    final reconhecida = _reconhecida;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      children: [
        Center(
          child: Column(
            children: [
              SizedBox(
                width: 120,
                height: 120,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    shape: const CircleBorder(),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: ocupado ? null : _reconhecerMusica,
                  child: Icon(
                    _ouvindo ? Icons.graphic_eq : Icons.mic,
                    size: 48,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_ouvindo) ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 10),
                Text(_t.ouvindo, textAlign: TextAlign.center),
              ] else if (_identificando) ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 10),
                Text(_t.identificando, textAlign: TextAlign.center),
              ] else
                Text(_t.toqueParaReconhecer, textAlign: TextAlign.center),
              if (_erroReconhecer != null) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: cor.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _erroReconhecer!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cor.onErrorContainer),
                  ),
                ),
              ],
              if (reconhecida != null) ...[
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        if (reconhecida.capa.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              reconhecida.capa,
                              width: 180,
                              height: 180,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const SizedBox(
                                width: 180,
                                height: 180,
                                child: Center(
                                  child: Icon(Icons.music_note, size: 64),
                                ),
                              ),
                            ),
                          )
                        else
                          const Icon(Icons.music_note, size: 64),
                        const SizedBox(height: 12),
                        Text(
                          reconhecida.titulo,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (reconhecida.artista.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            reconhecida.artista,
                            textAlign: TextAlign.center,
                          ),
                        ],
                        if (reconhecida.album.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            reconhecida.album,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: cor.onSurfaceVariant),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _reconhecerMusica,
                              icon: const Icon(Icons.mic),
                              label: Text(_t.ouvirDeNovo),
                            ),
                            FilledButton.icon(
                              onPressed: _buscarNoYouTubeMusic,
                              icon: const Icon(Icons.search),
                              label: Text(_t.buscarNoYouTube),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _abrirAgoraTocando() {
    if (_itemAtual == null || _telaCheia) return;
    setState(() {
      _telaCheia = true;
      _arrastoAgoraTocando = 0;
    });
  }

  void _fecharAgoraTocando() {
    setState(() {
      _telaCheia = false;
      _arrastoAgoraTocando = 0;
    });
  }

  Widget _telaAgoraTocando(MediaItem item) {
    final cor = Theme.of(context).colorScheme;
    final arte = item.artUri;
    final capa = arte != null && arte.toString().startsWith('http')
        ? Image.network(
            arte.toString(),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _capaAlternativa(cor),
          )
        : _capaAlternativa(cor);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: (detalhes) {
        final novo = _arrastoAgoraTocando + detalhes.delta.dy;
        setState(() => _arrastoAgoraTocando = novo < 0 ? 0 : novo);
      },
      onVerticalDragEnd: (detalhes) {
        final velocidade = detalhes.primaryVelocity ?? 0;
        if (_arrastoAgoraTocando > 110 || velocidade > 700) {
          _fecharAgoraTocando();
        } else if (_arrastoAgoraTocando > 0) {
          setState(() => _arrastoAgoraTocando = 0);
        }
      },
      child: Transform.translate(
        offset: Offset(0, _arrastoAgoraTocando),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: _t.fechar,
                      icon: const Icon(Icons.keyboard_arrow_down),
                      onPressed: _fecharAgoraTocando,
                    ),
                    Expanded(
                      child: Text(
                        _t.tocandoAgora,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: capa,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  item.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if ((item.artist ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.artist!,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: cor.onSurfaceVariant),
                  ),
                ],
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: _aoVivo ? null : () => _abrirLetras(item),
                  icon: const Icon(Icons.lyrics_outlined, size: 18),
                  label: Text(_t.letras),
                ),
                const SizedBox(height: 8),
                if (!_aoVivo) _sliderReproducao(),
                const SizedBox(height: 8),
                _botoesControle(grande: true),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _abrirLetras(MediaItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PainelLetras(
        item: item,
        textos: _textos,
        cache: _cacheLetras,
      ),
    );
  }

  Widget _capaAlternativa(ColorScheme cor) {
    return ColoredBox(
      color: cor.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.music_note, size: 96, color: cor.onSurfaceVariant),
      ),
    );
  }

  Widget _botoesControle({bool grande = false}) {
    return StreamBuilder<PlayerState>(
      stream: _player.playerStateStream,
      builder: (context, snapshot) {
        final tocando = snapshot.data?.playing ?? _player.playing;
        return Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: _t.anterior,
              iconSize: grande ? 38 : 22,
              padding: EdgeInsets.zero,
              constraints: BoxConstraints.tightFor(
                width: grande ? 64 : 36,
                height: grande ? 52 : 34,
              ),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.skip_previous),
              onPressed: _aoVivo ? null : _paraAnterior,
            ),
            IconButton(
              tooltip: tocando ? _t.pausar : _t.tocar,
              iconSize: grande ? 64 : 32,
              padding: EdgeInsets.zero,
              constraints: BoxConstraints.tightFor(
                width: grande ? 80 : 40,
                height: grande ? 68 : 36,
              ),
              visualDensity: VisualDensity.compact,
              icon: Icon(tocando ? Icons.pause_circle : Icons.play_circle),
              onPressed: _alternarReproducao,
            ),
            IconButton(
              tooltip: _t.proxima,
              iconSize: grande ? 38 : 22,
              padding: EdgeInsets.zero,
              constraints: BoxConstraints.tightFor(
                width: grande ? 64 : 36,
                height: grande ? 52 : 34,
              ),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.skip_next),
              onPressed: _aoVivo ? null : _paraProxima,
            ),
          ],
        );
      },
    );
  }

  Widget _sliderReproducao() {
    final estiloTempo = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(fontSize: 11);
    return StreamBuilder<Duration?>(
      stream: _player.durationStream,
      builder: (context, snapshotDuracao) {
        final duracao = snapshotDuracao.data ?? Duration.zero;
        return StreamBuilder<Duration>(
          stream: _player.positionStream,
          builder: (context, snapshotPosicao) {
            final posicaoBruta = snapshotPosicao.data ?? Duration.zero;
            final posicao = posicaoBruta > duracao && duracao > Duration.zero
                ? duracao
                : posicaoBruta;
            final maximo = duracao.inMilliseconds <= 0
                ? 1.0
                : duracao.inMilliseconds.toDouble();
            return Row(
              children: [
                Text(formatarDuracao(posicao), style: estiloTempo),
                Expanded(
                  child: SizedBox(
                    height: 22,
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 2,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 5,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 11,
                        ),
                      ),
                      child: Slider(
                        value: posicao.inMilliseconds.toDouble().clamp(
                          0,
                          maximo,
                        ),
                        max: maximo,
                        onChanged: duracao > Duration.zero
                            ? (valor) => _player.seek(
                                Duration(milliseconds: valor.round()),
                              )
                            : null,
                      ),
                    ),
                  ),
                ),
                Text(formatarDuracao(duracao), style: estiloTempo),
              ],
            );
          },
        );
      },
    );
  }

  Widget _barraDeReproducao(String titulo) {
    final cor = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _abrirAgoraTocando,
      onVerticalDragEnd: (detalhes) {
        if ((detalhes.primaryVelocity ?? 0) < -150) _abrirAgoraTocando();
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 2, 8, 2),
        decoration: BoxDecoration(
          color: cor.surfaceContainerHigh,
          border: Border(top: BorderSide(color: cor.outlineVariant)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(
                      context,
                    ).textTheme.titleSmall?.copyWith(fontSize: 13),
                  ),
                ),
                if (_aoVivo)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.sensors, size: 14, color: cor.primary),
                        const SizedBox(width: 4),
                        Text(_t.aoVivo, style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                  ),
                _botoesControle(),
              ],
            ),
            if (!_aoVivo) _sliderReproducao(),
          ],
        ),
      ),
    );
  }
}

class _PainelLetras extends StatefulWidget {
  const _PainelLetras({
    required this.item,
    required this.textos,
    required this.cache,
  });

  final MediaItem item;
  final Textos textos;
  final Map<String, Letras?> cache;

  @override
  State<_PainelLetras> createState() => _PainelLetrasState();
}

class _PainelLetrasState extends State<_PainelLetras> {
  Letras? _letras;
  bool _carregando = true;
  String? _erro;

  Textos get _t => widget.textos;

  String get _chave =>
      '${widget.item.id}|${widget.item.title}|${widget.item.artist ?? ''}';

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    if (widget.cache.containsKey(_chave)) {
      setState(() {
        _letras = widget.cache[_chave];
        _carregando = false;
        _erro = _letras == null ? _t.nenhumaLetra : null;
      });
      return;
    }
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final resultado = await buscarLetras(
        widget.item.title,
        widget.item.artist ?? '',
      );
      if (!mounted) return;
      widget.cache[_chave] = resultado;
      setState(() {
        _letras = resultado;
        _carregando = false;
        if (resultado == null) _erro = _t.nenhumaLetra;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = _t.erroLetras(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cor = Theme.of(context).colorScheme;
    final alturaMaxima = MediaQuery.of(context).size.height * 0.8;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: alturaMaxima),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if ((widget.item.artist ?? '').isNotEmpty)
                          Text(
                            widget.item.artist!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: cor.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: _t.fechar,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 16),
              if (_carregando)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Column(
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 12),
                      Text(_t.carregandoLetras),
                    ],
                  ),
                )
              else if (_erro != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: [
                      Text(_erro!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _carregar,
                        icon: const Icon(Icons.refresh),
                        label: Text(_t.buscarLetras),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: SingleChildScrollView(
                    child: SelectableText(
                      _letras?.texto ?? '',
                      style: const TextStyle(height: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PainelConfiguracoes extends StatefulWidget {
  const _PainelConfiguracoes({
    required this.textos,
    required this.filtros,
    required this.aoMudarIdioma,
    required this.aoAplicarFiltros,
  });

  final Textos textos;
  final Filtros filtros;
  final ValueChanged<Textos> aoMudarIdioma;
  final ValueChanged<Filtros> aoAplicarFiltros;

  @override
  State<_PainelConfiguracoes> createState() => _PainelConfiguracoesState();
}

class _PainelConfiguracoesState extends State<_PainelConfiguracoes> {
  late bool _ingles = widget.textos.ingles;
  late final Filtros _filtros = Filtros.copia(widget.filtros);

  Textos get _t => _ingles ? Textos.en : Textos.pt;

  List<int> get _anos {
    final atual = DateTime.now().year;
    return [for (var ano = atual; ano >= 1950; ano--) ano];
  }

  Widget _seletor({
    required String rotulo,
    required String valor,
    required List<(String, String)> opcoes,
    required ValueChanged<String> aoMudar,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: rotulo,
          border: const OutlineInputBorder(),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: valor,
            isExpanded: true,
            isDense: true,
            items: [
              DropdownMenuItem<String>(
                value: '',
                child: Text(_t.todos, overflow: TextOverflow.ellipsis),
              ),
              for (final opcao in opcoes)
                DropdownMenuItem<String>(
                  value: opcao.$1,
                  child: Text(opcao.$2, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (novo) {
              if (novo != null) {
                setState(() => aoMudar(novo));
              }
            },
          ),
        ),
      ),
    );
  }

  List<(String, String)> _traduzir(List<(String, String, String)> opcoes) => [
    for (final opcao in opcoes) (opcao.$1, _ingles ? opcao.$3 : opcao.$2),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _t.configuracoes,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Text(
                _t.configIdioma,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment<bool>(value: false, label: Text(_t.portugues)),
                  ButtonSegment<bool>(
                    value: true,
                    label: Text(_t.inglesRotulo),
                  ),
                ],
                selected: {_ingles},
                onSelectionChanged: (selecao) {
                  setState(() => _ingles = selecao.first);
                  widget.aoMudarIdioma(_t);
                },
              ),
              const Divider(height: 24),
              Text(
                _t.configFiltros,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              Text(
                _t.configFiltrosDica,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              _seletor(
                rotulo: _t.filtroRegiao,
                valor: _filtros.regiao,
                opcoes: _traduzir(_opcoesRegiao),
                aoMudar: (valor) => _filtros.regiao = valor,
              ),
              _seletor(
                rotulo: _t.filtroIdioma,
                valor: _filtros.idioma,
                opcoes: _traduzir(_opcoesIdioma),
                aoMudar: (valor) => _filtros.idioma = valor,
              ),
              _seletor(
                rotulo: _t.filtroGenero,
                valor: _filtros.genero,
                opcoes: _traduzir(_opcoesGenero),
                aoMudar: (valor) => _filtros.genero = valor,
              ),
              _seletor(
                rotulo: _t.filtroAno,
                valor: _filtros.ano,
                opcoes: [for (final ano in _anos) ('$ano', '$ano')],
                aoMudar: (valor) => _filtros.ano = valor,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.aoAplicarFiltros(Filtros());
                      },
                      child: Text(_t.limparFiltros),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        final novos = Filtros.copia(_filtros);
                        Navigator.of(context).pop();
                        widget.aoAplicarFiltros(novos);
                      },
                      child: Text(_t.aplicarFiltros),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
