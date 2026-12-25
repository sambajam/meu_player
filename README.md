# Meu Player

Player de música local, open source, feito em Flutter. Licença MIT.

Este é um app original. Não usa código, marca ou fontes de música de outros apps.

## Funcionalidades

- Aba **Arquivos**: adicionar vários arquivos de áudio do aparelho, com tocar, pausar, anterior/próxima e barra de progresso
- Aba **Rádio**: streaming de estações de rádio públicas da internet
- Busca de estações por nome (ex.: jazz, rock, notícias)

A aba Rádio usa a API pública e aberta [Radio Browser](https://www.radio-browser.info/). As estações são transmissões públicas e legais de rádio na internet. O app não usa fontes nem APIs de apps de terceiros.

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
# meu_player
