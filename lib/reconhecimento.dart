// Reconhecimento de música com a impressão digital do Shazam.
// A geração da assinatura foi adaptada do pacote open source
// shazam_identifier (MIT, Copyright (c) 2026 Shashwat), que usa o algoritmo
// aberto do SongRec (GPL-3.0-or-later).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:audio_session/audio_session.dart';
import 'package:http/http.dart' as http;
import 'package:record/record.dart';

const String shazamTagUrl =
    'https://amp.shazam.com/discovery/v5/en-US/US/android/-/tag';
const String shazamUserAgent =
    'com.shazam.android/13.25.0-230413 (Android; SDK 33;)';

class MusicaReconhecida {
  MusicaReconhecida({
    required this.titulo,
    required this.artista,
    this.album = '',
    this.capa = '',
  });

  final String titulo;
  final String artista;
  final String album;
  final String capa;

  String get tituloComArtista =>
      artista.isEmpty ? titulo : '$titulo — $artista';
}

String _texto(Object? valor) => (valor ?? '').toString().trim();

class _PicoFrequencia {
  _PicoFrequencia({
    required this.passagemFft,
    required this.magnitude,
    required this.binFrequencia,
  });

  final int passagemFft;
  final int magnitude;
  final int binFrequencia;
}

class _TabelaCrc32 {
  static final List<int> _tabela = _gerar();

  static List<int> _gerar() {
    final tabela = List<int>.filled(256, 0);
    for (var i = 0; i < 256; i++) {
      var c = i;
      for (var k = 0; k < 8; k++) {
        c = (c & 1) != 0 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
      }
      tabela[i] = c;
    }
    return tabela;
  }

  static int calcular(Uint8List bytes, int inicio, int tamanho) {
    var crc = 0xffffffff;
    final fim = inicio + tamanho;
    for (var i = inicio; i < fim; i++) {
      crc = _tabela[(crc ^ bytes[i]) & 0xff] ^ (crc >>> 8);
    }
    return crc ^ 0xffffffff;
  }
}

class _GeradorAssinatura {
  static const int taxaAmostragem = 16000;
  static const int tamanhoFft = 2048;
  static const int tamanhoSaidaFft = tamanhoFft ~/ 2 + 1;
  static const int maxPicos = 255;
  static const double maxSegundos = 12.0;
  static const int tamanhoAnel = 256;

  static final Float64List _hanning = Float64List.fromList(
    List.generate(
      tamanhoFft,
      (i) => 0.5 * (1.0 - cos(2.0 * pi * (i + 1) / (tamanhoFft + 1))),
    ),
  );

  final Int32List _anelAmostras = Int32List(tamanhoFft);
  int _posAmostras = 0;

  late final List<Float64List> _saidasFft = List.generate(
    tamanhoAnel,
    (_) => Float64List(tamanhoSaidaFft),
  );
  int _posFft = 0;

  late final List<Float64List> _espalhadas = List.generate(
    tamanhoAnel,
    (_) => Float64List(tamanhoSaidaFft),
  );
  int _posEspalhada = 0;
  int _espalhadasEscritas = 0;

  int _totalAmostras = 0;
  final List<List<_PicoFrequencia>> _picosFaixa = List.generate(4, (_) => []);
  int _totalPicos = 0;

  static String gerar(Uint8List amostras) {
    if (amostras.length < 2) {
      throw ArgumentError('Amostras PCM vazias');
    }
    final tamanhoPar = amostras.length - (amostras.length % 2);
    final dados = ByteData.sublistView(amostras, 0, tamanhoPar);
    final pcm = Int16List(tamanhoPar ~/ 2);
    for (var i = 0; i < pcm.length; i++) {
      pcm[i] = dados.getInt16(i * 2, Endian.little);
    }
    return _GeradorAssinatura()._processar(pcm);
  }

