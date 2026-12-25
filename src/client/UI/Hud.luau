-- HUD do turno: placa pendurada com o relógio, receita como código de barras lido por um laser até as estrelas,
-- satisfação e caos discretos, acontecimento do momento, carteira, combo e comanda do pedido.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Produtos = require(RS.Shared.Produtos)
local Rede = require(RS.Shared.Rede)
local Kit = require(script.Parent.Kit)
local Desenhos = require(script.Parent.Desenhos)
local M = {}
local cor, quadro, texto, novo = Kit.cor, Kit.quadro, Kit.texto, Kit.novo
local eu = Players.LocalPlayer
local estado: Instance
local raiz: Frame
local BARRAS, CODIGO = 54, 340

type Bloco = { inst: GuiObject, escala: UIScale }
local blocos: { [string]: Bloco } = {}
-- Cada bloco tem desenho único e muda de lugar e tamanho conforme a tela.
local function bloco(nome: string, inst: GuiObject): Bloco
	local b = { inst = inst, escala = novo("UIScale", { Parent = inst }) }
	blocos[nome] = b
	return b
end
local function por(nome: string, ancora: Vector2, pos: UDim2, escala: number)
	local b = blocos[nome]
	b.inst.AnchorPoint, b.inst.Position, b.escala.Scale = ancora, pos, escala
end

-- ===== Placa do relógio =====
local horas: TextLabel, faixaModo: TextLabel, folhaRelogio: Frame, faixaCor: Frame, numeroTurno: TextLabel, maluquice: TextLabel
local cordas: { Frame } = {}
local function montarRelogio()
	local suporte, folha = Kit.papel({ Name = "Relogio", Size = UDim2.fromOffset(238, 100), Cor = cor.amarelo, Contorno = 5, Parent = raiz })
	folhaRelogio = folha
	bloco("relogio", suporte)
	faixaCor = quadro({ Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = cor.vermelho, Parent = folha }, { Kit.canto(2) })
	faixaModo = texto({ Estilo = "numero", TextSize = 18, TextColor3 = cor.branco, Size = UDim2.fromScale(1, 1), TextTruncate = Enum.TextTruncate.AtEnd, Parent = faixaCor })
	horas = texto({ Name = "Horas", Estilo = "titulo", TextSize = 68, Position = UDim2.fromOffset(0, 27), Size = UDim2.new(1, 0, 1, -27), Parent = folha })
	for i, x in { 0.24, 0.76 } do
		cordas[i] = quadro({ Name = "Corda", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(x, 0, 0, 0), Size = UDim2.fromOffset(5, 60), BackgroundColor3 = cor.noite, ZIndex = 0, Parent = suporte })
	end
	numeroTurno = Kit.etiqueta({ Name = "Numero", Cor = cor.creme, TextColor3 = cor.noite, TextSize = 17, Rotation = -5, AnchorPoint = Vector2.new(1, 0), Parent = raiz })
	bloco("turno", numeroTurno)
	maluquice = Kit.etiqueta({ Name = "Maluquice", Cor = cor.verde, Estilo = "titulo", TextSize = 21, Rotation = 4, Parent = raiz })
	bloco("maluquice", maluquice)
end

