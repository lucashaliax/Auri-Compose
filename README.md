# Auri Compose

App de Mac para montar álbuns de casamento em lâminas.

Swift nativo, só para Mac com chip Apple, macOS 15 ou mais novo. Segue a linguagem visual Mira, a mesma do Select.

## Pastas

- `Sources/ComposeCore`: o motor. Layouts, momentos, frases, leitura das fotos, gravação segura e exportação.
- `Sources/Compose`: as telas.
- `Tests`: testes do motor. `BreakTests.swift` estraga arquivos e discos de propósito.
- `Recursos`: ícone e fontes, com as licenças.
- `extras`: geradores do ícone e das fotos de teste.

## Comandos

```bash
./montar.sh          # monta o Auri Compose.app nesta pasta
./testar-motor.sh    # testa o motor
./testar.sh          # usa o app sozinho, confere cada passo e fotografa as telas
```

Outras provas do app: `COMPOSE_PROVA=dados`, `COMPOSE_PROVA=peso` e `COMPOSE_PROVA=queda` antes de `./testar.sh`.

## Nomes

O app nasceu como Lâmina. Por dentro, a identificação `com.lucashenrique.lamina` e a pasta de cópias de segurança ficaram com esse nome, para as preferências e permissões de quem já usa não se perderem. Projetos novos são `.acp`; os `.lamina` continuam abrindo.

## Regras

- As fotos originais só são lidas, nunca alteradas.
- Tudo acontece no próprio Mac. A detecção de assunto não identifica pessoas.
- Nenhum botão ou janela muda de tamanho pelo estado ou pelo texto. O roteiro de teste confere isso.
- Fotos de clientes nunca entram no repositório.