  String _processar(Int16List pcm) {
    var deslocamento = 0;
    while (deslocamento + 128 <= pcm.length) {
      final decorrido = _totalAmostras / taxaAmostragem;
      if (decorrido >= maxSegundos && _totalPicos >= maxPicos) break;
      _totalAmostras += 128;
      for (var k = 0; k < 128; k++) {
        _anelAmostras[_posAmostras] = pcm[deslocamento + k];
        _posAmostras = (_posAmostras + 1) % tamanhoFft;
      }
      _fazerFft();
      _espalharPicos();
      if (_espalhadasEscritas >= 47) _reconhecerPicos();
      deslocamento += 128;
    }
    return _codificar();
  }

  void _fazerFft() {
    final janelado = Float64List(tamanhoFft);
    for (var i = 0; i < tamanhoFft; i++) {
      janelado[i] =
          _anelAmostras[(_posAmostras + i) % tamanhoFft].toDouble() * _hanning[i];
    }
    final resultado = _rfft(janelado);
    _saidasFft[_posFft].setAll(0, resultado);
    _posFft = (_posFft + 1) % tamanhoAnel;
  }

  void _espalharPicos() {
    final ultima = (_posFft - 1 + tamanhoAnel) % tamanhoAnel;
    final espalhada = Float64List.fromList(_saidasFft[ultima]);
    for (var i = 0; i < tamanhoSaidaFft - 2; i++) {
      espalhada[i] = max(espalhada[i], max(espalhada[i + 1], espalhada[i + 2]));
    }
    for (var pos = 0; pos < tamanhoSaidaFft; pos++) {
      var maior = espalhada[pos];
      for (final deslocamento in const [-1, -3, -6]) {
        final indice =
            ((_posEspalhada + deslocamento) % tamanhoAnel + tamanhoAnel) %
            tamanhoAnel;
        final antigo = _espalhadas[indice][pos];
        if (antigo > maior) maior = antigo;
        _espalhadas[indice][pos] = maior;
      }
    }
    _espalhadas[_posEspalhada].setAll(0, espalhada);
    _posEspalhada = (_posEspalhada + 1) % tamanhoAnel;
    _espalhadasEscritas++;
  }

  void _reconhecerPicos() {
    final fftMenos46 =
        _saidasFft[(_posFft - 46 + tamanhoAnel * 2) % tamanhoAnel];
    final espalhadaMenos49 =
        _espalhadas[(_posEspalhada - 49 + tamanhoAnel * 2) % tamanhoAnel];

    const outrosDeslocamentos = [
      -53, -45, 165, 172, 179, 186, 193, 200, 214, 221, 228, 235, 242, 249,
    ];
    const vizinhos = [-10, -7, -4, -3, 1, 2, 5, 8];

    for (var bin = 10; bin < tamanhoSaidaFft - 8; bin++) {
      final valor = fftMenos46[bin];
      if (valor < 1.0 / 64.0 || valor < espalhadaMenos49[bin]) continue;

      var maiorVizinho = 0.0;
      for (final deslocamento in vizinhos) {
        final v = espalhadaMenos49[bin + deslocamento];
        if (v > maiorVizinho) maiorVizinho = v;
      }
      if (valor <= maiorVizinho) continue;

      var maiorOutro = maiorVizinho;
      for (final deslocamento in outrosDeslocamentos) {
        final indice =
            ((_posEspalhada + deslocamento) % tamanhoAnel + tamanhoAnel) %
            tamanhoAnel;
        final v = _espalhadas[indice][bin - 1];
        if (v > maiorOutro) maiorOutro = v;
      }
      if (valor <= maiorOutro) continue;

      final numeroFft = _espalhadasEscritas - 46;
      final magnitude = log(max(1.0 / 64.0, valor)) * 1477.3 + 6144;
      final antes = log(max(1.0 / 64.0, fftMenos46[bin - 1])) * 1477.3 + 6144;
      final depois = log(max(1.0 / 64.0, fftMenos46[bin + 1])) * 1477.3 + 6144;
      final variacao1 = magnitude * 2 - antes - depois;
      if (variacao1 == 0) continue;
      final variacao2 = (depois - antes) * 32 / variacao1;
      final binCorrigido = bin * 64.0 + variacao2;
      final frequencia = binCorrigido * (16000.0 / 2.0 / 1024.0 / 64.0);

      int faixa;
      if (frequencia < 250.0) {
        continue;
      } else if (frequencia < 520.0) {
        faixa = 0;
      } else if (frequencia < 1450.0) {
        faixa = 1;
      } else if (frequencia < 3500.0) {
        faixa = 2;
      } else if (frequencia <= 5500.0) {
        faixa = 3;
      } else {
        continue;
      }

      _picosFaixa[faixa].add(
        _PicoFrequencia(
          passagemFft: numeroFft,
          magnitude: magnitude.toInt(),
          binFrequencia: binCorrigido.toInt(),
        ),
      );
      _totalPicos++;
    }
  }

