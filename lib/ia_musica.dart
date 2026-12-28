// Cliente dos serviços públicos de IA em Gradio: YuE2 (gerador de música com
// IA), ACE Music (servidor reserva) e um gerador gratuito de letras.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

const String iaMusicaUrl = 'https://adexinc-yue2-studio.hf.space';
const String iaMusicaUrlCompleta = 'https://mrfakename-yue2-3b.hf.space';
const String aceMusicaUrl = 'https://ace-music-ace-music-v1-flash.hf.space';
const String letrasIaUrl = 'https://text.pollinations.ai/openai';

const List<(String, String)> iaIdiomasLetra = [
  ('Brazilian Portuguese', 'Português brasileiro'),
  ('American English', 'Inglês americano'),
  ('Swedish', 'Sueco'),
  ('Spanish', 'Espanhol'),
  ('French', 'Francês'),
  ('Italian', 'Italiano'),
];

const String _estruturaPadrao =
    'Verse – Chorus – Verse – Chorus – Bridge – Chorus – Outro';

const List<String> _estruturasYue = [
  _estruturaPadrao,
  'Verse – Pre-Chorus – Chorus – Verse – Pre-Chorus – Chorus – Bridge – Chorus',
  'Intro – Verse – Chorus – Instrumental – Verse – Chorus – Outro',
];

class IaMusicaErro implements Exception {
  IaMusicaErro(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

bool _ehErroDeCota(String texto) {
  final minusculo = texto.toLowerCase();
  return minusculo.contains('zerogpu') ||
      minusculo.contains('quota') ||
      minusculo.contains('runs limit') ||
      minusculo.contains('gpu duration') ||
      minusculo.contains('maximum allowed') ||
      minusculo.contains('limite diário') ||
      minusculo.contains('cota');
}

String _mensagemErro(Object erro) {
  final texto = erro.toString().trim();
  if (_ehErroDeCota(texto)) {
    return 'O limite diário gratuito dos servidores de IA foi atingido '
        'nesta rede. Tente de novo mais tarde.';
  }
  if (texto.isEmpty || texto == 'null') {
    return 'O servidor de IA não respondeu. Tente de novo.';
  }
  return texto;
}

Future<String> _iniciarGradio(
  String base,
  String endpoint,
  List<Object?> dados,
) async {
  final http.Response resposta;
  try {
    resposta = await http
        .post(
          Uri.parse('$base/gradio_api/call/$endpoint'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'data': dados}),
        )
        .timeout(const Duration(seconds: 60));
  } catch (e) {
    throw IaMusicaErro(_mensagemErro(e));
  }
  if (resposta.statusCode != 200) {
    throw IaMusicaErro(
      'O servidor de IA respondeu ${resposta.statusCode}.',
    );
  }
  Object? corpo;
  try {
    corpo = jsonDecode(resposta.body);
  } catch (_) {
    corpo = null;
  }
  final evento = corpo is Map ? (corpo['event_id'] ?? '').toString() : '';
  if (evento.isEmpty) {
    throw IaMusicaErro('Resposta do servidor de IA sem identificador de tarefa.');
  }
  return evento;
}

Future<List<Object?>> _aguardarGradio(
  String base,
  String endpoint,
  String evento, {
  Duration limite = const Duration(minutes: 15),
  void Function(String)? aoStatus,
}) async {
  final cliente = http.Client();
  final completo = Completer<List<Object?>>();
  StreamSubscription<String>? assinatura;
  try {
    final requisicao = http.Request(
      'GET',
      Uri.parse('$base/gradio_api/call/$endpoint/$evento'),
    );
    final resposta = await cliente
        .send(requisicao)
        .timeout(const Duration(seconds: 60));
    if (resposta.statusCode != 200) {
      throw IaMusicaErro(
        'O servidor de IA respondeu ${resposta.statusCode}.',
      );
    }
    var tipoEvento = '';
    assinatura = resposta.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (linha) {
            if (linha.startsWith('event:')) {
              tipoEvento = linha.substring(6).trim();
              return;
            }
            if (!linha.startsWith('data:')) return;
            final dados = linha.substring(5).trim();
            if (tipoEvento == 'complete') {
              if (!completo.isCompleted) {
                try {
                  final lista = jsonDecode(dados);
                  if (lista is List) {
                    completo.complete(lista);
                  } else {
                    completo.completeError(
                      IaMusicaErro('Resposta do servidor de IA inválida.'),
                    );
                  }
                } catch (_) {
                  completo.completeError(
                    IaMusicaErro('Resposta do servidor de IA inválida.'),
                  );
                }
              }
            } else if (tipoEvento == 'error') {
              if (!completo.isCompleted) {
                var mensagem = dados;
                try {
                  final erro = jsonDecode(dados);
                  if (erro is Map && erro['error'] != null) {
                    mensagem = erro['error'].toString();
                  } else if (erro != null) {
                    mensagem = erro.toString();
                  } else {
                    mensagem = '';
                  }
                } catch (_) {
                  // Mantém o texto original.
                }
                if (mensagem.trim().isEmpty || mensagem.trim() == 'null') {
                  mensagem = 'O limite diário gratuito dos servidores de IA '
                      'foi atingido nesta rede. Tente de novo mais tarde.';
                }
                completo.completeError(IaMusicaErro(_mensagemErro(mensagem)));
              }
            } else if (tipoEvento == 'generating' ||
                tipoEvento == 'progress') {
              aoStatus?.call('Gerando a música... aguarde.');
            }
          },
          onError: (Object erro) {
            if (!completo.isCompleted) {
              completo.completeError(IaMusicaErro(_mensagemErro(erro)));
            }
          },
          onDone: () {
            if (!completo.isCompleted) {
              completo.completeError(
                IaMusicaErro(
                  'A conexão com o servidor de IA terminou antes do fim.',
                ),
              );
            }
          },
          cancelOnError: true,
        );
    return await completo.future.timeout(
      limite,
      onTimeout: () {
        throw IaMusicaErro(
          'O servidor de IA demorou demais para responder. Tente de novo.',
        );
      },
    );
  } finally {
    await assinatura?.cancel();
    cliente.close();
  }
}

