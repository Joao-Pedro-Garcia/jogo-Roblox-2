-- Dono de TODA a entrada de interação: usar (E/X), segunda ação (F/Y), arremessar (clique/G/RT), largar (Q/B) e, com o
-- carrinho, soltar (E/X/Q/B) e turbo (Shift/RT). Carrinhos.luau e Interface.luau não precisam ouvir essas teclas.
-- API: acoesAtuais() -> { { id, texto, tecla, icone } }, alvoAtual() -> Instance?
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local Regras = require(RS.Shared.Regras)
local CargaS = require(RS.Shared.Carga)
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Rede = require(RS.Shared.Rede)
local C = require(script.Parent.Parent.Contexto)
local M = {}
local eu = Players.LocalPlayer
local rgb = Color3.fromRGB
local AMARELO, VERMELHO, CREME, AZUL, VERDE = rgb(255, 210, 31), rgb(228, 38, 44), rgb(255, 246, 220), rgb(34, 38, 75), rgb(47, 163, 90)
local TAXA = 1 / 12
local CARGA_CHEIA = 0.9 -- segundos segurando até a força máxima
local INTERVALO = 0.38 -- entre repetições de quem mantém a tecla apertada
local REPETE = { esfregar = true, recolher = true, pancada = true }
local MOVEIS = { Caixa = true, ItemSolto = true, Galinha = true, Carrinho = true, Poca = true }
-- Quanto uma ação "puxa" a mira, em studs. De 7 para cima é emergência: etiqueta vermelha.
local PRIORIDADE = {
	segurar = 9, agarrar = 9, domar = 7, ligar = 4, apagar = 4, entregar = 4, repor = 4, assar = 4, guardar = 3, atender = 3, tirar = 3,
	pancada = 3, arrumar = 3, destravar = 2, esfregar = 2, recolher = -0.5, empurrar = -1, abrir = -3,
}
local GESTO = {
	repor = "repor", devolver = "repor", guardar = "repor", entregar = "repor", carregar = "repor", assar = "repor", esfregar = "esfregar",
	pegar = "pegar", pegarItem = "pegar", pegarCaixa = "pegar", recolher = "pegar", tirar = "pegar", descarregar = "pegar",
	pancada = "pancada", destravar = "pancada", agarrar = "pancada", domar = "pancada",
}
local ICONE = {
	usar = "👆", jogar = "🏀", largar = "👇", turbo = "🚀", soltar = "🛑", repor = "📦", pegarCaixa = "📦", descarregar = "📦", carregar = "📥",
	guardar = "📥", devolver = "↩️", esfregar = "🧽", assar = "🔥", tirar = "🥖", apagar = "🧯", operar = "💳", destravar = "👊", entregar = "🎁",
	atender = "📞", agarrar = "🤠", ajudar = "👉", empurrar = "🛒", domar = "🛒", ligar = "⚡", abrir = "👕", segurar = "💪", arrumar = "🔨", pancada = "👊",
}
type Modo = "teclado" | "controle" | "toque"
type Atalho = { id: string, texto: string, tecla: string, icone: string }

local estado: Instance
local modo: Modo = "teclado"
local alvos: { [Instance]: boolean } = {}
local volumes: { [Instance]: { cf: CFrame, meia: Vector3 } } = {} -- só dos alvos que não saem do lugar
local ativo, empurrando = false, false
local carga: CargaS.Carga? = nil
local alvo: Instance?, ponto: Vector3 = nil, Vector3.zero
local acaoA: Regras.Acao?, acaoB: Regras.Acao? = nil, nil
local atalhos: { Atalho } = {}
local pedido: { qual: string, entrada: InputObject, alvo: Instance?, id: string?, desde: number?, feito: string? }? = nil
local mira: { desde: number, entrada: InputObject, dir: Vector3, forca: number }? = nil
local progresso, proxima, ultimoTurbo = 0, 0, -math.huge
local usos: { [string]: number } = {} -- a dica some depois que o jogador já aprendeu

