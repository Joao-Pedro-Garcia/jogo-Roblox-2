# Mercado Maluco

Jogo cooperativo de supermercado para Roblox, de 1 a 8 jogadores, em português.

![Fachada](docs/imagens/fachada.jpg)

## Abrir no Roblox Studio
1. Baixe `build/MercadoMaluco.rbxl` e abra com um duplo clique.
2. Aperte **Play** (F5). Para testar com amigos: aba **Test**, *Clients and Servers*, 2 jogadores ou mais, **Start**.
3. Para salvar progresso no Studio: publique o jogo e ligue **Game Settings > Security > Enable Studio Access to API Services**. Sem isso o jogo roda normalmente, mas não salva.
4. Ao publicar, defina o máximo de **8 jogadores** por servidor.

Quem prefere editar por arquivos: `rojo serve` e conecte pelo plugin do Rojo.

## Como se joga
Vote no turno, reponha prateleiras, opere o caixa e sobreviva ao caos. A seta amarela mostra o que fazer.

| Ação | Teclado | Controle | Celular |
|---|---|---|---|
| Usar / segunda ação | E / F | X / Y | botões na tela |
| Arremessar (segure) | clique ou G | RT | botão 🏀 |
| Largar | Q | B | botão 👇 |
| Turbo no carrinho | Shift | RT | botão 🚀 |
| Loja | M | direcional ↑ | botão LOJA |

## Desenvolvimento
- `docs/ARQUITETURA.md`: módulos e contratos. `docs/RELATORIO.md`: o que foi testado, notas e pendências.
- `tools/testar.sh`: assa o mapa, monta o place e roda as suítes no simulador (precisa de Rojo e Lune).
- `lune run tools/assar.luau`: refaz `assets/Mercado.rbxm` depois de mudar `src/world`.
- `docs/IMPORTAR_MODELOS.md`: modelos do Blender e sons originais (opcionais).
