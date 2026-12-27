# JamPlayer

Player de música, rádio e podcasts, open source, feito em Flutter. Licença MIT.

Este é um app original. Não usa código, marca ou fontes de música de outros apps.

## Funcionalidades

- Aba **Arquivos**: adicionar vários arquivos de áudio do aparelho, com tocar, pausar, anterior/próxima e barra de progresso
- Aba **Rádio**: streaming de estações de rádio públicas do mundo todo
- Aba **Audius**: buscar e tocar músicas do catálogo aberto do Audius
- Aba **JioSaavn**: buscar e tocar músicas do catálogo do JioSaavn, em vários idiomas
- Aba **Podcast**: buscar podcasts do mundo todo e tocar os episódios dos feeds RSS
- Aba **Acervo**: buscar e tocar músicas e áudios abertos do Internet Archive
- Aba **Bandcamp**: buscar e tocar músicas do Bandcamp (prévia pública de 128 kbps)
- Aba **SoundCloud**: buscar e tocar músicas públicas do SoundCloud (algumas faixas tocam só uma prévia de 30s)
- Aba **YouTube Music**: buscar e tocar músicas e vídeos musicais do YouTube Music
- **Scroll infinito**: as listas carregam mais conteúdo ao rolar até o fim, enquanto houver resultados
- **Capas maiores** nas listas de conteúdo
- **Configurações** no canto superior direito: idioma do app (português ou inglês) e filtros de conteúdo por região, idioma, gênero e ano
- **Tocando agora**: toque no play, na barra do player ou deslize para cima nela para ver a faixa em destaque com a capa grande. Deslize para baixo para voltar à lista; a música continua tocando
- **Busca ampla**: a caixa de busca ocupa a largura toda e o botão de buscar é um ícone
- Reprodução em segundo plano: o áudio continua quando a tela é desligada ou o app vai para trás. Os controles aparecem na notificação (Android) e na tela de bloqueio (iOS)
- Busca de estações, músicas e podcasts, com lista de destaques ao abrir a aba

### Fontes (grátis e sem chave de API)