  String _codificar() {
    final conteudo = BytesBuilder();
    for (var faixa = 0; faixa < 4; faixa++) {
      final picos = _picosFaixa[faixa];
      if (picos.isEmpty) continue;
      final bloco = BytesBuilder();
      var anterior = 0;
      for (final pico in picos) {
        final diferenca = pico.passagemFft - anterior;
        if (diferenca >= 255) {
          bloco.addByte(0xFF);
          _escrever32(bloco, pico.passagemFft);
          anterior = pico.passagemFft;
        }
        bloco.addByte(pico.passagemFft - anterior);
        _escrever16(bloco, pico.magnitude);
        _escrever16(bloco, pico.binFrequencia);
        anterior = pico.passagemFft;
      }
      final bytesPicos = bloco.toBytes();
      _escrever32(conteudo, 0x60030040 + faixa);
      _escrever32(conteudo, bytesPicos.length);
      conteudo.add(bytesPicos);
      final sobra = (4 - bytesPicos.length % 4) % 4;
      for (var i = 0; i < sobra; i++) {
        conteudo.addByte(0);
      }
    }

    final bytesConteudo = conteudo.toBytes();
    final tamanhoSemCabecalho = bytesConteudo.length + 8;
    final amostrasDeslocadas =
        (_totalAmostras + taxaAmostragem * 0.24).toInt();

    final cabecalho = ByteData(48);
    cabecalho.setInt32(0, 0xcafe2580, Endian.little);
    cabecalho.setInt32(4, 0, Endian.little);
    cabecalho.setInt32(8, tamanhoSemCabecalho, Endian.little);
    cabecalho.setInt32(12, 0x94119c00, Endian.little);
    cabecalho.setInt32(16, 0, Endian.little);
    cabecalho.setInt32(20, 0, Endian.little);
    cabecalho.setInt32(24, 0, Endian.little);
    cabecalho.setInt32(28, 3 << 27, Endian.little);
    cabecalho.setInt32(32, 0, Endian.little);
    cabecalho.setInt32(36, 0, Endian.little);
    cabecalho.setInt32(40, amostrasDeslocadas, Endian.little);
    cabecalho.setInt32(44, (15 << 19) + 0x40000, Endian.little);

    final completo = BytesBuilder();
    completo.add(cabecalho.buffer.asUint8List());
    _escrever32(completo, 0x40000000);
    _escrever32(completo, bytesConteudo.length + 8);
    completo.add(bytesConteudo);

    final bytes = completo.toBytes();
    final crc = _TabelaCrc32.calcular(bytes, 8, bytes.length - 8);
    bytes[4] = crc & 0xFF;
    bytes[5] = (crc >> 8) & 0xFF;
    bytes[6] = (crc >> 16) & 0xFF;
    bytes[7] = (crc >> 24) & 0xFF;
    return 'data:audio/vnd.shazam.sig;base64,${base64Encode(bytes)}';
  }

