# Relatório de entrega e auditoria

Tudo aqui foi feito **sem o Roblox Studio**. Os testes rodam o arquivo do jogo num simulador próprio (`tests/motor`), que não tem a física, a renderização nem o som reais do Roblox.

## Implementado
- **Ciclo completo**: voto do modo, turno, resultado com estrelas e prêmios, próximo turno. Quatro modos e seis "maluquices do dia".
- **Mercado**: fachada, estacionamento, 12 prateleiras, padaria com forno, açougue, geladeiras, feira, 2 caixas e autoatendimento, balcão de pedidos, gerência, depósito, doca e galinheiro (1.878 peças).
- **Tarefas**: repor, arremessar caixas, guardar entregas, assar pão, limpar, recolher, montar pedidos, operar caixa, ajudar clientes, consertar. Três metas coletivas por turno.
- **Clientes**: 10 personalidades com máquina de estados, filas, paciência, falas e reações.
- **Caos**: 11 acontecimentos (apagão, carrinhos rebeldes, prateleira bamba, geladeira pifada, promoção, excursão, entrega dobrada, telefone, ninja, galinhas, melancia gigante).
- **Economia e progressão**: moedas pessoais, cofre da equipe, 10 níveis de mercado, 6 melhorias, 22 itens de personalização, 13 conquistas com título. Nada é pago com dinheiro real.
- **Persistência**: trava de sessão, salvamento automático e perfil temporário quando o serviço falha.
- **Interface** para computador, tablet, celular e controle.

## Testes executados
Quinze suítes, 142 testes, todos passando. Cobrem turnos com 1, 2 e 4 robôs, três turnos seguidos sem vazamento, cada acontecimento resolvido e ignorado, saída de jogador no meio de cada ação, dados inválidos em todos os remotes, resposta duplicada no caixa, falhas do serviço de dados e telas em teclado e toque.

### Encontrados e corrigidos
- Sair e voltar rápido perdia o progresso recente.
- Salvamento automático atrasado prendia o perfil de quem já tinha saído.
- Cliente na fila gerava erro ao ser interrompido.
- Cliente assustado corria para dentro da prateleira.
- Carrinhos rebeldes eram rápidos demais para alcançar.
- Produtos do último cliente ficavam guardados na tela ao fechar o caixa.
- Telas sobrepostas: loja, votação, caixa, pedido e seta-guia.

## Não testado (só dá para confirmar no Studio)
- Sensação real da física: carrinho, caixas, melancia passando pelas portas, tombos.
- Poses de braço em avatares de verdade e encaixe de avental e chapéu.
- Sons, partículas, iluminação e desempenho em celular.
- Salvamento no serviço real do Roblox e rede com jogadores reais.
- Se é divertido: nenhuma pessoa jogou ainda.

## Não concluído
- Modelos de Blender só para os produtos e a galinha; carrinho, caminhão e chapéus usam peças nativas.
- Sons originais prontos, mas ainda não enviados; a música fica muda até lá.
- As malhas ainda não foram importadas no Studio.

## Notas (0 a 10, sem arredondar por potencial)
| Item | Nota | Por quê |
|---|---|---|
| Originalidade | 7,5 | Tema conhecido, com humor e acontecimentos próprios |
| Diversão imediata | 5 | Projetada, não comprovada: ninguém jogou |
| Potencial de compartilhamento | 6 | Melancia, ninja e cestas favorecem clipes; falta prova |
| Identidade visual | 8 | Encarte coerente do letreiro ao menu, visto em renders |
| Qualidade do supermercado | 8 | Todos os setores têm função |
| Física | 4,5 | Lógica testada; sensação real desconhecida |
| Inteligência dos clientes | 7,5 | Comportamentos distintos, sem travar nas simulações |
| Eventos e caos | 7 | Os 11 abrem, resolvem e limpam |
| Economia | 6,5 | Sem duplicação nos testes; ritmo calibrado só com robôs |
| Progressão | 6,5 | Completa, sem ajuste com jogadores |
| Multiplayer | 6 | Até 4 simulados; 8 e rede real não |
| Interface | 7,5 | Conferida em três tamanhos por aproximação |
| Áudio | 4 | Reservas embutidas; originais não enviados, nada ouvido no jogo |
| Animações | 5 | Procedurais, nunca vistas em movimento |
| Rejogabilidade | 6,5 | Boa variedade; retenção desconhecida |
| Desempenho | 5 | Orçamento controlado, sem medição em aparelho |
| Estabilidade | 7 | Sem erros conhecidos no simulador |
| Segurança | 8 | Servidor decide tudo; remotes atacados nos testes |

**Nota geral: 6,4.** Não há falha crítica conhecida, mas o jogo ainda não foi visto rodando no Roblox.

## O que falta para o 10
1. Jogar no Studio e ajustar carrinho, arremesso, melancia e tombos.
2. Testar com 8 pessoas e medir quadros por segundo num celular modesto.
3. Enviar os sons e importar os modelos.
4. Observar jogadores novos e recalibrar metas, preços e ritmo.