String _urlDeArquivo(String base, Object? valor) {
  if (valor is Map) {
    final url = (valor['url'] ?? '').toString();
    if (url.startsWith('http')) return url;
    if (url.startsWith('/')) return '$base$url';
    final caminho = (valor['path'] ?? '').toString();
    if (caminho.isNotEmpty) {
      return '$base/gradio_api/file=${Uri.encodeQueryComponent(caminho)}';
    }
    return '';
  }
  final texto = (valor ?? '').toString();
  if (texto.startsWith('http')) return texto;
  if (texto.startsWith('/')) {
    return '$base/gradio_api/file=${Uri.encodeQueryComponent(texto)}';
  }
  return '';
}

/// Envia um arquivo local para o Gradio e devolve o caminho no servidor.
Future<String> _enviarArquivoGradio(String base, String caminhoArquivo) async {
  final arquivo = File(caminhoArquivo);
  if (!await arquivo.exists()) {
    throw IaMusicaErro('Arquivo de áudio não encontrado.');
  }
  final requisicao = http.MultipartRequest(
    'POST',
    Uri.parse('$base/gradio_api/upload'),
  );
  requisicao.files.add(
    await http.MultipartFile.fromPath(
      'files',
      caminhoArquivo,
      filename: caminhoArquivo.split(Platform.pathSeparator).last,
    ),
  );
  final http.Response respostaUpload;
  try {
    final streamed = await requisicao.send().timeout(
      const Duration(minutes: 2),
    );
    respostaUpload = await http.Response.fromStream(streamed);
  } catch (e) {
    throw IaMusicaErro(_mensagemErro(e));
  }
  if (respostaUpload.statusCode != 200) {
    throw IaMusicaErro(
      'O envio do áudio falhou (${respostaUpload.statusCode}).',
    );
  }
  Object? caminhos;
  try {
    caminhos = jsonDecode(respostaUpload.body);
  } catch (_) {
    caminhos = null;
  }
  final caminhoServidor = caminhos is List && caminhos.isNotEmpty
      ? caminhos.first.toString()
      : '';
  if (caminhoServidor.isEmpty) {
    throw IaMusicaErro('O servidor não aceitou o arquivo.');
  }
  return caminhoServidor;
}

