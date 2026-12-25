# MERCADO MALUCO: arquitetura e contratos

Projeto Rojo. O mapa é gerado por código, assado em `assets/Mercado.rbxm` e entra no place em `Workspace.Mercado`.
Jogo em PT-BR, 1 a 8 jogadores, servidor autoritativo. Fundamentos: `src/shared/*` e `src/server/Services/{Estado,Perfil,Economia,Carga,Interacao,Rodada,Loja,Recordes}.luau`.

## Regras gerais
- Luau, tabs, módulos `ModuleScript`. Nomes em português. Comentários curtos em português só onde não é óbvio.
- Serviços do servidor: `src/server/Services/Nome.luau`, retornam tabela; `iniciar()` opcional; `aoIniciarTurno(info)` e `aoTerminarTurno()` opcionais (chamados por Rodada; `info = {modo, modoId, mod, nivel, jogadores}`). Outros serviços só por `S.Nome` (`local S = require(script.Parent.Parent.Contexto)`), dentro de funções.
- Controladores do cliente: `src/client/Controllers/Nome.luau`, `iniciar()`; contexto compartilhado `src/client/Contexto.luau` (tabela `C.Nome`).
- Dinheiro SÓ por `S.Economia.ganhar(p, valor, motivo, pos)` e `S.Economia.vender(valor)`. Estatística por `S.Rodada.stat(p, nome, n)`. Números em `Config`.
- `CollectionService` tag **`Interativo`** + atributo **`Tipo`** (chaves em `Regras.luau`) marca todo alvo. Regras em `Regras.resolver` são compartilhadas; o servidor registra com `S.Interacao.registrar(Tipo, function(p, alvo, acaoId))` e recebe só ações já validadas.
- Estado da partida: atributos de `ReplicatedStorage.Estado` (ver `Estado.luau`). Atributos do Player: `Carga` (texto, ver `Shared/Carga`), `Empurrando` (bool ou nil), `Combo`, `ComboAte`, `MoedasTurno`, `Titulo`, `Uniforme`, `Chapeu`, `Ferramenta`, `CarrinhoSkin`, `Caixa` (id do caixa que opera, ou nil).
- Conexões: desconectar; nada de loop por frame no servidor (máx 10 Hz, um loop por serviço, encerrado fora do turno). Sem `wait/spawn/delay` antigos. Sem peças destruídas pela metade ao fim do turno: `aoTerminarTurno` limpa tudo.
- PROIBIDO inventar asset id. Sons só `rbxasset://sounds/...` embutidos no cliente Roblox + `Shared/Sons.luau` (ids vazios, preenchidos após upload). Nada de `rbxassetid://` inventado (imagens incluídas): ícones são emoji ou desenhados com Frames.
- Só APIs reais do Roblox. O teste headless valida nome de propriedade/enum contra o banco de reflexão.

## Mundo (Workspace.Mercado)  — dono: Mundo
Construído por `src/world/Construtor.luau` (`return function(): Model`), executado por `tools/assar.luau` (Lune) e só com API disponível em Lune `roblox` (Instance.new, propriedades, SetAttribute, AddTag, Parent...). Coordenadas SEMPRE de `Shared/Layout`.
`src/shared/Modelos.luau` (ModuleScript usado por mapa, servidor e cliente; também roda em Lune): fábrica de peças.
- `Modelos.produto(id) -> Model` unidade do produto (3 a 8 peças, ~1.2 a 1.6 studs, `PrimaryPart`, peças Anchored=false, CanCollide=false, Massless=true, soldadas por WeldConstraint à PrimaryPart). Pivô no centro da base.
- `Modelos.caixa(produto, qtd) -> Model` caixa 2.4 studs com rótulo da cor do produto. PrimaryPart "Corpo" colide; demais sem colisão. Pivô no centro.
- `Modelos.carrinho(skinId) -> Model` carrinho ~3 larg × 4.6 comp × 3.6 alt, frente = -Z local (LookVector do pivô), PrimaryPart "Base" (caixa invisível de colisão, atrito baixo), atributo Tipo="Carrinho", attachments "AlcaE","AlcaD","Rastro" na Base, pontos "Vaga1".."Vaga4" (Attachment) para caixas.
- `Modelos.galinha()`, `Modelos.melancia(diametro)` (PrimaryPart esfera "Corpo"), `Modelos.poca(raio, cor)`, `Modelos.esfregao(cor)`, `Modelos.chapeu(id) -> Model?` (pivô = topo da cabeça), `Modelos.caminhao()`.
- `Modelos.cliente(tipoVisual, semente) -> Model` boneco cartunesco próprio (sem Humanoid), ~5.5 studs, cabeça grande, PrimaryPart "Raiz" (invisível, pivô nos PÉS), partes nomeadas `Tronco`,`Cabeca`,`BracoE`,`BracoD`,`PernaE`,`PernaD` ligadas por Motor6D de mesmo nome dentro da Raiz/Tronco (para animar por `.Transform`/C0), acessórios soldados. tipoVisual ∈ apressado, indeciso, impaciente, comprador, distraido, exigente, maluco, vovo, ninja, turista. Silhuetas claramente diferentes.
- Se existir `ReplicatedStorage.Assets.Meshes[nome]` (MeshPart/Model importado do Blender) usar um clone dele no lugar das peças visuais (nomes: `produto_<id>`, `carrinho`, `galinha`, `melancia`, ...). Senão, peças.

