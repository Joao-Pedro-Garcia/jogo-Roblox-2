-- Peças do "Encarte de Ofertas": cores, letras, papel, etiqueta, splash de preço, carimbo, botão. Toda tela sai daqui.
-- Medidas em pixels de projeto: cada palco tem um UIScale que acompanha a resolução (ver `medir`).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Sinal = require(RS.Shared.Sinal)
local C = require(script.Parent.Parent.Contexto)
local Kit = {}

local rgb = Color3.fromRGB
local cor = {
	amarelo = rgb(255, 210, 31),
	ouro = rgb(240, 166, 0),
	vermelho = rgb(228, 38, 44),
	vinho = rgb(158, 16, 30),
	creme = rgb(255, 246, 220),
	palha = rgb(231, 215, 170),
	noite = rgb(34, 38, 75),
	anil = rgb(84, 92, 150),
	verde = rgb(47, 163, 90),
	mata = rgb(22, 106, 56),
	branco = rgb(255, 255, 255),
}
Kit.cor = cor
local FONTE = {
	titulo = Enum.Font.LuckiestGuy,
	numero = Enum.Font.FredokaOne,
	forte = Enum.Font.GothamBlack,
	corpo = Enum.Font.GothamBold,
	miudo = Enum.Font.GothamMedium,
}
-- Cara de cada modo, usada no voto e na abertura.
Kit.modo = {
	normal = { cor = cor.verde, icone = "🛒" },
	lotado = { cor = cor.amarelo, icone = "💸" },
	relogio = { cor = cor.noite, icone = "⏰" },
	apocalipse = { cor = cor.vermelho, icone = "🌪️" },
}

-- ===== Tela =====
local eu = Players.LocalPlayer
-- w/h = área segura em pixels de projeto; topo = altura da barra do Roblox; livre = trecho desocupado dela.
Kit.tela = { escala = 1, w = 1400, h = 788, topo = 58, livreA = 0, livreB = 1400, compacto = false, toque = false, controle = false }
Kit.aoMudar = Sinal.novo() -- a tela girou, mudou de tamanho ou o jogador trocou de teclado para controle
Kit.reduzido = false
local palcos: { [Frame]: UIScale } = {}

function Kit.novo(classe: string, props: { [string]: any }, filhos: { Instance }?): any
	local i = Instance.new(classe) :: any
	if i:IsA("GuiObject") then
		i.BorderSizePixel = 0
		i.BackgroundTransparency = if props.BackgroundColor3 then 0 else 1
	end
	for k, v in props do
		if k ~= "Parent" then
			i[k] = v
		end
	end
	for _, f in filhos or {} do
		f.Parent = i
	end
	i.Parent = props.Parent
	return i
end
local novo = Kit.novo
function Kit.quadro(props: { [string]: any }, filhos: { Instance }?): Frame
	return novo("Frame", props, filhos)
end
local quadro = Kit.quadro
local function aplicarEscala(raiz: Frame, e: UIScale)
	e.Scale = Kit.tela.escala
	raiz.Size = UDim2.fromScale(1 / Kit.tela.escala, 1 / Kit.tela.escala)
end
-- ScreenGui na área segura, já com a escala da resolução. Devolve a raiz e a ScreenGui.
function Kit.palco(nome: string, ordem: number): (Frame, ScreenGui)
	local gui = novo("ScreenGui", {
		Name = nome,
		DisplayOrder = ordem,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		Parent = eu:WaitForChild("PlayerGui"),
	})
	local e = novo("UIScale", {})
	local raiz = quadro({ Name = "Raiz", Parent = gui }, { e })
	aplicarEscala(raiz, e)
	palcos[raiz] = e
	return raiz, gui
end
-- Escolhe entre os dois desenhos (amplo: 1400x788; compacto: celular, 700x360) e avisa quem precisa se arrumar.
function Kit.medir(area: Vector2)
	if area.X < 1 or area.Y < 1 then
		return
	end
	local t = Kit.tela
	local s = math.min(area.X / 1400, area.Y / 788)
	t.compacto = s < 0.62
	t.escala = if t.compacto then math.clamp(math.min(area.X / 700, area.Y / 360), 0.7, 1.6) else math.min(s, 3)
	t.w, t.h = area.X / t.escala, area.Y / t.escala
	local barra = GuiService.TopbarInset
	t.topo = math.max(barra.Height, 36) / t.escala
	t.livreA = barra.Min.X / t.escala
	t.livreB = if barra.Max.X > barra.Min.X then math.min(barra.Max.X / t.escala, t.w) else t.w
	local entrada = UserInputService.PreferredInput
	t.toque = entrada == Enum.PreferredInput.Touch
	t.controle = entrada == Enum.PreferredInput.Gamepad
	for raiz, e in palcos do
		aplicarEscala(raiz, e)
	end
	Kit.aoMudar:Fire()