Future<String> _escreverLetraPollinations({
  required String conceito,
  required String estilo,
  required String idioma,
  required String estrutura,
}) async {
  final instrucao =
      'You are a professional songwriter. Write the complete lyrics for a '
      'song.\n'
      'Song idea: $conceito\n'
      'Musical style: $estilo\n'
      'Language of the lyrics: $idioma. Write every line only in this '
      'language.\n'
      'Structure: $estrutura.\n'
      'Mark each section with tags like [Verse], [Pre-Chorus], [Chorus], '
      '[Bridge] and [Outro].\n'
      'Return only the lyrics, with no title and no explanations.';
  final http.Response resposta;
  try {
    resposta = await http
        .post(
          Uri.parse(letrasIaUrl),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'model': 'openai',
            'messages': [
              {
                'role': 'system',
                'content':
                    'You write song lyrics. Follow the requested language and '
                    'section tags exactly.',
              },
              {'role': 'user', 'content': instrucao},
            ],
          }),
        )
        .timeout(const Duration(seconds: 90));
  } catch (e) {
    throw IaMusicaErro(_mensagemErro(e));
  }
  if (resposta.statusCode != 200) {
    throw IaMusicaErro(
      'O gerador de letras respondeu ${resposta.statusCode}.',
    );
  }
  Object? dados;
  try {
    dados = jsonDecode(resposta.body);
  } catch (_) {
    dados = null;
  }
  var texto = '';
  if (dados is Map) {
    final escolhas = dados['choices'];
    if (escolhas is List && escolhas.isNotEmpty && escolhas.first is Map) {
      final mensagem = (escolhas.first as Map)['message'];
      if (mensagem is Map) texto = (mensagem['content'] ?? '').toString();
    }
  }
  texto = texto
      .replaceAll(RegExp(r'^```[a-zA-Z]*\s*'), '')
      .replaceAll('```', '')
      .trim();
  if (texto.isEmpty) {
    throw IaMusicaErro('O gerador de letras não devolveu texto.');
  }
  return texto;
}

/// Gera a letra de uma música com o modelo gratuito de texto.
/// Se falhar, tenta o modelo de letras do YuE2.
Future<String> iaEscreverLetra({
  required String conceito,
  required String estilo,
  required String idioma,
  required String estrutura,
}) async {
  try {
    return await _escreverLetraPollinations(
      conceito: conceito,
      estilo: estilo,
      idioma: idioma,
      estrutura: estrutura,
    );
  } catch (erroTexto) {
    final base = iaMusicaUrlCompleta;
    final estruturaYue = _estruturasYue.contains(estrutura)
        ? estrutura
        : _estruturaPadrao;
    try {
      final evento = await _iniciarGradio(base, 'write_lyrics', [
        conceito.trim(),
        estilo.trim(),
        idioma,
        estruturaYue,
        42,
      ]);
      final resultado = await _aguardarGradio(
        base,
        'write_lyrics',
        evento,
        limite: const Duration(minutes: 3),
      );
      final texto = resultado.isNotEmpty
          ? (resultado.first ?? '').toString().trim()
          : '';
      if (texto.isEmpty) throw IaMusicaErro('O YuE2 não devolveu letra.');
      return texto;
    } catch (erroYue) {
      throw IaMusicaErro(_mensagemErro(erroYue));
    }
  }
}

Future<String> _gerarMusicaYue({
  required String estilo,
  required String letras,
  required String modo,
  required String abc,
  required int seed,
  void Function(String)? aoStatus,
}) async {
  final base = iaMusicaUrl;
  final evento = await _iniciarGradio(base, 'generate', [
    estilo.trim(),
    letras.trim(),
    modo,
    seed,
    abc.trim().isEmpty ? null : abc.trim(),
  ]);
  aoStatus?.call('Música na fila do YuE2...');
  final resultado = await _aguardarGradio(
    base,
    'generate',
    evento,
    aoStatus: aoStatus,
  );
  if (resultado.isEmpty) {
    throw IaMusicaErro('O YuE2 não devolveu áudio.');
  }
  final url = _urlDeArquivo(base, resultado.first);
  if (url.isEmpty) {
    final status = resultado.length > 3 ? resultado[3].toString() : '';
    throw IaMusicaErro(
      status.trim().isEmpty
          ? 'O YuE2 não devolveu áudio.'
          : 'O YuE2 não devolveu áudio: $status',
    );
  }
  return url;
}