Instâncias obrigatórias no mapa (todas com tag Interativo quando têm Tipo):
- `Mercado.Prateleiras.<id>` Model Tipo=Prateleira, atributos Produto, Estoque=0, Capacidade=24, Bloqueada=false, Nivel. Contém Attachments/Parts invisíveis `Vagas/V01..V24` (peças 0.2, Transparency 1, sem colisão) onde o cliente desenha os produtos (CFrame orientado; olhando para o corredor), um `Tapume` (Model "EM OBRAS", colisão ligada, cobre a frente) que o CLIENTE mostra/esconde conforme Bloqueada, e SurfaceGui de etiqueta de preço.  Para "pao" idem na padaria; "carne" no açougue.
- `Mercado.Paletes.<produto>` (insumo: massa no lugar de pao) Model Tipo=Palete, Produto, Estoque=0, Bloqueada=false; vagas `Vagas/V1..V8` para caixas.
- `Mercado.Forno` Model Tipo=Forno, Estado="vazio", Bloqueada; peça "Porta", peça "Fumaca" (com ParticleEmitter desligado).
- `Mercado.Caixas.Caixa1..3` Model Tipo=Registradora, Id, Operador=0, Automatico, Travado=false; peças "Tela" (com SurfaceGui/TextLabel "Texto"), "Luz".
- `Mercado.Pedidos` Tipo=Pedidos, Falta=""; `Mercado.Telefone` Tipo=Telefone, Tocando=false; `Mercado.Disjuntor` Tipo=Disjuntor, Desligado=false, peça "Alavanca"; `Mercado.Armario` Tipo=Armario; `Mercado.Esfregoes` Tipo=Esfregoes; `Mercado.Galinheiro` Tipo=Galinheiro.
- `Mercado.QuadroRecordes` com TextLabel "Lista"; `Mercado.Placa` (letreiro); `Mercado.Luzes` (Folder de peças "Luminaria" Neon com luz dentro); `Mercado.Portas.Entrada/Saida` Models com folhas "FolhaE"/"FolhaD" (o cliente anima); `Mercado.PortaDoca`; `Mercado.Piramides.P1/P2` pastas de peças-lata ANCORADAS (o servidor solta quando batidas), CFrame original em atributo não: o servidor guarda no início.
- SpawnLocations em `Layout.spawnJogadores`. Paredes invisíveis no limite do estacionamento.
- Limite: ≤ 5500 peças no total; CanCollide/CastShadow/CanQuery/CanTouch desligados em detalhe.

## Soltos (Workspace.Soltos, Folder criada por Estoque)
Caixas (Tipo=Caixa, Produto, Qtd), itens (Tipo=ItemSolto, Produto), poças (Tipo=Poca, Raio, Sujeira=1..0), galinhas (Tipo=Galinha), melancia. Criados pelo servidor com `Modelos`.