-- ===== Consulta =====
local function corpo(): (BasePart?, Humanoid?)
	local char = eu.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local raiz = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum and raiz and hum.Health > 0 then
		return raiz, hum
	end
	return nil, nil
end
local CAIDO = { [Enum.HumanoidStateType.Physics] = true, [Enum.HumanoidStateType.Ragdoll] = true, [Enum.HumanoidStateType.FallingDown] = true, [Enum.HumanoidStateType.PlatformStanding] = true }
local function podeAgir(hum: Humanoid): boolean
	local menu = C.Interface and C.Interface.menuAberto
	if type(menu) == "function" then
		menu = menu()
	end
	return not menu and not GuiService.MenuIsOpen and not eu:GetAttribute("Caixa") and not hum.PlatformStand and not CAIDO[hum:GetState()]
end
-- Cliente anda por interpolação no aparelho de cada um: mesma conta do contrato quando o controlador não informa.
local function posCliente(m: Instance): Vector3
	if C.Clientes and C.Clientes.posicao then
		local p = C.Clientes.posicao(m)
		if p then
			return p
		end
	end
	local de, para = m:GetAttribute("De"), m:GetAttribute("Para")
	if typeof(de) ~= "Vector3" or typeof(para) ~= "Vector3" then
		return (m :: Model):GetPivot().Position
	end
	local falta = para - de
	if falta.Magnitude < 0.01 then
		return para
	end
	local andou = (workspace:GetServerTimeNow() - (m:GetAttribute("T0") or 0)) * (m:GetAttribute("Vel") or 0)
	return de + falta.Unit * math.clamp(andou, 0, falta.Magnitude)
end
local function volume(i: Instance, tipo: string): (CFrame, Vector3)
	if tipo == "Cliente" then
		return CFrame.new(posCliente(i) + Vector3.new(0, 2.7, 0)), Vector3.new(0.8, 2.7, 0.8)
	elseif i:IsA("BasePart") then
		return i.CFrame, i.Size / 2
	end
	local v = volumes[i]
	if v then
		return v.cf, v.meia
	end
	local cf, tam = (i :: Model):GetBoundingBox()
	if not MOVEIS[tipo] then
		volumes[i] = { cf = cf, meia = tam / 2 }
	end
	return cf, tam / 2
end
local function maisPerto(cf: CFrame, meia: Vector3, de: Vector3): Vector3
	local l = cf:PointToObjectSpace(de)
	return cf:PointToWorldSpace(Vector3.new(math.clamp(l.X, -meia.X, meia.X), math.clamp(l.Y, -meia.Y, meia.Y), math.clamp(l.Z, -meia.Z, meia.Z)))
end
local PLANO = Vector3.new(1, 0, 1)
local function procurar(raiz: BasePart): (Instance?, Vector3, Regras.Acao?, Regras.Acao?)
	local fase, olhar, daqui = estado:GetAttribute("Fase"), raiz.CFrame.LookVector, raiz.Position
	local melhor, nota, onde, a1, a2 = nil, math.huge, Vector3.zero, nil, nil
	for i in alvos do
		local tipo = i:GetAttribute("Tipo")
		if type(tipo) ~= "string" then
			continue
		end
		if MOVEIS[tipo] and ((i :: PVInstance):GetPivot().Position - daqui).Magnitude > 16 then
			continue
		end
		-- As gôndolas ficam costas com costas: só vale a do corredor em que o jogador está.
		local g = if tipo == "Prateleira" then Layout.prateleiras[i.Name] else nil
		if g and g.tipo == "gondola" and (daqui - g.pos):Dot(g.face) < -0.5 then
			continue
		end
		local cf, meia = volume(i, tipo)
		local perto = maisPerto(cf, meia, daqui)
		local d = (perto - daqui).Magnitude
		if d > Config.ALCANCE_CLIENTE then
			continue
		end
		local rumo = (perto - daqui) * PLANO
		local frente = if rumo.Magnitude > 0.5 then rumo.Unit:Dot(olhar) else 1
		if frente < -0.3 and d > 3.5 then
			continue
		end
		local x, y = Regras.resolver(tipo, i:GetAttributes(), carga, fase)
		if x then
			local n = d - frente * 2.5 - (PRIORIDADE[x.id] or 0) - (if i == alvo then 1.2 else 0)
			if n < nota then
				melhor, nota, a1, a2 = i, n, x, y
				onde = Vector3.new(perto.X, math.min(cf.Position.Y + meia.Y + 0.9, daqui.Y + 3.2), perto.Z)
			end
		end
	end
	return melhor, onde, a1, a2
