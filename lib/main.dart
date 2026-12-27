import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'fontes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.sambajam.meu_player.channel.audio',
    androidNotificationChannelName: 'Reprodução de áudio',
    androidNotificationOngoing: true,
  );
  runApp(const JamPlayerApp());
}

enum FonteMidia { nenhuma, arquivo, radio, audius, jiosaavn, podcast, acervo }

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
  final List<FaixaJioSaavn> _faixasJioSaavn = [];
  final TextEditingController _buscaController = TextEditingController();
  final TextEditingController _buscaAudiusController = TextEditingController();
  final TextEditingController _buscaJioSaavnController =
      TextEditingController();
  final TextEditingController _buscaPodcastController = TextEditingController();
  final TextEditingController _buscaAcervoController = TextEditingController();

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
  bool _carregandoJioSaavn = false;
  bool _buscouJioSaavn = false;
  bool _carregandoPodcasts = false;
  bool _buscouPodcasts = false;
  bool _carregandoEpisodios = false;
  bool _carregandoAcervo = false;
  bool _buscouAcervo = false;
  bool _carregandoFaixas = false;
  String? _erro;

  bool get _aoVivo => _fonte == FonteMidia.radio;

  static const _cabecalhos = {'User-Agent': userAgentApp};

  @override
  void dispose() {
    _buscaController.dispose();
    _buscaAudiusController.dispose();
    _buscaJioSaavnController.dispose();
    _buscaPodcastController.dispose();
    _buscaAcervoController.dispose();
    _player.dispose();
    super.dispose();
  }

  void _mostrarErro(String mensagem) {
    if (!mounted) return;
    setState(() => _erro = mensagem);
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
        _erro = null;
        _musicas.addAll(caminhos.map(Musica.doArquivo));
      });
    } catch (e) {
      _mostrarErro('Não foi possível abrir os arquivos: $e');
    }
  }

  Future<void> _tocar({
    required AudioSource source,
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
        _urlEstacaoAtual = urlEstacao;
        _erro = null;
      });
      await _player.play();
    } catch (e) {
      _mostrarErro('Não foi possível tocar "${nomeParaErro ?? titulo}": $e');
    }
  }

  Future<void> _tocarMusica(int indice) async {
    final musica = _musicas[indice];
    await _tocar(
      source: AudioSource.file(
        musica.caminho,
        tag: MediaItem(
          id: 'arquivo:${musica.caminho}',
          album: 'Arquivos',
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
          album: 'Rádio',
          title: estacao.nome,
          artist: 'Transmissão ao vivo',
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

  Future<void> _tocarFaixaJioSaavn(int indice) async {
    final faixa = _faixasJioSaavn[indice];
    await _tocar(
      source: AudioSource.uri(
        Uri.parse(faixa.url),
        tag: MediaItem(
          id: 'jiosaavn:${faixa.id}',
          album: 'JioSaavn',
          title: faixa.titulo,
          artist: faixa.artista,
          artUri: _uriCapa(faixa.capa),
        ),
      ),
      fonte: FonteMidia.jiosaavn,
      titulo: faixa.tituloComArtista,
      indice: indice,
      nomeParaErro: faixa.titulo,
    );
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
    } else {
      await _player.play();
    }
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
      case FonteMidia.jiosaavn:
        if (_faixasJioSaavn.isNotEmpty) {
          final atual = _indiceAtual ?? 0;
          await _tocarFaixaJioSaavn(
            atual > 0 ? atual - 1 : _faixasJioSaavn.length - 1,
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
      case FonteMidia.jiosaavn:
        if (_faixasJioSaavn.isNotEmpty) {
          final atual = _indiceAtual ?? _faixasJioSaavn.length - 1;
          await _tocarFaixaJioSaavn(
            atual < _faixasJioSaavn.length - 1 ? atual + 1 : 0,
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
        break;
    }
  }

  Future<void> _carregarEstacoes(String busca) async {
    setState(() {
      _carregandoEstacoes = true;
      _erro = null;
    });
    try {
      final parametros = <String, String>{
        'limit': '30',
        'hidebroken': 'true',
        'order': 'clickcount',
        'reverse': 'true',
      };
      final termo = busca.trim();
      if (termo.isNotEmpty) parametros['name'] = termo;
      final uri = Uri.parse(
        radioBrowserUrl,
      ).replace(queryParameters: parametros);
      final resposta = await http.get(uri, headers: _cabecalhos);
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoEstacoes = false;
          _buscouEstacoes = true;
          _erro = 'A busca de estações falhou (código ${resposta.statusCode}).';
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
        if (estacoes.isEmpty) {
          _erro = 'Nenhuma estação encontrada para "$termo".';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregandoEstacoes = false;
        _buscouEstacoes = true;
        _erro = 'Sem conexão com a busca de estações: $e';
      });
    }
  }

  Future<void> _carregarAudius(String busca) async {
    setState(() {
      _carregandoAudius = true;
      _erro = null;
    });
    try {
      final termo = busca.trim();
      final Uri uri;
      if (termo.isEmpty) {
        uri = Uri.parse(
          '$audiusApiUrl/tracks/trending',
        ).replace(queryParameters: {'app_name': audiusAppName, 'limit': '30'});
      } else {
        uri = Uri.parse('$audiusApiUrl/tracks/search').replace(
          queryParameters: {
            'query': termo,
            'app_name': audiusAppName,
            'limit': '30',
          },
        );
      }
      final resposta = await http.get(uri, headers: _cabecalhos);
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoAudius = false;
          _buscouAudius = true;
          _erro = 'A busca do Audius falhou (código ${resposta.statusCode}).';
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
        if (faixas.isEmpty) {
          _erro = termo.isEmpty
              ? 'Nenhuma música em destaque no Audius.'
              : 'Nenhuma música encontrada para "$termo" no Audius.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregandoAudius = false;
        _buscouAudius = true;
        _erro = 'Sem conexão com o Audius: $e';
      });
    }
  }

  Future<void> _carregarJioSaavn(String busca) async {
    final termo = busca.trim().isEmpty ? jioSaavnTermoDestaque : busca.trim();
    setState(() {
      _carregandoJioSaavn = true;
      _erro = null;
    });
    try {
      final uri = Uri.parse(
        jioSaavnBuscaUrl,
      ).replace(queryParameters: {'query': termo, 'limit': '30'});
      final resposta = await http.get(uri, headers: _cabecalhos);
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoJioSaavn = false;
          _buscouJioSaavn = true;
          _erro = 'A busca do JioSaavn falhou (código ${resposta.statusCode}).';
        });
        return;
      }
      final faixas = parsearFaixasJioSaavn(resposta.body);
      setState(() {
        _faixasJioSaavn
          ..clear()
          ..addAll(faixas);
        _carregandoJioSaavn = false;
        _buscouJioSaavn = true;
        if (faixas.isEmpty) {
          _erro = busca.trim().isEmpty
              ? 'Nenhuma música em destaque no JioSaavn.'
              : 'Nenhuma música encontrada para "${busca.trim()}" no JioSaavn.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregandoJioSaavn = false;
        _buscouJioSaavn = true;
        _erro = 'Sem conexão com o JioSaavn: $e';
      });
    }
  }

  Future<void> _carregarPodcasts(String busca) async {
    final termo = busca.trim().isEmpty ? 'podcast' : busca.trim();
    setState(() {
      _carregandoPodcasts = true;
      _podcastAberto = null;
      _erro = null;
    });
    try {
      final uri = Uri.parse(itunesSearchUrl).replace(
        queryParameters: {
          'media': 'podcast',
          'entity': 'podcast',
          'term': termo,
          'limit': '30',
        },
      );
      final resposta = await http.get(uri, headers: _cabecalhos);
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoPodcasts = false;
          _buscouPodcasts = true;
          _erro = 'A busca de podcasts falhou (código ${resposta.statusCode}).';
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
        if (podcasts.isEmpty) {
          _erro = 'Nenhum podcast encontrado para "$termo".';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregandoPodcasts = false;
        _buscouPodcasts = true;
        _erro = 'Sem conexão com a busca de podcasts: $e';
      });
    }
  }

  Future<void> _abrirPodcast(Podcast podcast) async {
    setState(() {
      _podcastAberto = podcast;
      _episodios.clear();
      _carregandoEpisodios = true;
      _erro = null;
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
          _erro = 'O feed do podcast falhou (código ${resposta.statusCode}).';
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
          _erro = 'Nenhum episódio encontrado neste podcast.';
        }
      });
    } catch (e) {
      if (!mounted || _podcastAberto?.feedUrl != podcast.feedUrl) return;
      setState(() {
        _carregandoEpisodios = false;
        _erro = 'Não foi possível carregar os episódios: $e';
      });
    }
  }

  Future<void> _carregarAcervo(String busca) async {
    final termo = busca.trim().replaceAll('"', ' ');
    final consulta = termo.isEmpty
        ? 'mediatype:audio AND subject:music'
        : 'mediatype:audio AND (title:"$termo" OR creator:"$termo" OR subject:"$termo")';
    setState(() {
      _carregandoAcervo = true;
      _itemAcervoAberto = null;
      _erro = null;
    });
    try {
      final uri = Uri.parse(archiveSearchUrl).replace(
        queryParameters: {
          'q': consulta,
          'fl[]': ['identifier', 'title', 'creator'],
          'sort[]': 'downloads desc',
          'rows': '30',
          'output': 'json',
        },
      );
      final resposta = await http.get(uri, headers: _cabecalhos);
      if (!mounted) return;
      if (resposta.statusCode != 200) {
        setState(() {
          _carregandoAcervo = false;
          _buscouAcervo = true;
          _erro = 'A busca do Acervo falhou (código ${resposta.statusCode}).';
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
        if (itens.isEmpty) {
          _erro = termo.isEmpty
              ? 'Nenhum áudio em destaque no Acervo.'
              : 'Nenhum áudio encontrado para "$termo" no Acervo.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregandoAcervo = false;
        _buscouAcervo = true;
        _erro = 'Sem conexão com o Acervo: $e';
      });
    }
  }

  Future<void> _abrirItemAcervo(ItemAcervo item) async {
    setState(() {
      _itemAcervoAberto = item;
      _faixasAcervo.clear();
      _carregandoFaixas = true;
      _erro = null;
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
          _erro = 'Os dados do item falharam (código ${resposta.statusCode}).';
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
          _erro = 'Nenhuma faixa MP3 encontrada neste item.';
        }
      });
    } catch (e) {
      if (!mounted || _itemAcervoAberto?.id != item.id) return;
      setState(() {
        _carregandoFaixas = false;
        _erro = 'Não foi possível carregar as faixas: $e';
      });
    }
  }

  void _buscarEstacoes() => _carregarEstacoes(_buscaController.text);

  void _buscarAudius() => _carregarAudius(_buscaAudiusController.text);

  void _buscarJioSaavn() => _carregarJioSaavn(_buscaJioSaavnController.text);

  void _buscarPodcasts() => _carregarPodcasts(_buscaPodcastController.text);

  void _buscarAcervo() => _carregarAcervo(_buscaAcervoController.text);

  void _selecionarAba(int indice) {
    setState(() => _aba = indice);
    if (indice == 1 && !_buscouEstacoes && !_carregandoEstacoes) {
      _carregarEstacoes('');
    }
    if (indice == 2 && !_buscouAudius && !_carregandoAudius) {
      _carregarAudius('');
    }
    if (indice == 3 && !_buscouJioSaavn && !_carregandoJioSaavn) {
      _carregarJioSaavn('');
    }
    if (indice == 4 && !_buscouPodcasts && !_carregandoPodcasts) {
      _carregarPodcasts('');
    }
    if (indice == 5 && !_buscouAcervo && !_carregandoAcervo) {
      _carregarAcervo('');
    }
  }

  @override
  Widget build(BuildContext context) {
    final temFaixa = _tituloAtual != null;
    final tecladoAberto = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 40,
        titleSpacing: 12,
        title: const Text(
          'JamPlayer',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        actions: [
          if (_aba == 0)
            IconButton(
              tooltip: 'Adicionar músicas',
              iconSize: 22,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 40, height: 36),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.library_music_outlined),
              onPressed: _adicionarMusicas,
            ),
        ],
      ),
      body: GestureDetector(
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
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
            Expanded(child: _conteudoAba()),
            if (temFaixa && !tecladoAberto) _barraDeReproducao(_tituloAtual!),
          ],
        ),
      ),
      bottomNavigationBar: tecladoAberto
          ? null
          : NavigationBar(
              height: 62,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              labelTextStyle: const WidgetStatePropertyAll(
                TextStyle(fontSize: 10),
              ),
              selectedIndex: _aba,
              onDestinationSelected: _selecionarAba,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.music_note_outlined),
                  selectedIcon: Icon(Icons.music_note),
                  label: 'Arquivos',
                ),
                NavigationDestination(
                  icon: Icon(Icons.radio_outlined),
                  selectedIcon: Icon(Icons.radio),
                  label: 'Rádio',
                ),
                NavigationDestination(
                  icon: Icon(Icons.cloud_outlined),
                  selectedIcon: Icon(Icons.cloud),
                  label: 'Audius',
                ),
                NavigationDestination(
                  icon: Icon(Icons.library_music_outlined),
                  selectedIcon: Icon(Icons.library_music),
                  label: 'JioSaavn',
                ),
                NavigationDestination(
                  icon: Icon(Icons.podcasts_outlined),
                  selectedIcon: Icon(Icons.podcasts),
                  label: 'Podcast',
                ),
                NavigationDestination(
                  icon: Icon(Icons.public_outlined),
                  selectedIcon: Icon(Icons.public),
                  label: 'Acervo',
                ),
              ],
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
        return _abaJioSaavn();
      case 4:
        return _abaPodcasts();
      default:
        return _abaAcervo();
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
              const Text(
                'Nenhuma música ainda.\nToque no ícone acima para adicionar arquivos de áudio.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _adicionarMusicas,
                icon: const Icon(Icons.add),
                label: const Text('Adicionar músicas'),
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
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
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
                prefixIcon: const Icon(Icons.search, size: 20),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 36,
                  minHeight: 36,
                ),
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: const TextStyle(fontSize: 13),
              visualDensity: VisualDensity.compact,
            ),
            onPressed: carregando
                ? null
                : () {
                    FocusScope.of(context).unfocus();
                    onBuscar();
                  },
            child: const Text('Buscar'),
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

  Widget _capa(String url, IconData icone, {bool selecionada = false}) {
    const lado = 64.0;
    final alternativo = Icon(selecionada ? Icons.graphic_eq : icone, size: 40);
    if (url.isEmpty) {
      return SizedBox(
        width: lado,
        height: lado,
        child: Center(child: alternativo),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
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
        tooltip: 'Voltar',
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
          label: 'Buscar estação',
          hint: 'Ex.: jazz, rock, notícias',
          onBuscar: _buscarEstacoes,
          carregando: _carregandoEstacoes,
        ),
        if (_carregandoEstacoes)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_estacoes.isEmpty)
          _listaVazia(
            _buscouEstacoes
                ? 'Nenhuma estação para mostrar.'
                : 'Estações populares aparecem aqui.',
          )
        else
          Expanded(
            child: ListView.builder(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: _estacoes.length,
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
                  leading: Icon(
                    selecionada ? Icons.graphic_eq : Icons.radio_outlined,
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
          ),
      ],
    );
  }

  Widget _abaAudius() {
    return Column(
      children: [
        _barraBusca(
          controller: _buscaAudiusController,
          label: 'Buscar música',
          hint: 'Ex.: lofi, eletrônica, rock',
          onBuscar: _buscarAudius,
          carregando: _carregandoAudius,
        ),
        if (_carregandoAudius)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_faixasAudius.isEmpty)
          _listaVazia(
            _buscouAudius
                ? 'Nenhuma música para mostrar.'
                : 'Músicas em destaque do Audius aparecem aqui.',
          )
        else
          Expanded(
            child: ListView.builder(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: _faixasAudius.length,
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
          ),
      ],
    );
  }

  Widget _abaJioSaavn() {
    return Column(
      children: [
        _barraBusca(
          controller: _buscaJioSaavnController,
          label: 'Buscar música',
          hint: 'Ex.: Arijit Singh, Kesariya, hindi',
          onBuscar: _buscarJioSaavn,
          carregando: _carregandoJioSaavn,
        ),
        if (_carregandoJioSaavn)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_faixasJioSaavn.isEmpty)
          _listaVazia(
            _buscouJioSaavn
                ? 'Nenhuma música para mostrar.'
                : 'Músicas em destaque do JioSaavn aparecem aqui.',
          )
        else
          Expanded(
            child: ListView.builder(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: _faixasJioSaavn.length,
              itemBuilder: (context, i) {
                final faixa = _faixasJioSaavn[i];
                final selecionada =
                    _fonte == FonteMidia.jiosaavn && i == _indiceAtual;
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
                  onTap: () => _tocarFaixaJioSaavn(i),
                );
              },
            ),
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
              _erro = null;
            }),
          ),
          if (_carregandoEpisodios)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (_episodios.isEmpty)
            _listaVazia('Nenhum episódio para mostrar.')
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
          label: 'Buscar podcast',
          hint: 'Ex.: história, notícias, ciência',
          onBuscar: _buscarPodcasts,
          carregando: _carregandoPodcasts,
        ),
        if (_carregandoPodcasts)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_podcasts.isEmpty)
          _listaVazia(
            _buscouPodcasts
                ? 'Nenhum podcast para mostrar.'
                : 'Podcasts em destaque aparecem aqui.',
          )
        else
          Expanded(
            child: ListView.builder(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: _podcasts.length,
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
              _erro = null;
            }),
          ),
          if (_carregandoFaixas)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (_faixasAcervo.isEmpty)
            _listaVazia('Nenhuma faixa para mostrar.')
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
          label: 'Buscar no Acervo',
          hint: 'Ex.: jazz, blues, rock',
          onBuscar: _buscarAcervo,
          carregando: _carregandoAcervo,
        ),
        if (_carregandoAcervo)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_itensAcervo.isEmpty)
          _listaVazia(
            _buscouAcervo
                ? 'Nenhum áudio para mostrar.'
                : 'Músicas em destaque do Internet Archive aparecem aqui.',
          )
        else
          Expanded(
            child: ListView.builder(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: _itensAcervo.length,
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
          ),
      ],
    );
  }

  Widget _barraDeReproducao(String titulo) {
    final cor = Theme.of(context).colorScheme;
    final estiloTempo = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(fontSize: 11);
    return Container(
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
                      const Text('Ao vivo', style: TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
              StreamBuilder<PlayerState>(
                stream: _player.playerStateStream,
                builder: (context, snapshot) {
                  final tocando = snapshot.data?.playing ?? _player.playing;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Anterior',
                        iconSize: 22,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 34,
                        ),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.skip_previous),
                        onPressed: _aoVivo ? null : _paraAnterior,
                      ),
                      IconButton(
                        tooltip: tocando ? 'Pausar' : 'Tocar',
                        iconSize: 32,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 40,
                          height: 36,
                        ),
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          tocando ? Icons.pause_circle : Icons.play_circle,
                        ),
                        onPressed: _alternarReproducao,
                      ),
                      IconButton(
                        tooltip: 'Próxima',
                        iconSize: 22,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 34,
                        ),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.skip_next),
                        onPressed: _aoVivo ? null : _paraProxima,
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
          if (!_aoVivo)
            StreamBuilder<Duration?>(
              stream: _player.durationStream,
              builder: (context, snapshotDuracao) {
                final duracao = snapshotDuracao.data ?? Duration.zero;
                return StreamBuilder<Duration>(
                  stream: _player.positionStream,
                  builder: (context, snapshotPosicao) {
                    final posicaoBruta = snapshotPosicao.data ?? Duration.zero;
                    final posicao =
                        posicaoBruta > duracao && duracao > Duration.zero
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
            ),
        ],
      ),
    );
  }
}