-- ===== Receita =====
local valorReceita: TextLabel, proxima: TextLabel, laser: Frame
local barras: { Frame }, comeco: { number } = {}, {}
local estrelas: { TextLabel } = {}
local acesas, lidas, metas = 0, 0, { 0, 0, 0 }
local function montarReceita()
	local suporte, folha = Kit.papel({ Name = "Receita", Size = UDim2.fromOffset(530, 66), Parent = raiz })
	bloco("receita", suporte)
	for _, x in { 0.36, 0.64 } do
		quadro({ Name = "Corrente", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(x, 0, 0, 0), Size = UDim2.fromOffset(5, 24), BackgroundColor3 = cor.noite, ZIndex = 0, Parent = suporte })
	end
	valorReceita = texto({ Name = "Valor", Estilo = "numero", TextSize = 32, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(12, 7), Size = UDim2.fromOffset(146, 34), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	proxima = texto({ Name = "Proxima", TextSize = 14, TextColor3 = cor.anil, Position = UDim2.fromOffset(13, 40), Size = UDim2.fromOffset(146, 18), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	local leitor = quadro({ Name = "Codigo", Position = UDim2.fromOffset(166, 24), Size = UDim2.fromOffset(CODIGO, 32), Parent = folha })
	barras, comeco = Kit.codigo(leitor, CODIGO, BARRAS, 7, cor.palha)
	laser = quadro({ Name = "Laser", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(0, 4, 1, 12), BackgroundColor3 = cor.vermelho, ZIndex = 3, Parent = leitor }, {
		quadro({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 10, 1, 0), BackgroundColor3 = cor.vermelho, BackgroundTransparency = 0.7, ZIndex = 0 }),
	})
	for i = 1, 3 do
		estrelas[i] = texto({ Name = "Estrela" .. i, Text = "★", TextSize = 40, TextColor3 = cor.branco, Borda = cor.noite, Grossa = 0.1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(166 + CODIGO * i / 3, 8), Size = UDim2.fromOffset(44, 44), ZIndex = 6, Parent = suporte }, { novo("UIScale", {}) })
	end
end
local function pintarReceita()
	local receita = estado:GetAttribute("Receita") or 0
	valorReceita.Text = "R$ " .. Kit.milhar(receita)
	local total = math.max(metas[3], 1)
	local f = math.clamp(receita / total, 0, 1)
	Kit.anima(laser, 0.35, { Position = UDim2.fromScale(f, 0.5) })
	local lido = 0
	for i, b in barras do
		if comeco[i] < f then
			lido = i
		end
		if (i <= lidas) ~= (comeco[i] < f) then
			b.BackgroundColor3 = if comeco[i] < f then cor.noite else cor.palha
		end
	end
	lidas = lido
	local n = 0
	for i, meta in metas do
		if meta > 0 and receita >= meta then
			n = i
		end
	end
	for i, e in estrelas do
		e.TextColor3 = if i <= n then cor.amarelo else cor.branco
	end
	proxima.Text = if n < 3 then `★ em R$ {Kit.milhar(metas[n + 1])}` else "ESTOUROU A META!"
	if n > acesas then
		local e = (estrelas[n] :: any).UIScale
		e.Scale = 2.4
		Kit.anima(e, 0.5, { Scale = 1 }, Enum.EasingStyle.Bounce)
		Kit.som("estrela")
	end
	acesas = n
end
local function pintarMetas()
	for i = 1, 3 do
		metas[i] = estado:GetAttribute("Meta" .. i) or 0
		if metas[3] == 0 then
			break
		end
	end
	local total = math.max(estado:GetAttribute("Meta3") or 0, 1)
	for i, e in estrelas do
		e.Position = UDim2.fromOffset(166 + CODIGO * math.clamp((estado:GetAttribute("Meta" .. i) or 0) / total, 0.1, 1), 8)
		metas[i] = estado:GetAttribute("Meta" .. i) or 0
	end
	acesas = 3 -- redesenha sem comemorar
	pintarReceita()
end

-- ===== Satisfação e caos =====
local caraHumor: TextLabel, medirHumor, medirCaos
local HUMOR = { { 75, "😀", cor.verde }, { 55, "🙂", cor.verde }, { 35, "😐", cor.ouro }, { 15, "😠", cor.vermelho }, { -1, "🤬", cor.vermelho } }
local function medidor(nome: string, icone: string, legenda: string): (TextLabel, any)
	local suporte, folha = Kit.papel({ Name = nome, Size = UDim2.fromOffset(182, 38), Contorno = 3, Sombra = 0, Parent = raiz })
	bloco(string.lower(nome), suporte)
	quadro({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(4, 14), BackgroundColor3 = cor.noite, ZIndex = 0, Parent = suporte })
	local cara = texto({ Text = icone, TextSize = 25, Position = UDim2.fromOffset(5, 0), Size = UDim2.new(0, 32, 1, 0), Parent = folha })
	texto({ Text = legenda, TextSize = 13, Position = UDim2.fromOffset(42, 4), Size = UDim2.new(1, -48, 0, 14), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	local _, definir = Kit.barra({ Position = UDim2.fromOffset(42, 19), Size = UDim2.new(1, -50, 0, 13), Parent = folha })
	return cara, definir
end
local function pintarHumor()
	local r = estado:GetAttribute("Reputacao") or 100
	for _, h in HUMOR do
		if r >= h[1] then
			caraHumor.Text = h[2] :: string
			medirHumor(r / 100, h[3])
			break
		end
	end
	local c = estado:GetAttribute("Caos") or 0
	medirCaos(c / 100, if c >= 70 then cor.vermelho elseif c >= 35 then cor.ouro else cor.anil)
end

-- ===== Acontecimento e promoção =====
local evento: TextLabel, promo: TextLabel
local function pintarEvento()
	local turno = estado:GetAttribute("Fase") == "Turno"
	local e, p = estado:GetAttribute("Evento") or "", estado:GetAttribute("Promo") or ""
	if turno and e ~= "" and evento.Text ~= e then
		local escala = (evento :: any).UIScale
		escala.Scale = 1.5
		Kit.anima(escala, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	evento.Text = string.upper(e)
	evento.Visible = turno and e ~= ""
	local produto = Produtos.porId[p]
	promo.Text = "PROMOÇÃO: " .. string.upper(if produto then produto.nome else p)
	promo.Visible = turno and p ~= ""
end
local function montarEvento()
	local pilha = quadro({ Name = "Acontecimento", Size = UDim2.fromOffset(640, 90), Parent = raiz }, {
		novo("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }),
	})
	bloco("evento", pilha)
	evento = Kit.etiqueta({ Name = "Evento", Cor = cor.noite, TextColor3 = cor.amarelo, Contorno = 4, Estilo = "titulo", TextSize = 25, Rotation = -1.5, MargemX = 18, LayoutOrder = 1, Visible = false, Parent = pilha });
	(evento:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = cor.amarelo
	novo("UIScale", { Parent = evento })
	promo = Kit.etiqueta({ Name = "Promo", TextSize = 20, Rotation = 1.5, LayoutOrder = 2, Visible = false, Parent = pilha })
end

-- ===== Carteira =====
local moedas: TextLabel, ganho: TextLabel, cargo: TextLabel, botaoLoja: Kit.Botao
local saldo: number?, somando, vezGanho = nil, 0, 0
local folhaCarteira: Frame, rosto: Frame, dadosCracha: { GuiObject } = {}, nil, {}
local function montarCarteira(abrirLoja: () -> ())
	local grupo = quadro({ Name = "Carteira", Size = UDim2.fromOffset(400, 96), Parent = raiz })
	bloco("carteira", grupo)
	local suporte, folha = Kit.papel({ Name = "Cracha", Size = UDim2.fromOffset(284, 92), Rotation = -1.5, Parent = grupo })
	folhaCarteira = suporte
	quadro({ Name = "Furo", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(44, 8), BackgroundColor3 = cor.noite, Parent = folha }, { Kit.canto(4) })
	rosto = Desenhos.rosto(eu.UserId, 62)
	rosto.Position = UDim2.fromOffset(10, 20)
	rosto.Parent = folha
	local nome = texto({ Estilo = "forte", TextSize = 16, Text = eu.DisplayName, Position = UDim2.fromOffset(82, 18), Size = UDim2.new(1, -90, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = folha })
	cargo = texto({ TextSize = 13, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(82, 36), Size = UDim2.new(1, -90, 0, 15), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = folha })
	moedas = texto({ Name = "Moedas", Estilo = "numero", TextSize = 34, Text = "R$ ...", Position = UDim2.fromOffset(82, 51), Size = UDim2.new(1, -90, 0, 36), TextXAlignment = Enum.TextXAlignment.Left, Parent = folha })
	dadosCracha = { nome, cargo, rosto }
	ganho = texto({ Name = "Ganho", Estilo = "titulo", TextSize = 34, TextColor3 = cor.amarelo, Borda = cor.noite, TextTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.55, 0, 0, -2), Size = UDim2.fromOffset(200, 44), Parent = grupo });
	(ganho:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 1
	botaoLoja = Kit.botao({ nome = "Loja", texto = "LOJA", cor = cor.vermelho, letra = 24, tamanho = UDim2.fromOffset(96, 88), posicao = UDim2.fromOffset(300, 2), pai = grupo, som = "abrir", ao = abrirLoja })
	botaoLoja.inst.Selectable = false -- no controle a loja abre pelo direcional; não rouba o foco do jogo
	botaoLoja.rotulo.Position = UDim2.fromOffset(4, 46)
	botaoLoja.rotulo.Size = UDim2.new(1, -8, 0, 30)
	texto({ Name = "Sacola", Text = "🛍️", TextSize = 38, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 44), ZIndex = 3, Parent = botaoLoja.face })
	Kit.tecla({ Tecla = "M", Botao = Enum.KeyCode.DPadUp, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -2, 0, 2), ZIndex = 5, Parent = botaoLoja.inst })
end
function M.perfil(p: any)
	local novoSaldo = p.moedas or 0
	moedas.Text = "R$ " .. Kit.milhar(novoSaldo)
	cargo.Text = p.titulo or ""
	saldo = novoSaldo
end
local function ganhou(valor: any)
	if type(valor) ~= "number" then
		return
	end
	-- Ganhos em sequência somam no mesmo letreiro.
	somando += valor
	vezGanho += 1
	local vez = vezGanho
	ganho.Text = "+" .. Kit.milhar(somando)
	local borda = ganho:FindFirstChildOfClass("UIStroke") :: UIStroke
	ganho.TextTransparency, borda.Transparency = 0, 0
	ganho.Position = UDim2.new(0.55, 0, 0, 14)
	Kit.anima(ganho, 0.25, { Position = UDim2.new(0.55, 0, 0, -2) }, Enum.EasingStyle.Back)
	if saldo then
		moedas.Text = "R$ " .. Kit.milhar(saldo + somando)
	end
	task.delay(1.2, function()
		if vez == vezGanho then
			somando = 0
			Kit.anima(ganho, 0.3, { TextTransparency = 1 })
			Kit.anima(borda, 0.3, { Transparency = 1 })
		end
	end)
end

-- ===== Combo =====
local combo: Frame, numeroCombo: TextLabel, medirCombo, ultimoCombo = nil :: any, nil :: any, nil :: any, 0
local function montarCombo()
	combo = quadro({ Name = "Combo", Size = UDim2.fromOffset(120, 132), Visible = false, Parent = raiz })
	bloco("combo", combo)
	local s = Kit.splash({ Name = "Estrela", Tam = 116, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Parent = combo })
	novo("UIScale", { Parent = s })
	texto({ Text = "COMBO", Estilo = "numero", TextSize = 16, TextColor3 = cor.branco, Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 18), ZIndex = 5, Parent = s })
	numeroCombo = texto({ Estilo = "titulo", TextSize = 50, TextColor3 = cor.amarelo, Borda = cor.noite, Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 50), ZIndex = 5, Parent = s })
	local _, definir = Kit.barra({ Name = "Tempo", Cor = cor.amarelo, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(100, 15), ZIndex = 6, Parent = combo })
	medirCombo = definir
end

-- ===== Comanda do pedido =====
local comanda: Frame, folhaComanda: Frame, tituloComanda: TextLabel, prazoComanda: TextLabel, listaComanda: Frame
local fimPedido, assinatura = 0, ""
local function montarComanda()
	comanda, folhaComanda = Kit.papel({ Name = "Comanda", Size = UDim2.fromOffset(238, 124), Visible = false, Parent = raiz })
	bloco("comanda", comanda)
	Kit.picote(comanda, "baixo", 238, cor.creme, 4, 17)
	Kit.fita(comanda, UDim2.new(0.5, 0, 0, 0), -3)
	tituloComanda = texto({ Estilo = "titulo", TextSize = 24, TextColor3 = cor.vermelho, Position = UDim2.fromOffset(12, 11), Size = UDim2.fromOffset(150, 28), TextXAlignment = Enum.TextXAlignment.Left, Parent = folhaComanda })
	prazoComanda = texto({ Estilo = "numero", TextSize = 24, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 14), Size = UDim2.fromOffset(70, 26), TextXAlignment = Enum.TextXAlignment.Right, Parent = folhaComanda })
	quadro({ Position = UDim2.fromOffset(12, 45), Size = UDim2.new(1, -24, 0, 3), BackgroundColor3 = cor.palha, Parent = folhaComanda })
	listaComanda = quadro({ Name = "Itens", Position = UDim2.fromOffset(10, 56), Size = UDim2.new(1, -20, 0, 56), Parent = folhaComanda }, {
		novo("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }),
	})
end
function M.pedido(p: any)
	if type(p) ~= "table" or type(p.itens) ~= "table" then
		assinatura = ""
		comanda.Visible = false
		return
	end
	fimPedido = tonumber(p.fim) or 0
	local partes = { tostring(p.absurdo) }
	for _, it in p.itens do
		table.insert(partes, `{it.produto}{it.feito}`)
	end
	local nova = table.concat(partes, ",")
	if nova == assinatura then
		return
	end
	if assinatura == "" then
		local e = blocos.comanda.escala
		local alvo = e.Scale
		e.Scale = alvo * 0.6
		Kit.anima(e, 0.3, { Scale = alvo }, Enum.EasingStyle.Back)
	end
	assinatura = nova
	tituloComanda.Text = if p.absurdo then "ABSURDO!" else "PEDIDO"
	folhaComanda.BackgroundColor3 = if p.absurdo then cor.amarelo else cor.creme
	for _, d in comanda:GetChildren() do
		if d.Name == "Dente" and (d :: Frame).ZIndex == 3 then
			(d :: Frame).BackgroundColor3 = folhaComanda.BackgroundColor3
		end
	end
	for _, f in listaComanda:GetChildren() do
		if f:IsA("GuiObject") then
			f:Destroy()
		end
	end
	for i, it in p.itens do
		local cela = Desenhos.produto(it.produto, 50)
		cela.LayoutOrder = i
		cela.Parent = listaComanda
		if it.feito then
			Desenhos.visto(cela)
		end
	end
	comanda.Visible = true
end

-- ===== Disposição por tela =====
local function dispor()
	local t = Kit.tela
	local V = Vector2.new
	if t.compacto then
		-- Celular: relógio e receita moram no vão da barra do Roblox; os cantos de baixo ficam para os polegares.
		local x = t.livreA + 6
		local s = math.clamp((t.livreB - x - 150 - 180) / 530, 0.34, 0.56)
		por("relogio", V(0, 0), UDim2.fromOffset(x, 5), 0.6)
		por("receita", V(0, 0), UDim2.fromOffset(x + 156, 13), s)
		por("satisfacao", V(0, 0), UDim2.fromOffset(x + 156, 20 + 66 * s), 0.62)
		por("caos", V(0, 0), UDim2.fromOffset(x + 156 + 182 * 0.62 + 8, 20 + 66 * s), 0.62)
		por("maluquice", V(0, 0), UDim2.fromOffset(x + 4, 72), 0.66)
		por("evento", V(0.5, 0), UDim2.new(0.5, 0, 0, 82), 0.72)
		por("carteira", V(1, 0), UDim2.new(1, -6, 0, 4), 0.56)
		por("combo", V(0, 0), UDim2.fromOffset(12, t.topo + 96), 0.6)
		por("comanda", V(0, 0), UDim2.fromOffset(10, t.topo + 8), 0.62)
	else
		por("relogio", V(0.5, 0), UDim2.new(0.5, 0, 0, 14), 1)
		por("receita", V(0.5, 0), UDim2.new(0.5, 0, 0, 134), 1)
		por("satisfacao", V(0, 0), UDim2.new(0.5, -240, 0, 214), 1)
		por("caos", V(1, 0), UDim2.new(0.5, 240, 0, 214), 1)
		por("turno", V(1, 0), UDim2.new(0.5, -132, 0, 44), 1)
		por("maluquice", V(0, 0), UDim2.new(0.5, 134, 0, 42), 1)
		por("evento", V(0.5, 0), UDim2.new(0.5, 0, 0, 264), 1)
		-- No tablet o polegar ocupa o canto: a carteira vai para o meio da borda de baixo.
		if t.toque then
			por("carteira", V(0.5, 1), UDim2.new(0.5, 0, 1, -14), 1)
			por("combo", V(0, 1), UDim2.new(0.5, 214, 1, -12), 0.9)
		else
			por("carteira", V(0, 1), UDim2.new(0, 20, 1, -16), 1)
			por("combo", V(0, 1), UDim2.new(0, 30, 1, -146), 1)
		end
		por("comanda", V(0, 0.5), UDim2.new(0, 22, 0.5, 20), 1)
	end
	for _, c in cordas do
		c.Visible = not t.compacto
	end
	-- No celular o crachá encolhe para só o dinheiro.
	for _, d in dadosCracha do
		d.Visible = not t.compacto
	end
	folhaCarteira.Size = if t.compacto then UDim2.fromOffset(196, 62) else UDim2.fromOffset(284, 92)
	folhaCarteira.Position = if t.compacto then UDim2.fromOffset(90, 4) else UDim2.new()
	moedas.Position = if t.compacto then UDim2.fromOffset(8, 16) else UDim2.fromOffset(82, 51)
	moedas.Size = UDim2.new(1, if t.compacto then -16 else -90, 0, 36)
	moedas.TextXAlignment = if t.compacto then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
end

-- ===== Fases =====
local function pintarFase()
	local fase = estado:GetAttribute("Fase")
	local turno = fase == "Turno"
	local modo = Config.MODOS[estado:GetAttribute("Modo")]
	faixaModo.Text = string.upper(if turno and modo then modo.nome elseif fase == "Resultado" then "Fechando o caixa" else "Abre em")
	numeroTurno.Text = `TURNO {estado:GetAttribute("Turno")} · NÍVEL {estado:GetAttribute("Nivel")}`
	numeroTurno.Visible = turno and not Kit.tela.compacto
	maluquice.Text = string.upper(estado:GetAttribute("ModNome") or "")
	maluquice.Visible = turno and estado:GetAttribute("Modificador") ~= "nenhum" and maluquice.Text ~= ""
	for _, nome in { "receita", "satisfacao", "caos" } do
		blocos[nome].inst.Visible = turno
	end
	if not turno then
		M.pedido(nil)
		combo.Visible = false
	end
	pintarEvento()
end
local ultimoSegundo, mostrado = -1, ""
-- Chamado a 10 Hz pela Interface.
function M.tique(agora: number)
	local falta = math.max(0, (estado:GetAttribute("FimEm") or 0) - agora)
	local turno = estado:GetAttribute("Fase") == "Turno"
	local s = if turno and falta < 10 then string.gsub(string.format("%.1f", falta), "%.", ",") else Kit.relogio(falta)
	if s ~= mostrado then
		mostrado = s
		horas.Text = s
	end
	local seg = math.ceil(falta)
	if seg ~= ultimoSegundo then
		ultimoSegundo = seg
		local aperto = turno and falta <= 30
		folhaRelogio.BackgroundColor3 = if aperto and seg % 2 == 0 then cor.vermelho else cor.amarelo
		faixaCor.BackgroundColor3 = if aperto and seg % 2 == 0 then cor.noite else cor.vermelho
		horas.TextColor3 = if aperto and seg % 2 == 0 then cor.branco else cor.noite
		if (turno and seg <= 10 or estado:GetAttribute("Fase") == "Intervalo" and seg <= 3) and seg > 0 then
			Kit.som("contagem")
		end
	end
	local n, ate = eu:GetAttribute("Combo") or 0, eu:GetAttribute("ComboAte") or 0
	local vivo = turno and n >= 2 and ate > agora
	combo.Visible = vivo
	if vivo then
		medirCombo((ate - agora) / 7)
		if n ~= ultimoCombo then
			numeroCombo.Text = "x" .. n
			local estrela = combo:FindFirstChild("Estrela") :: any
			Kit.pintarSplash(estrela, if n >= 15 then cor.noite elseif n >= 8 then cor.vermelho else cor.verde)
			estrela.UIScale.Scale = 1.3
			estrela.Rotation = if n % 2 == 0 then 8 else -8
			Kit.anima(estrela.UIScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end
	ultimoCombo = if vivo then n else 0
	if comanda.Visible then
		local resta = math.max(0, fimPedido - agora)
		prazoComanda.Text = Kit.relogio(resta)
		prazoComanda.TextColor3 = if resta < 15 then cor.vermelho else cor.noite
	end
end
-- Some com tudo menos o relógio e a receita (loja, caixa e resultado por cima).
function M.discreto(sim: boolean)
	for _, nome in { "carteira", "combo", "comanda" } do
		local b = blocos[nome]
		if nome == "carteira" then
			b.inst.Visible = not sim
		elseif sim then
			b.inst.Visible = false
		elseif nome == "comanda" then
			b.inst.Visible = assinatura ~= ""
		end
	end
end
function M.montar(abrirLoja: () -> ())
	estado = RS:WaitForChild("Estado")
	raiz = Kit.palco("MercadoHud", 2)
	montarReceita()
	caraHumor, medirHumor = medidor("Satisfacao", "😀", "SATISFAÇÃO")
	_, medirCaos = medidor("Caos", "🌪️", "CAOS")
	montarRelogio()
	montarEvento()
	montarCombo()
	montarComanda()
	montarCarteira(abrirLoja)
	for _, a in { "Meta1", "Meta2", "Meta3" } do
		estado:GetAttributeChangedSignal(a):Connect(pintarMetas)
	end
	estado:GetAttributeChangedSignal("Receita"):Connect(pintarReceita)
	estado:GetAttributeChangedSignal("Reputacao"):Connect(pintarHumor)
	estado:GetAttributeChangedSignal("Caos"):Connect(pintarHumor)
	for _, a in { "Evento", "Promo" } do
		estado:GetAttributeChangedSignal(a):Connect(pintarEvento)
	end
	for _, a in { "Fase", "Modo", "ModNome", "Nivel", "Turno" } do
		estado:GetAttributeChangedSignal(a):Connect(pintarFase)
	end
	Rede.remoto("Ganho").OnClientEvent:Connect(ganhou)
	Kit.aoMudar:Connect(function()
		dispor()
		pintarFase()
	end)
	dispor()
	pintarMetas()
	pintarHumor()
	pintarFase()
end
return M
