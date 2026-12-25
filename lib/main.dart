import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

void main() {
  runApp(const MeuPlayerApp());
}

const String _radioBrowserUrl =
    'https://de1.api.radio-browser.info/json/stations/search';
const String _audiusApiUrl = 'https://api.audius.co/v1';
const String _audiusAppName = 'MeuPlayer';

enum FonteMidia { nenhuma, arquivo, radio, audius }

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
    '$_audiusApiUrl/tracks/$id/stream?app_name=$_audiusAppName';

String formatarDuracao(Duration? duracao) {
  if (duracao == null || duracao.isNegative) return '0:00';
  final minutos = duracao.inMinutes;
  final segundos = duracao.inSeconds.remainder(60);
  return '$minutos:${segundos.toString().padLeft(2, '0')}';
}

class MeuPlayerApp extends StatelessWidget {
  const MeuPlayerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Meu Player',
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
  final TextEditingController _buscaController = TextEditingController();
  final TextEditingController _buscaAudiusController = TextEditingController();

  int _aba = 0;
  FonteMidia _fonte = FonteMidia.nenhuma;
  int? _indiceAtual;
  String? _tituloAtual;
  String? _urlEstacaoAtual;
  bool _carregandoEstacoes = false;
  bool _buscouEstacoes = false;
  bool _carregandoAudius = false;
  bool _buscouAudius = false;
  String? _erro;

  bool get _aoVivo => _fonte == FonteMidia.radio;

  @override
  void dispose() {
    _buscaController.dispose();
    _buscaAudiusController.dispose();
    _player.dispose();
    super.dispose();
  }

  void _mostrarErro(String mensagem) {
    if (!mounted) return;
    setState(() => _erro = mensagem);
  }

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

  Future<void> _tocarMusica(int indice) async {
    final musica = _musicas[indice];
    try {
      await _player.setFilePath(musica.caminho);
      if (!mounted) return;
      setState(() {
        _fonte = FonteMidia.arquivo;
        _indiceAtual = indice;
        _tituloAtual = musica.titulo;
        _urlEstacaoAtual = null;
        _erro = null;
      });
      await _player.play();
    } catch (e) {
      _mostrarErro('Não foi possível tocar "${musica.titulo}": $e');
    }
  }

  Future<void> _tocarEstacao(Estacao estacao) async {
    try {
      await _player.setUrl(estacao.url);
      if (!mounted) return;
      setState(() {
        _fonte = FonteMidia.radio;
        _indiceAtual = null;
        _tituloAtual = estacao.nome;
        _urlEstacaoAtual = estacao.url;
        _erro = null;
      });
      await _player.play();
    } catch (e) {
      _mostrarErro('Não foi possível tocar "${estacao.nome}": $e');
    }
  }

  Future<void> _tocarFaixaAudius(int indice) async {
    final faixa = _faixasAudius[indice];
    try {
      await _player.setUrl(urlAudiusStream(faixa.id));
      if (!mounted) return;
      setState(() {
        _fonte = FonteMidia.audius;
        _indiceAtual = indice;
        _tituloAtual = faixa.tituloComArtista;
        _urlEstacaoAtual = null;
        _erro = null;
      });
      await _player.play();
    } catch (e) {
      _mostrarErro('Não foi possível tocar "${faixa.titulo}": $e');
    }
  }

  Future<void> _alternarReproducao() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> _paraAnterior() async {
    if (_fonte == FonteMidia.arquivo && _musicas.isNotEmpty) {
      final atual = _indiceAtual ?? 0;
      final anterior = atual > 0 ? atual - 1 : _musicas.length - 1;
      await _tocarMusica(anterior);
    } else if (_fonte == FonteMidia.audius && _faixasAudius.isNotEmpty) {
      final atual = _indiceAtual ?? 0;
      final anterior = atual > 0 ? atual - 1 : _faixasAudius.length - 1;
      await _tocarFaixaAudius(anterior);
    }
  }