  void _escrever32(BytesBuilder builder, int valor) {
    builder.addByte(valor & 0xFF);
    builder.addByte((valor >> 8) & 0xFF);
    builder.addByte((valor >> 16) & 0xFF);
    builder.addByte((valor >> 24) & 0xFF);
  }

  void _escrever16(BytesBuilder builder, int valor) {
    builder.addByte(valor & 0xFF);
    builder.addByte((valor >> 8) & 0xFF);
  }

  Float64List _rfft(Float64List amostras) {
    final n = amostras.length;
    final re = Float64List.fromList(amostras);
    final im = Float64List(n);
    var j = 0;
    for (var i = 1; i < n; i++) {
      var bit = n >> 1;
      while ((j & bit) != 0) {
        j ^= bit;
        bit >>= 1;
      }
      j ^= bit;
      if (i < j) {
        final tmpRe = re[i];
        re[i] = re[j];
        re[j] = tmpRe;
        final tmpIm = im[i];
        im[i] = im[j];
        im[j] = tmpIm;
      }
    }
    var len = 2;
    while (len <= n) {
      final metade = len >> 1;
      final angulo = -pi / metade;
      final baseRe = cos(angulo);
      final baseIm = sin(angulo);
      var i = 0;
      while (i < n) {
        var wRe = 1.0;
        var wIm = 0.0;
        for (var k = 0; k < metade; k++) {
          final u = i + k;
          final v = u + metade;
          final parRe = re[u];
          final parIm = im[u];
          final imparRe = re[v] * wRe - im[v] * wIm;
          final imparIm = re[v] * wIm + im[v] * wRe;
          re[u] = parRe + imparRe;
          im[u] = parIm + imparIm;
          re[v] = parRe - imparRe;
          im[v] = parIm - imparIm;
          final novoRe = wRe * baseRe - wIm * baseIm;
          wIm = wRe * baseIm + wIm * baseRe;
          wRe = novoRe;
        }
        i += len;
      }
      len <<= 1;
    }
    const fator = 1.0 / (1 << 17);
    const minimo = 1e-10;
    final magnitudes = Float64List(tamanhoSaidaFft);
    for (var i = 0; i < tamanhoSaidaFft; i++) {
      final mag = (re[i] * re[i] + im[i] * im[i]) * fator;
      magnitudes[i] = mag < minimo ? minimo : mag;
    }
    return magnitudes;
  }
}

/// Gera a assinatura do Shazam a partir de PCM 16 bits mono em 16 kHz.
String gerarAssinaturaShazam(Uint8List pcm16k) =>
    _GeradorAssinatura.gerar(pcm16k);

/// Converte PCM 16 bits mono de 44,1 kHz para 16 kHz (interpolação linear).
Uint8List reamostrarPcm16(Uint8List dados, int taxaOrigem, int taxaDestino) {
  if (taxaOrigem == taxaDestino) return dados;
  final tamanhoPar = dados.length - (dados.length % 2);
  final entrada = ByteData.sublistView(dados, 0, tamanhoPar);
  final amostras = Int16List(tamanhoPar ~/ 2);
  for (var i = 0; i < amostras.length; i++) {
    amostras[i] = entrada.getInt16(i * 2, Endian.little);
  }
  final razao = taxaDestino / taxaOrigem;
  final saida = Int16List((amostras.length * razao).toInt());
  for (var i = 0; i < saida.length; i++) {
    final pos = i / razao;
    final indice = pos.toInt();
    final fracao = pos - indice;
    final valor = indice + 1 < amostras.length
        ? amostras[indice] * (1.0 - fracao) + amostras[indice + 1] * fracao
        : amostras[indice].toDouble();
    saida[i] = valor.round().clamp(-32768, 32767);
  }
  final bytes = Uint8List(saida.length * 2);
  final saidaDados = ByteData.sublistView(bytes);
  for (var i = 0; i < saida.length; i++) {
    saidaDados.setInt16(i * 2, saida[i], Endian.little);
  }
  return bytes;
}