end

-- ===== Movimento e som =====
-- Com movimento reduzido tudo pula direto para o estado final.
function Kit.anima(i: Instance, tempo: number, props: { [string]: any }, estilo: Enum.EasingStyle?, direcao: Enum.EasingDirection?): Tween?
	if Kit.reduzido then
		for k, v in props do
			(i :: any)[k] = v
		end
		return nil
	end
	local t = TweenService:Create(i, TweenInfo.new(tempo, estilo or Enum.EasingStyle.Quad, direcao or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end
-- Vai e volta sem parar até ser cancelado (ou até o objeto ser destruído).
function Kit.pulsar(i: Instance, tempo: number, props: { [string]: any }): Tween?
	if Kit.reduzido then
		return nil
	end
	local t = TweenService:Create(i, TweenInfo.new(tempo, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), props)
	t:Play()
	return t
end
function Kit.som(nome: string, volume: number?, tom: number?)
	if C.Audio then
		C.Audio.tocar(nome, nil, { volume = volume, pitch = tom })
	end
end

-- ===== Texto =====
function Kit.milhar(n: number): string
	local s = string.reverse(tostring(math.floor(n + 0.5)))
	return (string.gsub(string.reverse(string.gsub(s, "(%d%d%d)", "%1.")), "^%.", ""))
end
function Kit.relogio(seg: number): string
	seg = math.max(0, math.ceil(seg))
	return string.format("%d:%02d", seg // 60, seg % 60)
end
function Kit.canto(raio: number): UICorner
	return novo("UICorner", { CornerRadius = UDim.new(0, raio) })
end
function Kit.margem(x: number, y: number): UIPadding
	return novo("UIPadding", { PaddingLeft = UDim.new(0, x), PaddingRight = UDim.new(0, x), PaddingTop = UDim.new(0, y), PaddingBottom = UDim.new(0, y) })
end
-- Contorno da caixa (não da letra).
function Kit.contorno(espessura: number, c: Color3?): UIStroke
	return novo("UIStroke", { Color = c or cor.noite, Thickness = espessura, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Miter })
end
-- A LuckiestGuy desenha as maiúsculas coladas no topo da linha; esta folga centraliza de verdade.
local SOBE = 0.29
-- Estilo: titulo | numero | forte | corpo | miudo. Borda: cor do contorno da letra. Classe: TextLabel (padrão) ou TextButton.
function Kit.texto(p: { [string]: any }, filhos: { Instance }?): any
	local estilo, borda, grossa, classe = p.Estilo or "corpo", p.Borda, p.Grossa, p.Classe or "TextLabel"
	p.Estilo, p.Borda, p.Grossa, p.Classe = nil, nil, nil, nil
	p.Font = FONTE[estilo]
	p.TextSize = p.TextSize or 18
	p.TextColor3 = p.TextColor3 or cor.noite
	p.Text = p.Text or ""
	local t = novo(classe, p, filhos)
	if estilo == "titulo" and t.TextYAlignment == Enum.TextYAlignment.Center and not t:FindFirstChildOfClass("UIPadding") then
		novo("UIPadding", { PaddingTop = UDim.new(0, math.floor(t.TextSize * SOBE)), Parent = t })
	end
	if borda then
		-- proporcional à letra: continua certa em qualquer escala
		novo("UIStroke", { Color = borda, Thickness = grossa or 0.09, StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize, Parent = t })
	end
	return t
end
local texto = Kit.texto

-- ===== Papelaria =====
-- Folha recortada: contorno grosso e sombra chapada de impressão. Mova o suporte, escreva na folha.
function Kit.papel(p: { [string]: any }): (Frame, Frame)
	local fundo, borda, sombra, raio = p.Cor or cor.creme, p.Contorno or 4, p.Sombra or 6, p.Canto or 4
	p.Cor, p.Contorno, p.Sombra, p.Canto = nil, nil, nil, nil
	local suporte = quadro(p)
	if sombra > 0 then
		quadro({
			Name = "Sombra",
			Size = UDim2.new(1, borda * 2, 1, borda * 2),
			Position = UDim2.fromOffset(sombra - borda, sombra - borda),
			BackgroundColor3 = cor.noite,
			BackgroundTransparency = 0.55,
			Parent = suporte,
		}, { Kit.canto(raio + 2) })
	end
	local folha = quadro({ Name = "Folha", Size = UDim2.fromScale(1, 1), BackgroundColor3 = fundo, ZIndex = 2, Parent = suporte }, { Kit.canto(raio) })
	if borda > 0 then
		Kit.contorno(borda).Parent = folha
	end
	return suporte, folha
end
-- Borda picotada: dentes são quadradinhos girados 45°, metade para fora do lado escolhido. `comp` = comprimento do lado.
function Kit.picote(suporte: Frame, lado: string, comp: number, c: Color3, borda: number?, dente: number?)
	local n = math.max(2, math.floor(comp / (dente or 18) + 0.5))
	local b = borda or 4
	local q = comp / n * 0.7071
	for i = 1, n do
		local f = (i - 0.5) / n
		local pos = if lado == "baixo" then UDim2.fromScale(f, 1) elseif lado == "cima" then UDim2.fromScale(f, 0) elseif lado == "direita" then UDim2.fromScale(1, f) else UDim2.fromScale(0, f)
		for camada = 1, if b > 0 then 2 else 1 do
			local lado2 = if camada == 1 then q else q + b * 1.6
			quadro({
				Name = "Dente",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = pos,
				Size = UDim2.fromOffset(lado2, lado2),
				Rotation = 45,
				BackgroundColor3 = if camada == 1 then c else cor.noite,
				ZIndex = if camada == 1 then 3 else 1,
				Parent = suporte,
			}, { Kit.canto(1) })
		end
	end
end
-- Código de barras. Devolve as barras (Frames) e onde cada uma começa (0..1).
function Kit.codigo(pai: Instance, larg: number, n: number, semente: number, c: Color3?): ({ Frame }, { number })
	local rng, larguras, soma = Random.new(semente), {}, 0
	for i = 1, n * 2 do
		larguras[i] = rng:NextInteger(2, if i % 2 == 1 then 5 else 4)
		soma += larguras[i]
	end
	local barras, comeco, x = {}, {}, 0
	for i = 1, n * 2, 2 do
		table.insert(comeco, x / soma)
		table.insert(barras, quadro({ Name = "Barra", Position = UDim2.fromOffset(x / soma * larg, 0), Size = UDim2.new(0, larguras[i] / soma * larg, 1, 0), BackgroundColor3 = c or cor.noite, Parent = pai }))
		x += larguras[i] + larguras[i + 1]
	end
	return barras, comeco
end
-- Etiqueta que abraça o próprio texto. Aceita tudo de Kit.texto, mais Cor (fundo), Contorno, MargemX e MargemY.
function Kit.etiqueta(p: { [string]: any }): any
	local fundo, borda, mx, my, raio = p.Cor or cor.vermelho, p.Contorno or 3, p.MargemX or 12, p.MargemY or 5, p.Canto or 3
	p.Cor, p.Contorno, p.MargemX, p.MargemY, p.Canto = nil, nil, nil, nil, nil
	p.TextColor3 = p.TextColor3 or cor.branco
	p.BackgroundColor3 = fundo
	p.AutomaticSize = p.AutomaticSize or Enum.AutomaticSize.XY
	p.TextSize = p.TextSize or 20
	p.Estilo = p.Estilo or "numero"
	local m = Kit.margem(mx, my)
	if p.Estilo == "titulo" then
		m.PaddingTop = UDim.new(0, my + math.floor(p.TextSize * SOBE))
	end
	local t = texto(p, { m, Kit.canto(raio) })
	if borda > 0 then
		Kit.contorno(borda).Parent = t
	end
	return t
end
-- Splash de preço: estrela de pontas feita com quadrados girados. Ponha o texto por cima (ZIndex 5).
function Kit.splash(p: { [string]: any }): Frame
	local c, tam, n, borda = p.Cor or cor.vermelho, p.Tam or 100, p.Quadrados or 4, p.Contorno or 4
	p.Cor, p.Tam, p.Quadrados, p.Contorno = nil, nil, nil, nil
	p.Size = UDim2.fromOffset(tam, tam)
	local base = quadro(p)
	local lado = tam * 0.7071
	for camada = 1, 2 do
		local q = if camada == 1 then lado else lado - borda * 2
		for i = 0, n - 1 do
			quadro({
				Name = if camada == 1 then "Borda" else "Ponta",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(q, q),
				Rotation = i * 90 / n + 7,
				BackgroundColor3 = if camada == 1 then cor.noite else c,
				ZIndex = camada,
				Parent = base,
			}, { Kit.canto(2) })
		end
	end
	return base
end
function Kit.pintarSplash(s: Frame, c: Color3)
	for _, f in s:GetChildren() do
		if f.Name == "Ponta" then
			(f :: Frame).BackgroundColor3 = c
		end
	end
end
-- Carimbo de borracha: só contorno e letra, torto.
function Kit.carimbo(p: { [string]: any }): any
	local tinta = p.Cor or cor.vermelho
	p.Cor = nil
	p.TextColor3 = tinta
	p.Estilo = "titulo"
	p.TextSize = p.TextSize or 24
	p.AutomaticSize = Enum.AutomaticSize.XY
	p.Rotation = p.Rotation or -8
	local m = Kit.margem(10, 4)
	m.PaddingTop = UDim.new(0, 4 + math.floor(p.TextSize * SOBE))
	return texto(p, { m, Kit.canto(6), Kit.contorno(3, tinta) })
end
-- Raios de encarte girando do centro. O pai precisa recortar (ClipsDescendants) e não pode estar girado.
function Kit.raios(pai: GuiObject, c: Color3, transp: number, n: number?): Frame
	local centro = quadro({ Name = "Raios", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), Parent = pai })
	local q = n or 6
	for i = 0, q - 1 do
		quadro({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(2600, 34),
			Rotation = i * 180 / q + 9,
			BackgroundColor3 = c,
			BackgroundTransparency = transp,
			Parent = centro,
		}, { Kit.canto(1) })
	end
	return centro
end
-- Pedaço de fita crepe segurando a folha.
function Kit.fita(pai: Instance, pos: UDim2, giro: number, larg: number?): Frame
	return quadro({ Name = "Fita", AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromOffset(larg or 74, 22), Rotation = giro, BackgroundColor3 = cor.branco, BackgroundTransparency = 0.35, ZIndex = 6, Parent = pai }, { Kit.canto(1) })
end
-- Barra simples. Devolve a moldura e definir(0..1, cor?).
function Kit.barra(p: { [string]: any }): (Frame, (number, Color3?) -> ())
	local c = p.Cor or cor.verde
	p.Cor = nil
	p.BackgroundColor3 = p.BackgroundColor3 or cor.noite
	local moldura = quadro(p, { Kit.canto(3), Kit.margem(3, 3) })
	local cheio = quadro({ Name = "Cheio", Size = UDim2.fromScale(0, 1), BackgroundColor3 = c, Parent = moldura }, { Kit.canto(2) })
	local ultimo = -1
	return moldura, function(f: number, nova: Color3?)
		f = math.clamp(f, 0, 1)
		if nova then
			cheio.BackgroundColor3 = nova
		end
		if math.abs(f - ultimo) > 0.004 then
			ultimo = f
			Kit.anima(cheio, 0.2, { Size = UDim2.fromScale(f, 1) })
		end
	end
end
-- Dica de botão: letra no teclado, botão desenhado no controle, nada no toque. Some e troca sozinha.
function Kit.tecla(p: { [string]: any }): Frame
	local letra, botao = p.Tecla, p.Botao :: Enum.KeyCode
	p.Tecla, p.Botao = nil, nil
	p.Size = p.Size or UDim2.fromOffset(30, 30)
	p.BackgroundColor3 = cor.branco
	local f = quadro(p, { Kit.canto(6), Kit.contorno(3) })
	local t = texto({ Text = letra, Estilo = "forte", TextSize = 17, Size = UDim2.fromScale(1, 1), Parent = f })
	local img = novo("ImageLabel", { Size = UDim2.fromScale(1, 1), Parent = f })
	local function trocar()
		local tela = Kit.tela
		f.Visible = not tela.toque
		t.Visible = not tela.controle
		img.Visible = tela.controle
		f.BackgroundTransparency = if tela.controle then 1 else 0;
		(f:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled = not tela.controle
		if tela.controle then
			img.Image = UserInputService:GetImageForKeyCode(botao)
		end
	end
	trocar()
	local solta = Kit.aoMudar:Connect(trocar)
	f.Destroying:Once(solta)
	return f
end

-- ===== Botão =====
export type Botao = { inst: TextButton, face: Frame, rotulo: TextLabel, definir: (texto: string?, cor: Color3?, ativo: boolean?) -> () }
local semAro = quadro({ Name = "SemAro" }) -- esconde o quadrado azul padrão: o aro é desenhado aqui
-- Etiqueta de prateleira com lábio: sobe no foco, afunda no clique, desbota desligada e ganha aro no controle.
-- op: texto, cor, letra (tamanho), tamanho, posicao, ancora, pai, nome, ordem, som, folga (seg entre cliques), ao, aoFocar
function Kit.botao(op: { [string]: any }): Botao
	local fundo: Color3 = op.cor or cor.vermelho
	local ligado, foco, apertado, ultimo = true, false, false, 0
	local b = novo("TextButton", {
		Name = op.nome or "Botao",
		Text = "",
		AutoButtonColor = false,
		Size = op.tamanho,
		Position = op.posicao or UDim2.new(),
		AnchorPoint = op.ancora or Vector2.zero,
		LayoutOrder = op.ordem or 0,
		ZIndex = op.z or 1,
		SelectionImageObject = semAro,
	})
	local aro = quadro({ Name = "Aro", Position = UDim2.fromOffset(-9, -9), Size = UDim2.new(1, 18, 1, 22), Visible = false, Parent = b }, { Kit.canto(14), Kit.contorno(5, cor.branco) })
	quadro({ Name = "Labio", Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -2), BackgroundColor3 = cor.noite, Parent = b }, { Kit.canto(8), Kit.contorno(4) })
	local face = quadro({ Name = "Face", Size = UDim2.new(1, 0, 1, -4), BackgroundColor3 = fundo, ZIndex = 2, Parent = b }, { Kit.canto(8), Kit.contorno(4) })
	local rotulo = texto({
		Name = "Rotulo",
		Text = op.texto or "",
		Estilo = op.estilo or "numero",
		TextSize = op.letra or 24,
		TextWrapped = true,
		TextColor3 = cor.branco,
		Size = UDim2.new(1, -16, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		ZIndex = 3,
		Parent = face,
	})
	local function pintar()
		local c = if ligado then fundo else cor.palha
		local claro = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B > 0.62
		rotulo.TextColor3 = if not ligado then cor.anil elseif claro then cor.noite else cor.branco
		face.BackgroundColor3 = if foco and ligado then c:Lerp(cor.branco, 0.16) else c
		Kit.anima(face, 0.07, { Position = UDim2.fromOffset(0, if apertado then 5 elseif foco then -2 else 0) })
		aro.Visible = foco and Kit.tela.controle
	end
	local function focar(sim: boolean)
		foco = sim
		if not sim then
			apertado = false
		end
		pintar()
		if sim and op.aoFocar then
			op.aoFocar()
		end
	end
	b.MouseEnter:Connect(function()
		if not Kit.tela.toque then
			focar(true)
		end
	end)
	b.MouseLeave:Connect(function()
		focar(false)
	end)
	b.SelectionGained:Connect(function()
		Kit.som("clique", 0.4, 1.5)
		focar(true)
	end)
	b.SelectionLost:Connect(function()
		focar(false)
	end)
	b.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch or i.KeyCode == Enum.KeyCode.ButtonA then
			apertado = true
			pintar()
		end
	end)
	b.InputEnded:Connect(function(i)
		if apertado and i.UserInputType ~= Enum.UserInputType.MouseMovement then
			apertado = false
			pintar()
		end
	end)
	b.Activated:Connect(function()
		local agora = os.clock()
		if agora - ultimo < (op.folga or 0.25) then
			return -- clique duplo
		end
		ultimo = agora
		if ligado then
			Kit.som(op.som or "clique")
			op.ao()
		else
			Kit.som("erro", 0.6)
		end
	end)
	pintar()
	b.Parent = op.pai
	local r = { inst = b, face = face, rotulo = rotulo }
	function r.definir(t: string?, c: Color3?, ativo: boolean?)
		if t and rotulo.Text ~= t then
			rotulo.Text = t
		end
		fundo = c or fundo
		if ativo ~= nil then
			ligado = ativo
		end
		pintar()
	end
	return r :: any
end
-- Leva o foco do controle para `i` (só quando o jogador está mesmo no controle).
function Kit.focar(i: GuiObject?)
	if Kit.tela.controle or i == nil then
		GuiService.SelectedObject = i
	end
end

return Kit
