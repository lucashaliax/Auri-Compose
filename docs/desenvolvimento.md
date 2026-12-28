# Para quem mexe no código

Swift nativo, só para Mac com chip Apple, macOS 15 ou mais novo. Segue o guia de design do Auri Select.

## Pastas

- `Sources/ComposeCore`: o motor. Layouts, momentos, frases, leitura das fotos, gravação segura e exportação.
- `Sources/Compose`: as telas.
- `Tests`: testes do motor. `BreakTests.swift` estraga arquivos e discos de propósito.
- `Recursos`: ícone e fontes, com as licenças.
- `extras`: geradores do ícone, das fotos de teste, das cenas ilustradas e do DMG.

## Comandos

```bash
./montar.sh          # monta o Auri Compose.app nesta pasta
./testar-motor.sh    # testa o motor
./testar.sh          # usa o app sozinho, confere cada passo e fotografa as telas
./dmg.sh pasta       # faz o DMG e o zip a partir do app montado
./publicar.sh notas.txt   # monta, faz o DMG e o zip e publica a release com o número do Info.plist
```

Outras provas do app, com `COMPOSE_PROVA=nome` antes de `./testar.sh`: `menus`, `dados`, `peso`, `queda`, `segura`, `cheia` (tela cheia), `atualiza`, `ingles` (com `COMPOSE_LINGUA=en`) e `promo` (as imagens de `docs/imagens`, com as cenas de `extras/cenas.swift`).

## Línguas

Os textos ficam no código em português, dentro de `tr("…")`. A tradução está em `Sources/ComposeCore/English.swift`, uma frase por linha. A mesma palavra com dois sentidos leva um rótulo: `Abertura##camera`.

## Nomes

O app nasceu como Lâmina. Por dentro, a identificação `com.lucashenrique.lamina` e a pasta de cópias de segurança ficaram com esse nome, para as preferências e permissões de quem já usa não se perderem. Projetos novos são `.acp`; os `.lamina` continuam abrindo.

## Regras

- As fotos originais só são lidas, nunca alteradas.
- Tudo acontece no próprio Mac. A detecção de assunto não identifica pessoas.
- Nenhum botão ou janela muda de tamanho pelo estado ou pelo texto. O roteiro de teste confere isso.
- Fotos de clientes nunca entram no repositório.