String _uuidV4() {
  final aleatorio = Random.secure();
  final bytes = List<int>.generate(16, (_) => aleatorio.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int valor) => valor.toRadixString(16).padLeft(2, '0');
  final texto = bytes.map(hex).join();
  return '${texto.substring(0, 8)}-${texto.substring(8, 12)}-'
      '${texto.substring(12, 16)}-${texto.substring(16, 20)}-'
      '${texto.substring(20)}';
}

String _tituloSecaoShazam(Map track, String rotulo) {
  final secoes = track['sections'];
  if (secoes is! List) return '';
  for (final secao in secoes) {
    if (secao is! Map) continue;
    final metadados = secao['metadata'];
    if (metadados is! List) continue;
    for (final meta in metadados) {
      if (meta is! Map) continue;
      final titulo = _texto(meta['title']).toLowerCase();
      if (titulo == rotulo.toLowerCase()) return _texto(meta['text']);
    }
  }
  return '';
}

MusicaReconhecida? parsearRespostaShazam(String corpo) {
  final dados = jsonDecode(corpo);
  if (dados is! Map) return null;
  final track = dados['track'];
  if (track is! Map) return null;
  final titulo = _texto(track['title']);
  if (titulo.isEmpty) return null;
  final imagens = track['images'];
  var capa = '';
  if (imagens is Map) {
    capa = _texto(imagens['coverarthq'] ?? imagens['coverart']);
    if (capa.isEmpty) {
      final fundo = imagens['background'];
      if (fundo is String) capa = fundo;
    }
  }
  var album = _tituloSecaoShazam(track, 'Album');
  if (album.isEmpty) album = _tituloSecaoShazam(track, 'Álbum');
  return MusicaReconhecida(
    titulo: titulo,
    artista: _texto(track['subtitle']),
    album: album,
    capa: capa,
  );
}

Future<MusicaReconhecida?> reconhecerShazam(
  String assinatura,
  int duracaoMs,
) async {
  final url = Uri.parse(
    '$shazamTagUrl/${_uuidV4()}/${_uuidV4()}'
    '?sync=true&webv3=true&sampling=true&shazamapiversion=v3',
  );
  final resposta = await http.post(
    url,
    headers: const {
      'Content-Type': 'application/json',
      'User-Agent': shazamUserAgent,
    },
    body: jsonEncode({
      'signature': {'uri': assinatura, 'samplems': duracaoMs},
    }),
  );
  if (resposta.statusCode != 200) {
    throw Exception('O Shazam respondeu ${resposta.statusCode}');
  }
  return parsearRespostaShazam(resposta.body);
}

class ReconhecedorMusica {
  final AudioRecorder _gravador = AudioRecorder();

  static const IosRecordConfig _configIosGravacao = IosRecordConfig(
    categoryOptions: [
      IosAudioCategoryOption.defaultToSpeaker,
      IosAudioCategoryOption.allowBluetoothA2DP,
    ],
    // A sessão de áudio é configurada aqui em Dart (audio_session). Se o
    // plugin do record tentar ativar a sessão de novo, o iOS pode recusar
    // com "Session activation failed".
    // ignore: deprecated_member_use
    manageAudioSession: false,
  );

  Future<bool> temPermissao() => _gravador.hasPermission();

  /// Desativa a sessão sem falhar se algum objeto de áudio ainda a segura.
  Future<void> _desativarSessao(AudioSession sessao) async {
    if (!sessao.isConfigured) return;
    try {
      await sessao.setActive(
        false,
        avAudioSessionSetActiveOptions:
            AVAudioSessionSetActiveOptions.notifyOthersOnDeactivation,
      );
    } catch (_) {
      // A sessão pode estar ocupada; segue para a próxima etapa.
    }
  }