Future<String> _gerarMusicaAce({
  required String estilo,
  required String letras,
  required int seed,
  required String arquivoOrigem,
  void Function(String)? aoStatus,
}) async {
  final base = aceMusicaUrl;
  var capa = '';
  if (arquivoOrigem.isNotEmpty) {
    aoStatus?.call('Enviando o áudio de origem...');
    capa = await _enviarArquivoGradio(base, arquivoOrigem);
  }
  aoStatus?.call('Música na fila do servidor reserva...');
  final evento = await _iniciarGradio(base, 'compose', [
    estilo.trim(),
    letras.trim(),
    60,
    seed,
    false,
    capa,
  ]);
  final resultado = await _aguardarGradio(
    base,
    'compose',
    evento,
    limite: const Duration(minutes: 10),
    aoStatus: aoStatus,
  );
  if (resultado.isEmpty) {
    throw IaMusicaErro('O servidor reserva não devolveu áudio.');
  }
  final url = _urlDeArquivo(base, resultado.first);
  if (url.isEmpty) {
    throw IaMusicaErro('O servidor reserva não devolveu áudio.');
  }
  return url;
}

/// Gera uma música com IA (criar do zero ou cover).
/// Usa o YuE2 primeiro. Se o YuE2 falhar, tenta o servidor reserva
/// (ACE Music). [estilo], [letras], [modo] (full, melody, off), [seed].
/// [abc] é opcional; quando informado, vira um cover da melodia de origem.
/// [arquivoOrigem] é o áudio local da música de origem para o cover.
Future<String> iaGerarMusica({
  required String estilo,
  required String letras,
  String modo = 'full',
  String abc = '',
  int seed = 42,
  String arquivoOrigem = '',
  void Function(String)? aoStatus,
}) async {
  Object? erroYue;
  final podeYue = arquivoOrigem.isEmpty || abc.trim().isNotEmpty;
  if (podeYue) {
    try {
      return await _gerarMusicaYue(
        estilo: estilo,
        letras: letras,
        modo: modo,
        abc: abc,
        seed: seed,
        aoStatus: aoStatus,
      );
    } catch (e) {
      erroYue = e;
    }
  }
  aoStatus?.call('YuE2 ocupado. Tentando o servidor reserva (ACE Music)...');
  try {
    return await _gerarMusicaAce(
      estilo: estilo,
      letras: letras,
      seed: seed,
      arquivoOrigem: arquivoOrigem,
      aoStatus: aoStatus,
    );
  } catch (e) {
    final msgAce = _mensagemErro(e);
    final msgYue = erroYue == null ? '' : _mensagemErro(erroYue);
    if (_ehErroDeCota(msgAce) || _ehErroDeCota(msgYue)) {
      throw IaMusicaErro(
        'O limite diário gratuito dos servidores de IA foi atingido '
        'nesta rede. Tente de novo mais tarde.',
      );
    }
    if (msgYue.isNotEmpty && msgYue != msgAce) {
      throw IaMusicaErro('YuE2: $msgYue. Reserva: $msgAce');
    }
    throw IaMusicaErro(msgAce);
  }
}

class IaAnaliseFonte {
  IaAnaliseFonte({required this.abc, required this.letras});

  final String abc;
  final String letras;
}

/// Analisa um áudio de origem e extrai a melodia (ABC) e a letra.
Future<IaAnaliseFonte> iaAnalisarFonte(String caminhoArquivo) async {
  final base = iaMusicaUrlCompleta;
  final caminhoServidor = await _enviarArquivoGradio(base, caminhoArquivo);
  final evento = await _iniciarGradio(base, 'analyze_cover_source', [
    {
      'path': caminhoServidor,
      'meta': {'_type': 'gradio.FileData'},
      'orig_name': caminhoArquivo.split(Platform.pathSeparator).last,
    },
    'Auto-detect',
  ]);
  final resultado = await _aguardarGradio(
    base,
    'analyze_cover_source',
    evento,
    limite: const Duration(minutes: 5),
  );
  final abc = resultado.isNotEmpty ? (resultado[0] ?? '').toString().trim() : '';
  final letras = resultado.length > 1
      ? (resultado[1] ?? '').toString().trim()
      : '';
  if (abc.isEmpty) {
    throw IaMusicaErro('O YuE2 não conseguiu extrair a melodia do áudio.');
  }
  return IaAnaliseFonte(abc: abc, letras: letras);
}