- **Rádio**: usa a API pública e aberta [Radio Browser](https://www.radio-browser.info/). As estações são transmissões públicas e legais de rádio na internet.
- **Audius**: usa a API pública e gratuita [Audius](https://audius.co/), em `https://api.audius.co/v1`. Não precisa de chave de API nem de conta. O app se identifica como `JamPlayer` no parâmetro `app_name`, como a API pede. A busca usa `/tracks/search` e os destaques usam `/tracks/trending`; o áudio vem de `/tracks/{id}/stream`, que redireciona para o arquivo de áudio. As músicas pertencem aos artistas que as publicaram e seguem a licença de cada uma.
- **JioSaavn**: usa APIs públicas não oficiais do JioSaavn, em `https://saavnx.vercel.app/api/search/songs` e, como reserva, `https://saavn.sumit.co/api/search/songs`. Não precisa de chave nem de conta. Se um servidor falhar (por exemplo, com erro 429 de limite de acesso), o app tenta o outro. A busca usa o parâmetro `query` e os destaques usam o termo `top hits`; o áudio vem no campo `downloadUrl` de cada resultado, na qualidade mais alta. As músicas pertencem aos artistas e gravadoras do catálogo do JioSaavn.
- **Podcast**: usa a API pública [iTunes Search](https://itunes.apple.com/search) (Apple) para achar podcasts e o endereço do feed RSS de cada um. Os episódios são lidos do próprio feed RSS do podcast. Não precisa de chave nem de conta.
- **Acervo**: usa a API pública do [Internet Archive](https://archive.org/), em `https://archive.org/advancedsearch.php` para a busca e `https://archive.org/metadata/{id}` para a lista de faixas. O áudio vem de `https://archive.org/download/{id}/{arquivo}`. Não precisa de chave.
- **Bandcamp**: usa a busca pública interna do site (`https://bandcamp.com/api/bcsearch_public_api/1/autocomplete_elastic`). Ao tocar, o app abre a página da faixa e pega o link público de prévia MP3 de 128 kbps (`data-audiourl`). Não precisa de chave.
- **SoundCloud**: usa a API pública da web (`https://api-v2.soundcloud.com`). O app lê a chave pública do player web do SoundCloud na hora da busca e renova a chave se ela expirar. As faixas com política de prévia tocam só 30 segundos e aparecem com o aviso "prévia de 30s". A paginação usa o `next_href` da resposta.
- **YouTube Music**: usa a busca interna do YouTube Music (`https://music.youtube.com/youtubei/v1/search`, cliente `WEB_REMIX`) sem chave de API. Ao tocar, o app pede o áudio ao player (`https://www.youtube.com/youtubei/v1/player`, cliente `IOS_PRODUCER` e, como reserva, `IOS` e `ANDROID_VR`), que devolve um endereço direto de áudio. O app escolhe o melhor áudio (itag 140, m4a). Não precisa de chave.

O app não usa fontes nem APIs de apps de terceiros.

As APIs de JioSaavn, Bandcamp, SoundCloud e YouTube Music são servidores públicos de terceiros, sem garantia de disponibilidade. Se uma delas sair do ar, a aba mostra um erro e as outras abas continuam funcionando.

### Filtros de conteúdo

O botão de configurações (canto superior direito) abre o painel com o idioma do app e os filtros de região, idioma, gênero e ano. Os filtros são globais: ao aplicar, o app recarrega todas as abas de conteúdo. Cada aba usa os filtros que a sua API suporta:

- **Rádio**: país, idioma e gênero (tags da API).
- **JioSaavn**: idioma da API e gênero/ano no termo de busca.
- **YouTube Music**: região (`gl`), idioma (`hl`) e gênero/ano no termo.
- **Audius, Bandcamp, SoundCloud**: gênero e ano entram no termo de busca.
- **Acervo**: idioma, gênero (`subject`) e ano na consulta.
- **Podcast**: região (loja de país do iTunes).

## Rodar localmente

```bash
flutter pub get
flutter run
```

## Testes

```bash
flutter test
flutter analyze
```

## Gerar o `.ipa`

O `.ipa` do iOS precisa de macOS com Xcode. Em Linux não é possível gerar o arquivo.

### Opção 1: GitHub Actions (gerado na nuvem)

O fluxo `.github/workflows/ios-ipa.yml` compila o app em um Mac na nuvem e publica um `.ipa` sem assinatura como artefato. Ele roda de duas formas:

- quando você envia uma tag que começa com `v` (ex.: `v1.1.0`);
- quando você clica em **Run workflow** na aba Actions.

#### Passo a passo para atualizar o app e gerar um novo `.ipa`

1. Faça as mudanças no código. Se quiser, rode `flutter test` e `flutter analyze` antes de enviar.
2. Aumente a versão em `pubspec.yaml`. O formato é `versao+numero_do_build`. A cada envio, mude os dois números. Exemplo: de `1.1.0+2` para `1.1.1+3`. O iPhone usa essa versão para saber que o app é mais novo.
3. Veja o que mudou:
   ```bash
   git status
   git diff
   ```
4. Salve as mudanças no Git:
   ```bash
   git add .
   git commit -m "Descreva a mudança em poucas palavras"
   ```
   Antes de usar `git add .`, confira se não há arquivos privados ou estranhos na lista. Nunca envie chaves, senhas ou arquivos `.env`.
5. Envie para o GitHub:
   ```bash
   git push origin main
   ```
6. Gere o build de uma das duas formas:
   - **Na tag:** crie uma tag com a mesma versão do `pubspec.yaml` e envie:
     ```bash
     git tag v1.1.0
     git push origin v1.1.0
     ```
     Não use uma tag que já existe. Para ver as tags: `git tag`.
   - **Pelo site:** abra o repositório no GitHub, clique em **Actions**, escolha **Build IPA (sem assinatura)** e clique em **Run workflow** no branch `main`.
7. Espere o círculo verde. O build leva uns 5 a 10 minutos. Se ficar vermelho, clique na execução para ver o passo que falhou.
8. Na página da execução, desça até **Artifacts** e baixe `jamplayer-unsigned-ipa`. O arquivo zip contém `jamplayer-unsigned.ipa`, sem assinatura.

O `.ipa` sem assinatura não instala direto no iPhone. Para instalar, assine-o com a sua conta Apple (grátis ou paga) usando ferramentas como AltStore, Sideloadly, Xcode ou o iDroid (no Android).

### Opção 2: Mac com Xcode

```bash
flutter build ipa
```

Para assinar, configure a sua equipe em `ios/Runner.xcworkspace` no Xcode.

## Como contribuir

Abra uma issue ou envie um pull request.