## Serviços e donos
**Estoque** (dono: Tarefas): `prateleira(id)`→Model, `estoque(id)`, `tirar(id,n)->boolean`, `por(id,n)->number adicionado`, `liberado(id)`, `desabar(id)` (metade do estoque vira itens soltos, Desabada=true), `tremer(id, seg)` (Tremendo; se ninguém segurar, desaba), `defeito(id)` (geladeira: perde estoque aos poucos e faz poças até 4 pancadas), `soltarCaixa(prod,qtd,cf,vel,autor?)`, `soltarItem(prod,cf,vel)`, `palete(id)`. Arremesso: caixa solta com `autor` que toca/chega à prateleira certa (checagem de proximidade a 10 Hz enquanto voa, até 3 s) repõe e vale CESTA (bônus por distância; ×3 no modificador `arremesso`; aviso para todos quando ≥25 studs). Caixa que acerta jogador: `Empurrao` leve com imunidade.
**Entregas** (Tarefas): caminhão periódico, caixas voam da traseira para a zona; `chegar(mult, atrasada?)`; escolhe produtos com menos estoque. **Pedidos** (Tarefas): `criar(absurdo)`, 2-4 itens, prazo, balcão; pendente em `atual()`. **Limpeza** (Tarefas): `criarPoca(pos, cor, raio)->Instance?`, `pocas()`; esfregar reduz Sujeira. Jogador anda sobre poça: o CLIENTE detecta e tomba.
**Tarefas** (Tarefas): a cada 1 s em turno monta a lista a partir do estado real (até 6, prioridade), 3 metas coletivas sorteadas com prêmio, remote `Tarefas`.
**Clientes** (dono: Clientes): modelos em `Workspace.Clientes`, tag Interativo, Tipo=Cliente, atributos `Visual`, `Semente`, `Estado` (entrando, andando, olhando, pegando, pedindo, perdido, fila, pagando, saindo, bravo, fugindo, caido), `Pedindo`, `Paciencia` 0..1, `Fala`, `Escala`. Movimento SEM tráfego por frame: atributos `De`(V3) `Para`(V3) `T0`(server time) `Vel`; o cliente interpola. O servidor cria só um Model leve com Raiz ancorada; o cliente desenha o boneco. API: `criar(tipo?)`, `posicaoDe(model)`, `contar()`, `escorregarPerto(pos,raio)`, `assustar(pos,raio)`, `correria(produto,seg)`, `excursao(n)`, `ladrao()`, `fila(caixa)->{cliente}`, `lista()`, `concluir(cliente, satisfacao)`, `devolverNoChao`.
**Caixas** (Clientes): minijogo autoritativo + autoatendimento.
**Carrinhos** (dono: Caos): física, turbo, carga, trombadas, `desgovernar(n)`; **Caos**: diretor de acontecimentos, `disparar(id)`, `soltarGalinha(pos)`, `ativos()`, medidor `Caos`.

## Estatísticas (nomes fixos)
caixasRepostas, cestas, itensVendidos, clientesAtendidos, pocasLimpas, itensRecolhidos, entregasGuardadas, pedidosFeitos, galinhas, ladroes, melancias, carrinhosDomados, consertos, trombadas, tombos, paesAssados, ajudas, combosCaixa.

## Remote `EstadoCaixa` (servidor → operador)
`nil` fecha. `{caixa, fase="bipar"|"codigo"|"troco"|"espera", itens={produtoId...}, indice, opcoes?={...}, total, pago?, combo, prazo?}`. Cliente responde `Caixa("bipar")`, `Caixa("produto", id)` (item sem código: 3 opções de nome), `Caixa("troco", indiceOpcao)`, `Caixa("sair")`. A resposta certa nunca vai ao cliente.

## Efeitos (`Efeito` nome,pos,dados) — nomes fixos
confete, compra, abrirLoja, cesta{dist}, poeira, batida{forca}, vidro, faisca, fumaca, agua, penas, dinheiro{valor}, coracao, raiva, bip, bipErro, gaveta, pancada, apagao{ligado}, telefone, buzina, melanciaBate, melanciaQuebra, ploc, alarme, porta, forno, som{nome}.
Quem emite não precisa checar se existe; o cliente ignora nomes desconhecidos.

## Direção de arte: "Encarte de Ofertas"
Folheto de supermercado de bairro brasileiro, que ganhou vida. Amarelo oferta `#FFD21F`, vermelho `#E4262C`, creme `#FFF6DC`, azul-noite `#22264B` (texto e contorno), verde feira `#2FA35A`. Splash estrela de preço, etiquetas inclinadas 2-4°, faixas serrilhadas, contorno grosso azul-noite. Fontes: LuckiestGuy (títulos), FredokaOne (números/botões), GothamBold/BuilderSans (texto corrido). Mundo: formas gordinhas, cantos arredondados, piso xadrez creme/amarelo-claro, gôndolas vermelhas, teto aberto o suficiente para a câmera. Mascote: galinha *Dona Oferta* de avental na fachada.

## Testes
`tools/testar.sh`: assa o mapa, `rojo build`, roda `tests/*.luau` em Lune. `tests/motor/` = simulador Roblox headless que carrega o `.rbxl` real e executa servidor e clientes.