end

-- ===== Teclas na tela =====
local BOTAO = { ButtonX = "X", ButtonY = "Y", ButtonB = "B", ButtonR2 = "RT", ButtonSquare = "□", ButtonTriangle = "△", ButtonCircle = "○" }
local TECLA: { [string]: { [string]: Enum.KeyCode } } = {
	teclado = { usar = Enum.KeyCode.E, segunda = Enum.KeyCode.F, largar = Enum.KeyCode.Q },
	controle = { usar = Enum.KeyCode.ButtonX, segunda = Enum.KeyCode.ButtonY, largar = Enum.KeyCode.ButtonB, jogar = Enum.KeyCode.ButtonR2, turbo = Enum.KeyCode.ButtonR2 },
	toque = {},
}
-- Letra real do teclado do jogador (AZERTY inclusive) ou o símbolo do controle que ele tem na mão.
local function rotulo(id: string): string
	local k = TECLA[modo][id]
	if k then
		local s = UserInputService:GetStringForKeyCode(k)
		return if s == "" then k.Name else BOTAO[s] or s
	end
	return if modo == "toque" then "👆" elseif id == "jogar" then "CLIQUE" else "SHIFT"
end
local MAPA: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.E] = "usar", [Enum.KeyCode.ButtonX] = "usar", [Enum.KeyCode.F] = "segunda", [Enum.KeyCode.ButtonY] = "segunda",
	[Enum.KeyCode.G] = "jogar", [Enum.KeyCode.ButtonR2] = "jogar", [Enum.KeyCode.Q] = "largar", [Enum.KeyCode.ButtonB] = "largar",
	[Enum.KeyCode.LeftShift] = "turbo", [Enum.KeyCode.RightShift] = "turbo",
}
local function montarAtalhos(): { Atalho }
	local t: { Atalho } = {}
	local function por(id: string, texto: string, icone: string?)
		table.insert(t, { id = id, texto = texto, tecla = rotulo(id), icone = icone or ICONE.usar })
	end
	if not ativo then
		return t
	end
	if empurrando then
		por("usar", "Soltar o carrinho", ICONE.soltar)
		por("turbo", "TURBO!", ICONE.turbo)
		return t
	end
	if acaoA then
		por("usar", acaoA.texto, ICONE[acaoA.id])
	end
	if acaoB then
		por("segunda", acaoB.texto, ICONE[acaoB.id])
	end
	if carga then
		if carga.tipo == "caixa" or carga.tipo == "item" then
			por("jogar", "Arremessar (segure)", ICONE.jogar)
		end
		por("largar", if carga.tipo == "galinha" then "Soltar a galinha" else "Largar", ICONE.largar)
	end
	return t
end
function M.acoesAtuais(): { Atalho }
	return atalhos
end
function M.alvoAtual(): Instance?
	return alvo
end

-- ===== Mira do arremesso =====
local pontos: { Part } = {}
local marca: Part
local LONGE = CFrame.new(0, 5000, 0)
local filtro = RaycastParams.new()
filtro.FilterType = Enum.RaycastFilterType.Exclude
local function guardarMira()
	for _, p in pontos do
		p.CFrame = LONGE
	end
	marca.CFrame = LONGE
end
local function cancelarMira()
	if mira then
		mira = nil
		guardarMira()
		local _, hum = corpo()
		if hum then
			hum.AutoRotate = true
		end
	end
