# Lâmina

App de Mac para montar álbuns de casamento em lâminas. Nome provisório.

Swift nativo, só para Mac com chip Apple, macOS 15 ou mais novo. Segue a linguagem visual Mira, a mesma do Select.

## Pastas

- `Sources/LaminaCore`: o motor. Layouts, momentos, frases, leitura das fotos, gravação segura e exportação.
- `Sources/Lamina`: as telas.
- `Tests`: testes do motor. `BreakTests.swift` estraga arquivos e discos de propósito.
- `Recursos`: ícone e fontes, com as licenças.
- `extras`: geradores do ícone e das fotos de teste.

## Comandos

```bash
./montar.sh          # monta o Lamina.app nesta pasta
./testar-motor.sh    # testa o motor
./testar.sh          # usa o app sozinho, confere cada passo e fotografa as telas
```

Outras provas do app: `LAMINA_PROVA=dados`, `LAMINA_PROVA=peso` e `LAMINA_PROVA=queda` antes de `./testar.sh`.

## Regras

- As fotos originais só são lidas, nunca alteradas.
- Tudo acontece no próprio Mac. A detecção de assunto não identifica pessoas.
- Nenhum botão ou janela muda de tamanho pelo estado ou pelo texto. O roteiro de teste confere isso.
- Fotos de clientes nunca entram no repositório.
