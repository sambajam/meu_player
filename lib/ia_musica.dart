// Cliente da API pública do YuE2 (gerador de música com IA) em Gradio.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

const String iaMusicaUrl = 'https://adexinc-yue2-studio.hf.space';
const String iaMusicaUrlCompleta = 'https://mrfakename-yue2-3b.hf.space';

const List<(String, String)> iaIdiomasLetra = [
  ('English', 'Inglês'),
  ('Spanish', 'Espanhol'),
  ('Chinese', 'Chinês'),
  ('Japanese', 'Japonês'),
  ('Korean', 'Coreano'),
  ('Cantonese', 'Cantonês'),
];

class IaMusicaErro implements Exception {
  IaMusicaErro(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

String _mensagemErro(Object erro) {
  final texto = erro.toString();
  if (texto.contains('ZeroGPU') || texto.contains('GPU duration')) {
    return 'O servidor gratuito do YuE2 está sem capacidade agora. '
        'Tente de novo mais tarde.';
  }
  if (texto.contains('quota') || texto.contains('Quota')) {
    return 'A cota gratuita do YuE2 acabou por hoje. Tente de novo amanhã.';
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
      'O servidor do YuE2 respondeu ${resposta.statusCode} '
      '(${_mensagemErro(resposta.body)})',
    );
  }
  final corpo = jsonDecode(resposta.body);
  final evento = corpo is Map ? (corpo['event_id'] ?? '').toString() : '';
  if (evento.isEmpty) {
    throw IaMusicaErro('Resposta do YuE2 sem identificador de tarefa.');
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
        'O servidor do YuE2 respondeu ${resposta.statusCode}',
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
                      IaMusicaErro('Resposta do YuE2 inválida.'),
                    );
                  }
                } catch (_) {
                  completo.completeError(
                    IaMusicaErro('Resposta do YuE2 inválida.'),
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
                  }
                } catch (_) {
                  // Mantém o texto original.
                }
                completo.completeError(IaMusicaErro(_mensagemErro(mensagem)));
              }
            } else if (tipoEvento == 'generating' ||
                tipoEvento == 'progress') {
              aoStatus?.call('Gerando no YuE2... aguarde.');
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
                IaMusicaErro('A conexão com o YuE2 terminou antes do fim.'),
              );
            }
          },
          cancelOnError: true,
        );
    return await completo.future.timeout(
      limite,
      onTimeout: () {
        throw IaMusicaErro(
          'O YuE2 demorou demais para responder. Tente de novo.',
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

/// Gera a letra de uma música com o modelo de letras do YuE2.
Future<String> iaEscreverLetra({
  required String conceito,
  required String estilo,
  required String idioma,
  required String estrutura,
}) async {
  final base = iaMusicaUrlCompleta;
  final evento = await _iniciarGradio(base, 'write_lyrics', [
    conceito.trim(),
    estilo.trim(),
    idioma,
    estrutura,
    42,
  ]);
  final resultado = await _aguardarGradio(
    base,
    'write_lyrics',
    evento,
    limite: const Duration(minutes: 3),
  );
  final texto = resultado.isNotEmpty ? (resultado.first ?? '').toString().trim() : '';
  if (texto.isEmpty) throw IaMusicaErro('O YuE2 não devolveu letra.');
  return texto;
}

/// Gera uma música no YuE2 (criar do zero ou cover com partitura ABC).
/// [estilo], [letras], [modo] (full, melody, off), [seed].
/// [abc] é opcional; quando informado, vira um cover da melodia de origem.
Future<String> iaGerarMusica({
  required String estilo,
  required String letras,
  String modo = 'full',
  String abc = '',
  int seed = 42,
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

class IaAnaliseFonte {
  IaAnaliseFonte({required this.abc, required this.letras});

  final String abc;
  final String letras;
}

/// Analisa um áudio de origem e extrai a melodia (ABC) e a letra.
Future<IaAnaliseFonte> iaAnalisarFonte(String caminhoArquivo) async {
  final base = iaMusicaUrlCompleta;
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
  final respostaUpload = await requisicao.send().timeout(
    const Duration(minutes: 2),
  );
  final corpoUpload = await respostaUpload.stream.bytesToString();
  if (respostaUpload.statusCode != 200) {
    throw IaMusicaErro(
      'O envio do áudio ao YuE2 falhou (${respostaUpload.statusCode}).',
    );
  }
  final caminhos = jsonDecode(corpoUpload);
  final caminhoServidor = caminhos is List && caminhos.isNotEmpty
      ? caminhos.first.toString()
      : '';
  if (caminhoServidor.isEmpty) {
    throw IaMusicaErro('O YuE2 não aceitou o arquivo.');
  }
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