end
-- Rumo pelo mouse (ou pela câmera); quanto mais alto o jogador olha, mais alto sai o arremesso.
local function direcao(raiz: BasePart): Vector3
	local cam = workspace.CurrentCamera
	local raio = cam.CFrame.LookVector
	local rumo = raio * PLANO
	if modo == "teclado" and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		local m = UserInputService:GetMouseLocation()
		local r = cam:ViewportPointToRay(m.X, m.Y)
		raio = r.Direction.Unit
		local chao = if raio.Y < -0.05 then (raiz.Position.Y - 1 - r.Origin.Y) / raio.Y else 80
		rumo = (r.Origin + raio * math.clamp(chao, 0, 80) - raiz.Position) * PLANO
	end
	if rumo.Magnitude < 1.5 then
		rumo = raio * PLANO
	end
	if rumo.Magnitude < 0.01 then
		rumo = raiz.CFrame.LookVector * PLANO
	end
	local sobe = math.clamp(math.asin(math.clamp(raio.Y, -1, 1)) + math.rad(32), math.rad(-12), math.rad(52))
	return rumo.Unit * math.cos(sobe) + Vector3.new(0, math.sin(sobe), 0)
end
-- A caixa vai passar pela prateleira certa? Então os pontinhos ficam verdes.
local function prateleiraCerta(): (CFrame?, Vector3?)
	local mapa = workspace:FindFirstChild("Mercado")
	local pasta = mapa and mapa:FindFirstChild("Prateleiras")
	local p = pasta and carga and carga.tipo == "caixa" and carga.produto and pasta:FindFirstChild(carga.produto)
	if p and not p:GetAttribute("Bloqueada") and (p:GetAttribute("Estoque") or 0) < (p:GetAttribute("Capacidade") or 0) then
		return volume(p, "Prateleira")
	end
	return nil, nil
end
local function mirar(dt: number)
	local m, raiz, hum = mira, corpo()
	if not m or not raiz or not hum or not ativo or not carga then
		cancelarMira()
		return
	end
	m.forca = math.clamp((os.clock() - m.desde) / CARGA_CHEIA, 0.2, 1)
	m.dir = direcao(raiz)
	hum.AutoRotate = false
	local rumo = (m.dir * PLANO).Unit
	raiz.CFrame = raiz.CFrame:Lerp(CFrame.lookAt(raiz.Position, raiz.Position + rumo), 1 - math.exp(-16 * dt))
	-- Mesma fórmula de Services/Carga.luau.
	local p0 = raiz.Position + Vector3.new(0, 0.6, 0) + rumo * 2.6
	local vel = m.dir * (18 + m.forca * 44) + Vector3.new(0, 10 + 14 * m.forca, 0)
	filtro.FilterDescendantsInstances = { eu.Character :: Instance }
	local cf, meia = prateleiraCerta()
	local anterior, fim, certeira = p0, nil, false
	local anda = os.clock() * 1.6 % 1 -- os pontos marcham pela curva
	for i, p in pontos do
		if fim then
			p.CFrame = LONGE
			continue
		end
		local t = (i - 1 + anda) * 0.045
		local pos = p0 + vel * t - Vector3.new(0, workspace.Gravity * t * t / 2, 0)
		local bateu = workspace:Raycast(anterior, pos - anterior, filtro)
		if bateu then
			pos, fim = bateu.Position, bateu.Position
		end
		if cf and meia and (maisPerto(cf, meia, pos) - pos).Magnitude < 2 then
			certeira = true
		end
		p.CFrame = CFrame.new(pos)
		anterior = pos
	end
	local cor = if certeira then VERDE else AMARELO:Lerp(VERMELHO, (m.forca - 0.2) / 0.8)
	for _, p in pontos do
		p.Color = cor
	end
	marca.Color = cor
	marca.CFrame = if fim then CFrame.new(fim) * CFrame.Angles(0, 0, math.rad(90)) else LONGE
