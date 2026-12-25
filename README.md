# Meu Player

Player de música local, open source, feito em Flutter. Licença MIT.

Este é um app original. Não usa código, marca ou fontes de música de outros apps.

## Funcionalidades

- Aba **Arquivos**: adicionar vários arquivos de áudio do aparelho, com tocar, pausar, anterior/próxima e barra de progresso
- Aba **Rádio**: streaming de estações de rádio públicas da internet
- Aba **Audius**: buscar e tocar músicas do catálogo aberto do Audius
- Busca de estações e de músicas, com lista de destaques ao abrir a aba

### Fontes de streaming

- **Rádio**: usa a API pública e aberta [Radio Browser](https://www.radio-browser.info/). As estações são transmissões públicas e legais de rádio na internet.
- **Audius**: usa a API pública e gratuita [Audius](https://audius.co/), em `https://api.audius.co/v1`. Não precisa de chave de API nem de conta. O app se identifica como `MeuPlayer` no parâmetro `app_name`, como a API pede. A busca usa `/tracks/search` e os destaques usam `/tracks/trending`; o áudio vem de `/tracks/{id}/stream`, que redireciona para o arquivo de áudio. As músicas pertencem aos artistas que as publicaram e seguem a licença de cada uma.

O app não usa fontes nem APIs de apps de terceiros.

## Rodar localmente

```bash
flutter pub get
flutter run
```

## Testes

```bash
flutter test
```

## Gerar o `.ipa`

O `.ipa` do iOS precisa de macOS com Xcode. Em Linux não é possível gerar o arquivo.

### Opção 1: GitHub Actions (gerado na nuvem)

O fluxo `.github/workflows/ios-ipa.yml` compila o app em um Mac na nuvem e publica um `.ipa` sem assinatura como artefato.

1. Crie um repositório no GitHub e envie esta pasta.
2. Crie uma tag: `git tag v1.0.0 && git push origin v1.0.0`.
3. Baixe o artefato `meu_player-unsigned-ipa` na aba Actions.

O `.ipa` sem assinatura não instala direto no iPhone. Para instalar, assine-o com a sua conta Apple (grátis ou paga) usando ferramentas como AltStore, Sideloadly ou Xcode.

### Opção 2: Mac com Xcode

```bash
flutter build ipa
```

Para assinar, configure a sua equipe em `ios/Runner.xcworkspace` no Xcode.

## Como contribuir

Abra uma issue ou envie um pull request.