  /// No iOS, o player deixa a sessão ativa em modo de reprodução.
  /// A sessão é desativada antes de trocar a categoria: o iOS pode recusar
  /// ativar a sessão de gravação com "Session activation failed" se ela ainda
  /// estiver ativa em outro modo.
  Future<void> _prepararSessaoGravacao() async {
    final sessao = await AudioSession.instance;
    await _desativarSessao(sessao);
    await sessao.configure(
      AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
        avAudioSessionCategoryOptions:
            AVAudioSessionCategoryOptions.defaultToSpeaker |
            AVAudioSessionCategoryOptions.allowBluetoothA2dp,
        avAudioSessionMode: AVAudioSessionMode.defaultMode,
        avAudioSessionSetActiveOptions: AVAudioSessionSetActiveOptions.none,
      ),
    );
    Object? ultimoErro;
    for (var tentativa = 0; tentativa < 3; tentativa++) {
      if (tentativa > 0) {
        await Future.delayed(Duration(milliseconds: 300 * tentativa));
      }
      try {
        if (await sessao.setActive(true)) return;
        ultimoErro = null;
      } catch (e) {
        ultimoErro = e;
      }
    }
    throw Exception(
      'não foi possível ativar o áudio do microfone'
      '${ultimoErro == null ? '' : ': $ultimoErro'}',
    );
  }

  Future<void> _restaurarSessaoMusica() async {
    try {
      final sessao = await AudioSession.instance;
      await _desativarSessao(sessao);
      await sessao.configure(const AudioSessionConfiguration.music());
    } catch (_) {
      // Mantém a sessão atual.
    }
  }

  Future<MusicaReconhecida?> reconhecer({
    int segundos = 6,
    void Function()? aoProcessar,
  }) async {
    if (!await temPermissao()) {
      throw Exception('permissão do microfone negada');
    }
    final ios = Platform.isIOS;
    if (ios) {
      await _gravador.ios?.manageAudioSession(false);
      await _prepararSessaoGravacao();
    }
    final arquivo = File(
      '${Directory.systemTemp.path}/jamplayer_ouvinte_'
      '${DateTime.now().millisecondsSinceEpoch}.pcm',
    );
    final config = RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: 44100,
      numChannels: 1,
      iosConfig: ios ? _configIosGravacao : const IosRecordConfig(),
    );
    try {
      await _gravador.start(config, path: arquivo.path);
    } catch (e) {
      if (!ios) rethrow;
      // Tenta de novo: reativa a sessão de gravação do zero.
      try {
        await _gravador.stop();
      } catch (_) {
        // Nada gravando.
      }
      await _prepararSessaoGravacao();
      await _gravador.start(config, path: arquivo.path);
    }
    try {
      await Future.delayed(Duration(seconds: segundos));
      final caminho = await _gravador.stop();
      final origem = File(caminho ?? arquivo.path);
      if (!await origem.exists()) {
        throw Exception('gravação vazia');
      }
      final bytes = await origem.readAsBytes();
      if (await origem.exists()) {
        await origem.delete();
      }
      if (bytes.isEmpty) throw Exception('gravação vazia');
      aoProcessar?.call();
      final pcm16k = reamostrarPcm16(bytes, 44100, 16000);
      final assinatura = gerarAssinaturaShazam(pcm16k);
      final duracaoMs = (pcm16k.length ~/ 2) * 1000 ~/ 16000;
      return await reconhecerShazam(assinatura, duracaoMs);
    } finally {
      try {
        await _gravador.stop();
      } catch (_) {
        // Já parado.
      }
      if (ios) await _restaurarSessaoMusica();
    }
  }

  Future<void> cancelar() async {
    try {
      await _gravador.stop();
    } catch (_) {
      // Nada gravando.
    }
  }

  void dispose() {
    _gravador.dispose();
  }
}