end
local function arremessar()
	local m, raiz = mira, corpo()
	cancelarMira()
	if not m or not raiz or not ativo or not carga then
		return
	end
	usos.jogar = (usos.jogar or 0) + 1
	Rede.remoto("Soltar"):FireServer(m.dir, m.forca)
	if C.Maos then
		C.Maos.gesto(eu, "arremesso")
	end
	if C.Audio then
		C.Audio.tocar("arremesso", raiz.Position, { pitch = 0.85 + m.forca * 0.3 })
	end
end

-- ===== Apertar e soltar =====
local function apertar(id: string, entrada: InputObject)
	local raiz = corpo()
	if not ativo or not raiz then
		return
	end
	if empurrando then
		if id == "turbo" or id == "jogar" then
			if os.clock() - ultimoTurbo >= Config.TURBO_RECARGA then
				ultimoTurbo = os.clock()
				usos.turbo = (usos.turbo or 0) + 1
				Rede.remoto("Carrinho"):FireServer("turbo")
			end
		elseif id ~= "segunda" then
			usos.usar = (usos.usar or 0) + 1
			Rede.remoto("Carrinho"):FireServer("soltar")
		end
	elseif id == "usar" or id == "segunda" then
		pedido = { qual = id, entrada = entrada }
	elseif id == "jogar" and carga and (carga.tipo == "caixa" or carga.tipo == "item") then
		mira = { desde = os.clock(), entrada = entrada, dir = raiz.CFrame.LookVector, forca = 0.2 }
	elseif id == "largar" and carga then
		cancelarMira()
		usos.largar = (usos.largar or 0) + 1
		Rede.remoto("Soltar"):FireServer(raiz.CFrame.LookVector, 0)
	end
end
local function mesma(a: InputObject, b: InputObject): boolean
	return a == b or (a.UserInputType ~= Enum.UserInputType.Touch and a.UserInputType == b.UserInputType and a.KeyCode == b.KeyCode)
end
local function soltou(entrada: InputObject)
	if pedido and mesma(pedido.entrada, entrada) then
		pedido, progresso = nil, 0
	end
	if mira and mesma(mira.entrada, entrada) then
		arremessar()
	end
end
local function avancar()
	local p, acao = pedido, nil
	if p then
		acao = if p.qual == "usar" then acaoA else acaoB
	end
	progresso = 0
	local agora = os.clock()
	if not p or not acao or not alvo or not alvo.Parent then
		if p then
			p.desde = nil
		end
		return
	end
	if (p.feito and not (p.feito == acao.id and REPETE[acao.id])) or agora < proxima then
		return
	end
	if acao.segurar then
		if p.alvo ~= alvo or p.id ~= acao.id or not p.desde then
			p.alvo, p.id, p.desde = alvo, acao.id, agora
		end
		progresso = math.clamp((agora - (p.desde :: number)) / acao.segurar, 0, 1)
		if progresso < 1 then
			return
		end
	end
	p.feito, p.desde = acao.id, nil
	proxima = agora + (if REPETE[acao.id] then INTERVALO else 0.2)
	Rede.remoto("Interagir"):FireServer(alvo, acao.id)
	if C.Maos then
		C.Maos.gesto(eu, GESTO[acao.id] or "usar")
	end
end

-- ===== Etiquetas =====
local function novo(classe: string, props: { [string]: any }, pai: Instance?): any
	local i = Instance.new(classe) :: any
	for k, v in props do
		i[k] = v
	end
	i.Parent = pai
	return i