  Future<void> _paraProxima() async {
    if (_fonte == FonteMidia.arquivo && _musicas.isNotEmpty) {
      final atual = _indiceAtual ?? _musicas.length - 1;
      final proxima = atual < _musicas.length - 1 ? atual + 1 : 0;
      await _tocarMusica(proxima);
    } else if (_fonte == FonteMidia.audius && _faixasAudius.isNotEmpty) {
      final atual = _indiceAtual ?? _faixasAudius.length - 1;
      final proxima = atual < _faixasAudius.length - 1 ? atual + 1 : 0;
      await _tocarFaixaAudius(proxima);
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
        _radioBrowserUrl,
      ).replace(queryParameters: parametros);
      final resposta = await http.get(
        uri,
        headers: {'User-Agent': 'MeuPlayer/1.0'},
      );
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
          '$_audiusApiUrl/tracks/trending',
        ).replace(queryParameters: {'app_name': _audiusAppName, 'limit': '30'});
      } else {
        uri = Uri.parse('$_audiusApiUrl/tracks/search').replace(
          queryParameters: {
            'query': termo,
            'app_name': _audiusAppName,
            'limit': '30',
          },
        );
      }
      final resposta = await http.get(uri);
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

  void _buscarEstacoes() {
    _carregarEstacoes(_buscaController.text);
  }

  void _buscarAudius() {
    _carregarAudius(_buscaAudiusController.text);
  }

  void _selecionarAba(int indice) {
    setState(() => _aba = indice);
    if (indice == 1 && !_buscouEstacoes && !_carregandoEstacoes) {
      _carregarEstacoes('');
    }
    if (indice == 2 && !_buscouAudius && !_carregandoAudius) {
      _carregarAudius('');
    }
  }

  @override
  Widget build(BuildContext context) {
    final temFaixa = _tituloAtual != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meu Player'),
        actions: [
          if (_aba == 0)
            IconButton(
              tooltip: 'Adicionar músicas',
              icon: const Icon(Icons.library_music_outlined),
              onPressed: _adicionarMusicas,
            ),
        ],
      ),
      body: Column(
        children: [
          if (_erro != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              color: Theme.of(context).colorScheme.errorContainer,
              child: Text(
                _erro!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
            ),
          Expanded(child: _conteudoAba()),
          if (temFaixa) _barraDeReproducao(_tituloAtual!),
        ],
      ),
      bottomNavigationBar: NavigationBar(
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
      default:
        return _abaAudius();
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

  Widget _abaRadio() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _buscaController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _buscarEstacoes(),
                  decoration: const InputDecoration(
                    labelText: 'Buscar estação',
                    hintText: 'Ex.: jazz, rock, notícias',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _carregandoEstacoes ? null : _buscarEstacoes,
                child: const Text('Buscar'),
              ),
            ],
          ),
        ),
        if (_carregandoEstacoes)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_estacoes.isEmpty)
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _buscouEstacoes
                      ? 'Nenhuma estação para mostrar.'
                      : 'Estações populares aparecem aqui.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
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
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _buscaAudiusController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _buscarAudius(),
                  decoration: const InputDecoration(
                    labelText: 'Buscar música',
                    hintText: 'Ex.: lofi, eletrônica, rock',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _carregandoAudius ? null : _buscarAudius,
                child: const Text('Buscar'),
              ),
            ],
          ),
        ),
        if (_carregandoAudius)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_faixasAudius.isEmpty)
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _buscouAudius
                      ? 'Nenhuma música para mostrar.'
                      : 'Músicas em destaque do Audius aparecem aqui.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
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
                  leading: _capaFaixa(faixa, selecionada),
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

  Widget _capaFaixa(FaixaAudius faixa, bool selecionada) {
    final icone = Icon(selecionada ? Icons.graphic_eq : Icons.music_note);
    if (faixa.capa.isEmpty) return icone;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Image.network(
        faixa.capa,
        width: 48,
        height: 48,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            SizedBox(width: 48, height: 48, child: Center(child: icone)),
      ),
    );
  }

  Widget _barraDeReproducao(String titulo) {
    final cor = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: cor.surfaceContainerHigh,
        border: Border(top: BorderSide(color: cor.outlineVariant)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            titulo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (_aoVivo)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.sensors, size: 18, color: cor.primary),
                  const SizedBox(width: 6),
                  const Text('Transmissão ao vivo'),
                ],
              ),
            )
          else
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
                    return Column(
                      children: [
                        Slider(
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
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(formatarDuracao(posicao)),
                            Text(formatarDuracao(duracao)),
                          ],
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          StreamBuilder<PlayerState>(
            stream: _player.playerStateStream,
            builder: (context, snapshot) {
              final tocando = snapshot.data?.playing ?? _player.playing;
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Anterior',
                    iconSize: 36,
                    icon: const Icon(Icons.skip_previous),
                    onPressed: _aoVivo ? null : _paraAnterior,
                  ),
                  IconButton(
                    tooltip: tocando ? 'Pausar' : 'Tocar',
                    iconSize: 48,
                    icon: Icon(
                      tocando ? Icons.pause_circle : Icons.play_circle,
                    ),
                    onPressed: _alternarReproducao,
                  ),
                  IconButton(
                    tooltip: 'Próxima',
                    iconSize: 36,
                    icon: const Icon(Icons.skip_next),
                    onPressed: _aoVivo ? null : _paraProxima,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
