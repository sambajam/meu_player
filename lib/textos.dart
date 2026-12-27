class Textos {
  const Textos({required this.ingles});

  final bool ingles;

  static const Textos pt = Textos(ingles: false);
  static const Textos en = Textos(ingles: true);

  // Abas e navegação.
  String get arquivos => ingles ? 'Files' : 'Arquivos';
  String get radio => ingles ? 'Radio' : 'Rádio';
  String get audius => 'Audius';
  String get podcast => 'Podcast';
  String get acervo => ingles ? 'Archive' : 'Acervo';
  String get bandcamp => 'Bandcamp';
  String get soundCloud => 'SoundCloud';
  String get youtubeMusic => 'YouTube Music';
  String get aiMusic => 'AI-Music';
  String get reconhecer => ingles ? 'Recognize' : 'Reconhecer';
  String get configuracoes => ingles ? 'Settings' : 'Configurações';
  String get adicionarMusicas => ingles ? 'Add music' : 'Adicionar músicas';
  String get voltar => ingles ? 'Back' : 'Voltar';
  String get anterior => ingles ? 'Previous' : 'Anterior';
  String get proxima => ingles ? 'Next' : 'Próxima';
  String get tocar => ingles ? 'Play' : 'Tocar';
  String get pausar => ingles ? 'Pause' : 'Pausar';
  String get aoVivo => ingles ? 'Live' : 'Ao vivo';
  String get tocandoAgora => ingles ? 'Now playing' : 'Tocando agora';
  String get fechar => ingles ? 'Close' : 'Fechar';
  String get previa30 => ingles ? '30s preview' : 'prévia de 30s';
  String get buscar => ingles ? 'Search' : 'Buscar';

  // Arquivos.
  String get vazioArquivos => ingles
      ? 'No music yet.\nTap the icon above to add audio files.'
      : 'Nenhuma música ainda.\nToque no ícone acima para adicionar arquivos de áudio.';

  // Buscas.
  String get buscarEstacao => ingles ? 'Search station' : 'Buscar estação';
  String get hintEstacao =>
      ingles ? 'e.g. jazz, rock, news' : 'Ex.: jazz, rock, notícias';
  String get buscarMusica => ingles ? 'Search music' : 'Buscar música';
  String get hintAudius =>
      ingles ? 'e.g. lofi, electronic, rock' : 'Ex.: lofi, eletrônica, rock';
  String get hintBandcamp =>
      ingles ? 'e.g. indie, electronic, jazz' : 'Ex.: indie, eletrônica, jazz';
  String get hintSoundCloud =>
      ingles ? 'e.g. lofi, electronic, rock' : 'Ex.: lofi, eletrônica, rock';
  String get hintYouTubeMusic =>
      ingles ? 'e.g. top hits, lofi, pop' : 'Ex.: top hits, lofi, pop';
  String get buscarPodcast => ingles ? 'Search podcast' : 'Buscar podcast';
  String get hintPodcast => ingles
      ? 'e.g. history, news, science'
      : 'Ex.: história, notícias, ciência';
  String get buscarAcervo => ingles ? 'Search the Archive' : 'Buscar no Acervo';
  String get hintAcervo =>
      ingles ? 'e.g. jazz, blues, rock' : 'Ex.: jazz, blues, rock';

  // Listas vazias.
  String get vazioEstacoes =>
      ingles ? 'No station to show.' : 'Nenhuma estação para mostrar.';
  String get destaqueEstacoes => ingles
      ? 'Popular stations appear here.'
      : 'Estações populares aparecem aqui.';
  String get vazioMusicas =>
      ingles ? 'No music to show.' : 'Nenhuma música para mostrar.';
  String semDestaqueMusica(String fonte) => ingles
      ? 'No featured music on $fonte.'
      : 'Nenhuma música em destaque no $fonte.';
  String get destaqueAudius => ingles
      ? 'Featured Audius music appears here.'
      : 'Músicas em destaque do Audius aparecem aqui.';
  String get destaqueBandcamp => ingles
      ? 'Featured Bandcamp music appears here.'
      : 'Músicas em destaque do Bandcamp aparecem aqui.';
  String get destaqueSoundCloud => ingles
      ? 'Featured SoundCloud music appears here.'
      : 'Músicas em destaque do SoundCloud aparecem aqui.';
  String get destaqueYouTubeMusic => ingles
      ? 'Featured YouTube Music songs appear here.'
      : 'Músicas em destaque do YouTube Music aparecem aqui.';
  String get destaqueAcervo => ingles
      ? 'Featured Internet Archive music appears here.'
      : 'Músicas em destaque do Internet Archive aparecem aqui.';
  String get semDestaqueAcervo => ingles
      ? 'No featured audio on the Archive.'
      : 'Nenhum áudio em destaque no Acervo.';
  String get vazioPodcasts =>
      ingles ? 'No podcast to show.' : 'Nenhum podcast para mostrar.';
  String get destaquePodcasts => ingles
      ? 'Featured podcasts appear here.'
      : 'Podcasts em destaque aparecem aqui.';
  String get vazioEpisodios =>
      ingles ? 'No episode to show.' : 'Nenhum episódio para mostrar.';
  String get vazioAcervo =>
      ingles ? 'No audio to show.' : 'Nenhum áudio para mostrar.';
  String get vazioFaixas =>
      ingles ? 'No track to show.' : 'Nenhuma faixa para mostrar.';

  // Mensagens de erro e estado.
  String erroAbrirArquivos(Object e) => ingles
      ? 'Could not open the files: $e'
      : 'Não foi possível abrir os arquivos: $e';
  String erroTocar(String nome, Object e) => ingles
      ? 'Could not play "$nome": $e'
      : 'Não foi possível tocar "$nome": $e';
  String erroCodigo(String fonte, int codigo) => ingles
      ? 'The $fonte search failed (code $codigo).'
      : 'A busca do $fonte falhou (código $codigo).';
  String erroSemConexao(String fonte, Object e) =>
      ingles ? 'No connection to $fonte: $e' : 'Sem conexão com $fonte: $e';
  String falhaFonte(String fonte, String motivo) => ingles
      ? 'The $fonte search failed ($motivo).'
      : 'A busca do $fonte falhou ($motivo).';
  String nenhumEstacao(String termo) => ingles
      ? 'No station found for "$termo".'
      : 'Nenhuma estação encontrada para "$termo".';
  String nenhumAudius(String termo) => ingles
      ? 'No music found for "$termo" on Audius.'
      : 'Nenhuma música encontrada para "$termo" no Audius.';
  String nenhumBandcamp(String termo) => ingles
      ? 'No music found for "$termo" on Bandcamp.'
      : 'Nenhuma música encontrada para "$termo" no Bandcamp.';
  String nenhumSoundCloud(String termo) => ingles
      ? 'No music found for "$termo" on SoundCloud.'
      : 'Nenhuma música encontrada para "$termo" no SoundCloud.';
  String nenhumYouTubeMusic(String termo) => ingles
      ? 'No music found for "$termo" on YouTube Music.'
      : 'Nenhuma música encontrada para "$termo" no YouTube Music.';
  String nenhumAcervo(String termo) => ingles
      ? 'No audio found for "$termo" on the Archive.'
      : 'Nenhum áudio encontrado para "$termo" no Acervo.';
  String erroFeedPodcast(int codigo) => ingles
      ? 'The podcast feed failed (code $codigo).'
      : 'O feed do podcast falhou (código $codigo).';
  String nenhumPodcast(String termo) => ingles
      ? 'No podcast found for "$termo".'
      : 'Nenhum podcast encontrado para "$termo".';
  String get nenhumEpisodioPodcast => ingles
      ? 'No episode found in this podcast.'
      : 'Nenhum episódio encontrado neste podcast.';
  String erroCarregarEpisodios(Object e) => ingles
      ? 'Could not load the episodes: $e'
      : 'Não foi possível carregar os episódios: $e';
  String erroDadosAcervo(int codigo) => ingles
      ? 'The item data failed (code $codigo).'
      : 'Os dados do item falharam (código $codigo).';
  String get nenhumaFaixaItem => ingles
      ? 'No MP3 track found in this item.'
      : 'Nenhuma faixa MP3 encontrada neste item.';
  String erroCarregarFaixas(Object e) => ingles
      ? 'Could not load the tracks: $e'
      : 'Não foi possível carregar as faixas: $e';

  // Erros de stream.
  String erroSoundCloudCodigo(int codigo) => ingles
      ? 'SoundCloud responded with $codigo'
      : 'o SoundCloud respondeu $codigo';
  String get erroSoundCloudChave => ingles
      ? 'could not get the public SoundCloud key'
      : 'não foi possível obter a chave pública do SoundCloud';
  String get erroSoundCloudDados => ingles
      ? 'could not get the track data'
      : 'não foi possível obter os dados da faixa';
  String get erroSemAudio =>
      ingles ? 'no audio available' : 'sem áudio disponível';
  String erroStreamCodigo(int codigo) => ingles
      ? 'the stream responded with $codigo'
      : 'o stream respondeu $codigo';
  String get erroSemEnderecoAudio =>
      ingles ? 'no audio address' : 'sem endereço de áudio';
  String erroPaginaBandcamp(int codigo) => ingles
      ? 'the page failed (code $codigo)'
      : 'a página falhou (código $codigo)';
  String get erroSemAudioPagina => ingles
      ? 'no audio found on the page'
      : 'nenhum áudio encontrado na página';
  String erroYouTubePlayer(int codigo) => ingles
      ? 'YouTube Music responded with $codigo'
      : 'o YouTube Music respondeu $codigo';
  String get erroYouTubeSemAudio => ingles
      ? 'no audio available for this track'
      : 'sem áudio disponível para esta faixa';

  // Letras.
  String get letras => ingles ? 'Lyrics' : 'Letras';
  String get buscarLetras => ingles ? 'Look up lyrics' : 'Buscar letras';
  String get carregandoLetras =>
      ingles ? 'Looking up lyrics...' : 'Buscando letras...';
  String get letrasInstrumental =>
      ingles ? 'This song is instrumental.' : 'Esta música é instrumental.';
  String get nenhumaLetra => ingles
      ? 'No lyrics found for this song.'
      : 'Nenhuma letra encontrada para esta música.';
  String erroLetras(Object e) => ingles
      ? 'Could not get the lyrics: $e'
      : 'Não foi possível buscar as letras: $e';

  // Reconhecedor de música.
  String get ouvir => ingles ? 'Listen' : 'Ouvir';
  String get ouvindo => ingles
      ? 'Listening... bring the phone close to the sound.'
      : 'Ouvindo... aproxime o telefone do som.';
  String get identificando =>
      ingles ? 'Identifying the song...' : 'Identificando a música...';
  String get toqueParaReconhecer => ingles
      ? 'Tap the button and let the app listen to the music around you.'
      : 'Toque no botão e deixe o app ouvir a música ao seu redor.';
  String get musicaNaoReconhecida => ingles
      ? 'No song matched. Try again with clearer sound.'
      : 'Nenhuma música encontrada. Tente de novo com o som mais alto.';
  String get ouvirDeNovo => ingles ? 'Listen again' : 'Ouvir de novo';
  String get buscarNoYouTube =>
      ingles ? 'Search on YouTube Music' : 'Buscar no YouTube Music';
  String get permissaoMicrofone => ingles
      ? 'Microphone permission denied. Allow it in the settings.'
      : 'Permissão do microfone negada. Libere nas configurações.';
  String erroReconhecer(Object e) => ingles
      ? 'Could not recognize the music: $e'
      : 'Não foi possível reconhecer a música: $e';

  // AI-Music.
  String get aiCriarMusica => ingles ? 'Create song' : 'Criar música';
  String get aiCover => ingles ? 'Cover / new version' : 'Cover / nova versão';
  String get aiEstilo => ingles ? 'Style and voice' : 'Estilo e voz';
  String get aiEstiloDica => ingles
      ? 'e.g. acoustic pop, warm female voice, guitar. '
            'You can describe several voices for a duet.'
      : 'Ex.: pop acústico, voz feminina suave, violão. '
            'Você pode descrever várias vozes para um dueto.';
  String get aiLetras => ingles ? 'Lyrics' : 'Letras';
  String get aiLetrasDica => ingles
      ? 'Use [Verse] and [Chorus] to mark the parts.'
      : 'Use [Verso] e [Refrão] ou [Verse] e [Chorus] para marcar as partes.';
  String get aiGerarLetra => ingles ? 'Write lyrics with AI' : 'Gerar letra com IA';
  String get aiConceito => ingles ? 'Song idea' : 'Tema da música';
  String get aiConceitoDica => ingles
      ? 'e.g. a love song by the sea at night'
      : 'Ex.: uma canção de amor à beira-mar à noite';
  String get aiIdioma => ingles ? 'Lyrics language' : 'Idioma da letra';
  String get aiInstrumental => ingles ? 'Instrumental' : 'Instrumental';
  String get aiAcapela => ingles ? 'A cappella' : 'A capela';
  String get aiModoLetra => ingles ? 'Lyric mode' : 'Modo da letra';
  String get aiModoLetraDica => ingles
      ? 'With planning on, the AI creates the melody first. '
            'Off is faster.'
      : 'Com o planejamento ligado, a IA cria a melodia primeiro. '
            'Desligado é mais rápido.';
  String get aiGerar => ingles ? 'Generate song' : 'Gerar música';
  String get aiArquivoOrigem => ingles ? 'Source song' : 'Música de origem';
  String get aiEscolherAudio =>
      ingles ? 'Choose audio file' : 'Escolher arquivo de áudio';
  String get aiAnalisar => ingles ? 'Read melody and lyrics' : 'Ler melodia e letra';
  String get aiAnalisando =>
      ingles ? 'Reading the source song...' : 'Lendo a música de origem...';
  String get aiGerando => ingles
      ? 'Generating the song... this can take a few minutes.'
      : 'Gerando a música... isso pode levar alguns minutos.';
  String get aiResultado => ingles ? 'Generated song' : 'Música gerada';
  String get aiAbrirResultado =>
      ingles ? 'Play generated song' : 'Tocar música gerada';
  String get aiSemEstilo => ingles
      ? 'Type a style and voice description.'
      : 'Digite um estilo e uma voz.';
  String get aiSemLetras => ingles
      ? 'Type the lyrics or write them with AI.'
      : 'Digite a letra ou gere com IA.';
  String get aiSemOrigem => ingles
      ? 'Choose the source audio first.'
      : 'Escolha o áudio de origem primeiro.';
  String get aiSemAnalise => ingles
      ? 'Read the source song first.'
      : 'Leia a melodia da música de origem primeiro.';
  String get aiAnaliseOk => ingles
      ? 'Melody and lyrics read. Adjust the style and voice and generate.'
      : 'Melodia e letra lidas. Ajuste o estilo e a voz e gere.';
  String get aiModoCompleto => ingles ? 'Full' : 'Completo';
  String get aiModoMelodia => ingles ? 'Melody' : 'Melodia';
  String get aiModoRapido => ingles ? 'Fast' : 'Rápido';
  String get aiSemConceito => ingles
      ? 'Type the song idea first.'
      : 'Digite o tema da música primeiro.';
  String erroIaMusica(Object e) => ingles
      ? 'AI-Music failed: $e'
      : 'A AI-Music falhou: $e';

  // Configurações.
  String get configIdioma => ingles ? 'App language' : 'Idioma do aplicativo';
  String get portugues => 'Português';
  String get inglesRotulo => 'English';
  String get configFiltros =>
      ingles ? 'Content filters' : 'Filtros de conteúdo';
  String get configFiltrosDica => ingles
      ? 'Filters apply to searches and content lists.'
      : 'Os filtros valem para as buscas e listas de conteúdo.';
  String get filtroRegiao => ingles ? 'Region' : 'Região';
  String get filtroIdioma => ingles ? 'Content language' : 'Idioma do conteúdo';
  String get filtroGenero => ingles ? 'Genre' : 'Gênero';
  String get filtroAno => ingles ? 'Year' : 'Ano';
  String get todos => ingles ? 'All' : 'Todos';
  String get aplicarFiltros => ingles ? 'Apply filters' : 'Aplicar filtros';
  String get limparFiltros => ingles ? 'Clear filters' : 'Limpar filtros';
}