end
local function moldura(g: Instance, raio: UDim, grossura: number)
	novo("UICorner", { CornerRadius = raio }, g)
	return novo("UIStroke", { Color = AZUL, Thickness = grossura, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, g)
end
type Etiqueta = { botao: TextButton, tecla: TextLabel, texto: TextLabel, barra: Frame, enche: Frame }
local function fazerEtiqueta(id: string, fundo: Color3, giro: number, tam: number, ordem: number, pai: Instance): Etiqueta
	local b = novo("TextButton", { Name = id, Text = "", AutoButtonColor = false, Active = true, Visible = false, BackgroundColor3 = fundo, BorderSizePixel = 0, Rotation = giro, LayoutOrder = ordem, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new() }, pai)
	moldura(b, UDim.new(0, 10), 3)
	novo("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, b)
	novo("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6) }, b)
	local linha = novo("Frame", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(), LayoutOrder = 1 }, b)
	novo("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8) }, linha)
	local alt = math.floor(tam * 1.5)
	local tecla = novo("TextLabel", { LayoutOrder = 1, BackgroundColor3 = AZUL, BorderSizePixel = 0, TextColor3 = CREME, Font = Enum.Font.FredokaOne, TextSize = tam, Size = UDim2.fromOffset(alt, alt), AutomaticSize = Enum.AutomaticSize.X }, linha)
	novo("UICorner", { CornerRadius = UDim.new(0, 7) }, tecla)
	novo("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }, tecla)
	local texto = novo("TextLabel", { LayoutOrder = 2, BackgroundTransparency = 1, TextColor3 = AZUL, Font = Enum.Font.LuckiestGuy, TextSize = tam, Size = UDim2.fromOffset(0, alt), AutomaticSize = Enum.AutomaticSize.X }, linha)
	local barra = novo("Frame", { LayoutOrder = 2, BackgroundColor3 = CREME, BorderSizePixel = 0, Size = UDim2.fromOffset(170, 12), Visible = false }, b)
	moldura(barra, UDim.new(1, 0), 2)
	local enche = novo("Frame", { BackgroundColor3 = VERMELHO, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, barra)
	novo("UICorner", { CornerRadius = UDim.new(1, 0) }, enche)
	b.InputBegan:Connect(function(i: InputObject)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			apertar(id, i)
		end
	end)
	return { botao = b, tecla = tecla, texto = texto, barra = barra, enche = enche }
end
local lugar: Attachment
local balao: BillboardGui
local escalaBalao: UIScale
local realce: Highlight
local doAlvo: { [string]: Etiqueta }, dicas: { [string]: Etiqueta } = {}, {}
-- Botões redondos do celular: centro e diâmetro medidos em "botões de pulo", a partir do centro dele.
type Redondo = { botao: TextButton, x: number, y: number, d: number }
local redondos: { [string]: Redondo } = {}
local telaToque: ScreenGui
local function posicionarToque()
	local t = telaToque.AbsoluteSize
	local pequena = math.min(t.X, t.Y) <= 500 -- mesma conta do botão de pulo padrão do Roblox
	local pulo = if pequena then 70 else 120
	local cx, cy = -(pulo * 1.5 - 10) + pulo / 2, if pequena then -20 - pulo / 2 else -pulo * 1.25
	for _, r in redondos do
		r.botao.Position = UDim2.new(1, cx + r.x * pulo, 1, cy + r.y * pulo)
		r.botao.Size = UDim2.fromOffset(r.d * pulo, r.d * pulo)
	end
end
local function construir()
	local gui = eu:WaitForChild("PlayerGui")
	lugar = novo("Attachment", { Name = "LugarEtiqueta" }, workspace.Terrain)
	balao = novo("BillboardGui", { Name = "EtiquetaAlvo", Adornee = lugar, AlwaysOnTop = true, Active = true, LightInfluence = 0, ResetOnSpawn = false, Enabled = false, Size = UDim2.fromOffset(460, 150), SizeOffset = Vector2.new(0, 0.5), ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, gui)
	local pilha = novo("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromScale(1, 1) }, balao)
	escalaBalao = novo("UIScale", {}, pilha)
	novo("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 7) }, pilha)
	doAlvo.segunda = fazerEtiqueta("segunda", CREME, 2.5, 17, 1, pilha)
	doAlvo.usar = fazerEtiqueta("usar", AMARELO, -2.5, 23, 2, pilha)
	realce = novo("Highlight", { Name = "RealceAlvo", Enabled = false, FillColor = AMARELO, FillTransparency = 0.88, OutlineColor = AMARELO, DepthMode = Enum.HighlightDepthMode.Occluded }, workspace)

	local tela = novo("ScreenGui", { Name = "Dicas", ResetOnSpawn = false, DisplayOrder = 2, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, gui)
	local fila = novo("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.new(1, 0, 0, 60) }, tela)
	novo("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 14) }, fila)
	for i, id in { "usar", "turbo", "jogar", "largar" } do
		dicas[id] = fazerEtiqueta(id, if id == "turbo" or id == "jogar" then AMARELO else CREME, if i % 2 == 0 then -2 else 2, 17, i, fila)
	end
	dicas.turbo.barra.Size = UDim2.fromOffset(90, 9)
	dicas.jogar.barra.Size = UDim2.fromOffset(130, 9)

	telaToque = novo("ScreenGui", { Name = "BotoesToque", ResetOnSpawn = false, DisplayOrder = 3, Enabled = false }, gui)
	for id, r in {
		usar = { -1.34, 0, 1.2, AMARELO },
		segunda = { -2.44, 0.12, 0.8, CREME },
		jogar = { 0, -1.22, 1.05, VERMELHO },
		turbo = { 0, -1.22, 1.05, VERMELHO },
		largar = { -1.14, -1.22, 0.8, CREME },
	} do
		local b = novo("TextButton", { Name = id, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = r[4], AutoButtonColor = true, Text = "", TextScaled = true, TextColor3 = AZUL, Font = Enum.Font.FredokaOne, Visible = false }, telaToque)
		moldura(b, UDim.new(1, 0), 4)
		novo("UIPadding", { PaddingLeft = UDim.new(0.2, 0), PaddingRight = UDim.new(0.2, 0), PaddingTop = UDim.new(0.2, 0), PaddingBottom = UDim.new(0.2, 0) }, b)
		b.InputBegan:Connect(function(i: InputObject)
			if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
				apertar(id, i)
			end
		end)
		redondos[id] = { botao = b, x = r[1], y = r[2], d = r[3] }
	end
	telaToque:GetPropertyChangedSignal("AbsoluteSize"):Connect(posicionarToque)
	posicionarToque()

	local pasta = novo("Folder", { Name = "Mira" }, workspace)
	local base = { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, CFrame = LONGE }
	for i = 1, 16 do
		local p = novo("Part", base, pasta)
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * (0.5 - i * 0.018)
		pontos[i] = p
	end
	marca = novo("Part", base, pasta)
	marca.Shape = Enum.PartType.Cylinder
	marca.Size = Vector3.new(0.12, 2.4, 2.4)
	marca.Transparency = 0.45
end

-- ===== Laços =====
local mostrado: Instance? = nil
local function desenhar()
	local porId: { [string]: Atalho } = {}
	for _, a in atalhos do
		porId[a.id] = a
	end
	local comAlvo = alvo ~= nil
	balao.Enabled = comAlvo
	realce.Enabled = comAlvo
	if alvo ~= mostrado then
		mostrado = alvo
		realce.Adornee = alvo
		if alvo then
			lugar.Position = ponto
			escalaBalao.Scale = 0.6
			TweenService:Create(escalaBalao, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = if modo == "toque" then 1.1 else 1 }):Play()
		end
	end
	for id, e in doAlvo do
		local a, acao = porId[id], if id == "usar" then acaoA else acaoB
		e.botao.Visible = comAlvo and a ~= nil
		if comAlvo and a and acao then
			e.tecla.Text = a.tecla
			e.texto.Text = a.texto
			e.barra.Visible = acao.segurar ~= nil
			local urgente = (PRIORIDADE[acao.id] or 0) >= 7
			e.botao.BackgroundColor3 = if urgente then VERMELHO elseif id == "usar" then AMARELO else CREME
			e.texto.TextColor3 = if urgente then CREME else AZUL
			e.enche.BackgroundColor3 = if urgente then AMARELO else VERMELHO
		end
	end
	for id, e in dicas do
		local a = porId[id]
		local ver = a ~= nil and modo ~= "toque" and (empurrando or id ~= "usar") and (usos[id] or 0) < 5
		e.botao.Visible = ver
		if ver and a then
			e.tecla.Text = a.tecla
			e.texto.Text = a.texto
		end
	end
	telaToque.Enabled = modo == "toque"
	for id, r in redondos do
		r.botao.Visible = porId[id] ~= nil
		if porId[id] then
			r.botao.Text = porId[id].icone
		end
	end
end
local function tique()
	local raiz, hum = corpo()
	carga = CargaS.ler(eu:GetAttribute("Carga"))
	ativo = raiz ~= nil and hum ~= nil and podeAgir(hum)
	empurrando = ativo and eu:GetAttribute("Empurrando") == true
	alvo, acaoA, acaoB = nil, nil, nil
	if ativo and raiz and not empurrando and not mira then
		alvo, ponto, acaoA, acaoB = procurar(raiz)
	end
	if not ativo or empurrando then
		pedido = nil
		cancelarMira()
	end
	atalhos = montarAtalhos()
	desenhar()
end
local acumulado = 0
local function quadro(dt: number)
	acumulado += dt
	if acumulado >= TAXA then
		acumulado = 0
		tique()
	end
	avancar()
	if mira then
		mirar(dt)
		dicas.jogar.enche.Size = UDim2.fromScale(if mira then mira.forca else 0, 1)
	end
	dicas.jogar.barra.Visible = mira ~= nil
	if C.Maos then
		C.Maos.esforco(progresso > 0)
	end
	local cheio = doAlvo[if pedido then pedido.qual else "usar"]
	doAlvo.usar.enche.Size = UDim2.fromScale(0, 1)
	doAlvo.segunda.enche.Size = UDim2.fromScale(0, 1)
	cheio.enche.Size = UDim2.fromScale(progresso, 1)
	if alvo then
		lugar.Position = lugar.Position:Lerp(ponto, 1 - math.exp(-18 * dt))
	end
	if empurrando then
		local k = math.clamp((os.clock() - ultimoTurbo) / Config.TURBO_RECARGA, 0, 1)
		dicas.turbo.barra.Visible = k < 1
		dicas.turbo.enche.Size = UDim2.fromScale(k, 1)
		redondos.turbo.botao.BackgroundTransparency = if k < 1 then 0.55 else 0
	end
end
local function lerModo(tipo: Enum.UserInputType)
	if tipo == Enum.UserInputType.Touch then
		modo = "toque"
	elseif string.find(tipo.Name, "^Gamepad") then
		modo = "controle"
	elseif tipo == Enum.UserInputType.Keyboard or string.find(tipo.Name, "^Mouse") then
		modo = "teclado"
	end
end
function M.iniciar()
	estado = RS:WaitForChild("Estado")
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		modo = "toque"
	end
	lerModo(UserInputService:GetLastInputType())
	UserInputService.LastInputTypeChanged:Connect(lerModo)
	construir()
	CollectionService:GetInstanceAddedSignal("Interativo"):Connect(function(i)
		alvos[i] = true
	end)
	CollectionService:GetInstanceRemovedSignal("Interativo"):Connect(function(i)
		alvos[i], volumes[i] = nil, nil
	end)
	for _, i in CollectionService:GetTagged("Interativo") do
		alvos[i] = true
	end
	UserInputService.InputBegan:Connect(function(i, processado)
		local id = if i.UserInputType == Enum.UserInputType.MouseButton1 then "jogar" else MAPA[i.KeyCode]
		-- Shift pode vir "processado" pela trava de mouse do Roblox; o turbo vale mesmo assim, menos digitando no chat.
		if id and not (processado and id ~= "turbo") and not UserInputService:GetFocusedTextBox() then
			apertar(id, i)
		end
	end)
	UserInputService.InputEnded:Connect(soltou)
	UserInputService.WindowFocusReleased:Connect(function()
		pedido = nil
		cancelarMira()
	end)
	RunService.Heartbeat:Connect(quadro)
end
return M
