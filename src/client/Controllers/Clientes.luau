-- Bonecos dos clientes: o servidor manda só trechos (De, Para, T0, Vel) e estados; aqui viram gente, com gingado e balão.
-- API: posicao(model) -> Vector3?, perto(pos, raio) -> boolean
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modelos = require(RS.Shared.Modelos)
local Personalidades = require(RS.Shared.Personalidades)
local Desenhos = require(script.Parent.Parent.UI.Desenhos)
local M = {}
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local AMARELO, VERMELHO, CREME, AZUL, VERDE = rgb(255, 210, 31), rgb(228, 38, 44), rgb(255, 246, 220), rgb(34, 38, 75), rgb(47, 163, 90)
local PLANO = V(1, 0, 1)
type Boneco = {
	m: Model, b: Model, raiz: BasePart, juntas: { [string]: { j: Motor6D, base: CFrame } }, andar: any, escala: number,
	pos: Vector3, giro: number, fase: number, mostrada: Vector3, semente: number, queda: number,
	gui: BillboardGui, fala: TextLabel, pedido: Frame, barra: Frame, enche: Frame, produto: string, cesta: Model?, itens: string, pulo: number,
}
local bonecos: { [Instance]: Boneco } = {}

local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end
local function lugar(m: Instance): (Vector3, Vector3, boolean)
	local de, para = m:GetAttribute("De"), m:GetAttribute("Para")
	if typeof(de) ~= "Vector3" or typeof(para) ~= "Vector3" then
		return (m :: Model):GetPivot().Position, Vector3.zero, false
	end
	local d = para - de
	if d.Magnitude < 0.05 then
		return para, Vector3.zero, false
	end
	local andou = (workspace:GetServerTimeNow() - (m:GetAttribute("T0") or 0)) * (m:GetAttribute("Vel") or 0)
	return de + d.Unit * math.clamp(andou, 0, d.Magnitude), d.Unit, andou < d.Magnitude
end
function M.posicao(m: Instance): Vector3?
	local x = bonecos[m]
	return if x then x.pos else nil
end
function M.perto(pos: Vector3, raio: number): boolean
	for _, x in bonecos do
		if ((x.pos - pos) * PLANO).Magnitude < raio then
			return true
		end
	end
	return false
end

-- ===== Balão =====
local function novo(classe: string, props: { [string]: any }, pai: Instance?): any
	local i = Instance.new(classe) :: any
	for k, v in props do
		i[k] = v
	end
	i.Parent = pai
	return i
end
local function balao(raiz: BasePart, altura: number)
	local gui = novo("BillboardGui", { Name = "Balao", Adornee = raiz, Size = UDim2.fromOffset(230, 130), StudsOffsetWorldSpace = V(0, altura + 0.5, 0), SizeOffset = Vector2.new(0, 0.5), LightInfluence = 0, MaxDistance = 70, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local pilha = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	novo("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 5) }, pilha)
	local fala = novo("TextLabel", { Name = "Fala", LayoutOrder = 1, Visible = false, BackgroundColor3 = CREME, BorderSizePixel = 0, TextColor3 = AZUL, Font = Enum.Font.GothamBold, TextSize = 15, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(), Rotation = -2 }, pilha)
	novo("UISizeConstraint", { MaxSize = Vector2.new(210, 80) }, fala)
	novo("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9), PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, fala)
	novo("UICorner", { CornerRadius = UDim.new(0, 8) }, fala)
	novo("UIStroke", { Color = AZUL, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, fala)
	local pedido = novo("Frame", { Name = "Pedido", LayoutOrder = 2, Visible = false, BackgroundColor3 = AMARELO, BorderSizePixel = 0, Size = UDim2.fromOffset(54, 54), Rotation = 4 }, pilha)
	novo("UICorner", { CornerRadius = UDim.new(0, 10) }, pedido)
	novo("UIStroke", { Color = VERMELHO, Thickness = 3 }, pedido)
	local barra = novo("Frame", { Name = "Paciencia", LayoutOrder = 3, Visible = false, BackgroundColor3 = AZUL, BorderSizePixel = 0, Size = UDim2.fromOffset(60, 9) }, pilha)
	novo("UICorner", { CornerRadius = UDim.new(1, 0) }, barra)
	local enche = novo("Frame", { BackgroundColor3 = VERDE, BorderSizePixel = 0, Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4) }, barra)
	novo("UICorner", { CornerRadius = UDim.new(1, 0) }, enche)
	return gui, fala, pedido, barra, enche
end
local function pintar(x: Boneco)
	local m = x.m
	local fala = m:GetAttribute("Fala") or ""
	x.fala.Visible = fala ~= ""
	x.fala.Text = fala
	local quer = m:GetAttribute("Pedindo") or ""
	quer = if quer ~= "" then quer else m:GetAttribute("Quer") or ""
	if quer ~= x.produto then
		x.produto = quer
		local velho = x.pedido:FindFirstChild("Desenho")
		if velho then
			velho:Destroy()
		end
		if quer ~= "" then
			local d = Desenhos.produto(quer, 50)
			d.Name = "Desenho"
			d.Position = UDim2.fromOffset(2, 2)
			d.Parent = x.pedido
		end
	end
	x.pedido.Visible = quer ~= ""
	local pac, e = m:GetAttribute("Paciencia") or 1, m:GetAttribute("Estado")
	x.barra.Visible = (e == "fila" or e == "pedindo" or e == "pagando" or e == "olhando") and pac < 0.75
	x.enche.Size = UDim2.new(pac, -4, 1, -4)
	x.enche.BackgroundColor3 = if pac > 0.5 then VERDE elseif pac > 0.25 then AMARELO else VERMELHO
	x.gui.AlwaysOnTop = quer ~= "" or e == "fugindo"
end
-- Cestinha na mão esquerda com os três primeiros itens.
local function cesta(x: Boneco)
	local itens = x.m:GetAttribute("Itens") or ""
	if itens == x.itens then
		return
	end
	x.itens = itens
	if x.cesta then
		x.cesta:Destroy()
		x.cesta = nil
	end
	local braco = x.b:FindFirstChild("BracoE") :: BasePart?
	if itens == "" or not braco then
		return
	end
	local c = Instance.new("Model")
	c.Name = "Cesta"
	local corpo = Modelos.bloco(c, "Cesta", V(1.5, 0.8, 1.1), CF(), VERMELHO)
	Modelos.bloco(c, "Alca", V(0.14, 0.9, 1), CF(0, 0.8, 0), AZUL)
	c.PrimaryPart = corpo
	local lista = string.split(itens, ",")
	for i = 1, math.min(3, #lista) do
		local ok, p = pcall(Modelos.produto, lista[i])
		if ok then
			p:ScaleTo(0.55)
			p:PivotTo(CF((i - 2) * 0.45, 0.2, 0))
			p.Parent = c
		end
	end
	c:ScaleTo(x.escala)
	local base = braco.CFrame * CF(0, -1.35 * x.escala, 0)
	c:PivotTo(base)
	for _, d in c:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, false, true
			if d ~= corpo then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = corpo, d
				w.Parent = corpo
			end
		end
	end
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = braco, corpo
	w.Parent = corpo
	c.Parent = x.b
	x.cesta = c
end

-- ===== Pose: ângulos (rad) das juntas conforme o estado =====
type Pose = { inclina: number, gira: number, pulo: number, cabecaY: number, cabecaX: number, eX: number, dX: number, eZ: number, dZ: number, pe: number, pd: number }
local function pose(x: Boneco, anda: boolean, vel: number, t: number): Pose
	local a, e, g = x.andar, x.m:GetAttribute("Estado"), x.m:GetAttribute("Gesto")
	local p: Pose = { inclina = 0, gira = 0, pulo = 0, cabecaY = 0, cabecaX = 0, eX = 0, dX = 0, eZ = 0, dZ = 0, pe = 0, pd = 0 }
	local s = t + x.semente
	if anda then
		local k = math.clamp(vel / 9, 0.6, 1.5)
		local f = math.sin(x.fase)
		p.pe, p.pd = f * a.perna * k, -f * a.perna * k
		p.eX, p.dX = -f * a.braco * k, f * a.braco * k
		p.gira = f * a.gingado
		p.pulo = math.abs(math.cos(x.fase)) * a.pulo
		p.inclina = a.inclina
	else
		p.pulo = math.sin(s * 2.2) * 0.03
		p.cabecaY = math.sin(s * 0.7) * 0.25
	end
	if x.itens ~= "" then
		p.eX = 0.5 -- segura a cesta à frente
	end
	if g == "dancar" then
		local b = math.sin(s * 9)
		p.eX, p.dX, p.eZ, p.dZ = 2.4 + b * 0.5, 2.4 - b * 0.5, -0.4, 0.4
		p.gira, p.pulo, p.pe, p.pd = b * 0.25, math.abs(b) * 0.5, b * 0.5, -b * 0.5
	elseif g == "panico" or e == "bravo" then
		local b = math.sin(s * 22)
		p.eX, p.dX, p.eZ, p.dZ = 2.7 + b * 0.35, 2.7 - b * 0.35, -0.3, 0.3
		p.cabecaY = b * 0.2
	elseif g == "foto" then
		p.eX, p.dX, p.cabecaX = 1.5, 1.5, -0.1
	elseif g == "conversa" then
		p.dX, p.cabecaY = 0.9 + math.sin(s * 5) * 0.4, math.sin(s * 3) * 0.15
	elseif e == "pegando" then
		p.dX, p.inclina = 1.4 + math.sin(s * 7) * 0.35, 0.12
	elseif e == "olhando" then
		p.dX, p.cabecaY = 0.9, math.sin(s * 1.8) * 0.45 -- mão no queixo
		p.dZ = -0.5
	elseif e == "pedindo" then
		p.dX, p.dZ = 2.7, math.sin(s * 8) * 0.4
	elseif e == "perdido" and not anda then
		p.cabecaY, p.eZ, p.dZ = math.sin(s * 3) * 0.8, -0.6, 0.6
	elseif e == "pagando" then
		p.dX = 1.3
	elseif e == "fila" and not anda and (x.m:GetAttribute("Paciencia") or 1) < 0.5 then
		p.pd = math.max(0, math.sin(s * 12)) * 0.25 -- pezinho batendo
		p.eX, p.dX, p.eZ, p.dZ = 0.9, 0.9, 0.7, -0.7
	elseif e == "fugindo" then
		p.inclina, p.eX, p.dX = 0.45, -1, -1 -- corrida de ninja
	end
	return p
end
local function aplicar(x: Boneco, p: Pose, k: number)
	local function por(nome: string, cf: CFrame)
		local j = x.juntas[nome]
		if j then
			j.j.C0 = j.j.C0:Lerp(j.base * cf, k)
		end
	end
	por("Tronco", CF(0, p.pulo * x.escala, 0) * ANG(-p.inclina, 0, p.gira))
	por("Cabeca", ANG(p.cabecaX, p.cabecaY, -p.gira * 0.6))
	por("BracoE", ANG(p.eX, 0, p.eZ))
	por("BracoD", ANG(p.dX, 0, p.dZ))
	por("PernaE", ANG(p.pe, 0, 0))
	por("PernaD", ANG(p.pd, 0, 0))
end

-- ===== Ciclo =====
local function entrou(m: Instance)
	if not m:IsA("Model") or bonecos[m] then
		return
	end
	task.defer(function() -- atributos chegam junto com o modelo
		if not m:IsDescendantOf(workspace) or bonecos[m] then
			return
		end
		local visual, escala = m:GetAttribute("Visual") or "comprador", m:GetAttribute("Escala") or 1
		local ok, b = pcall(Modelos.cliente, visual, m:GetAttribute("Semente") or 1)
		if not ok then
			warn(`[Clientes] boneco {visual}: {b}`)
			return
		end
		b:ScaleTo(escala)
		b.Name = "Boneco"
		local raiz = b.PrimaryPart :: BasePart
		raiz.Anchored = true
		local juntas = {}
		for _, d in b:GetDescendants() do
			if d:IsA("Motor6D") then
				juntas[d.Name] = { j = d, base = d.C0 }
			elseif d:IsA("BasePart") then
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
				if d ~= raiz then
					d.Anchored = false
				end
			end
		end
		local pos = lugar(m)
		local gui, fala, pedido, barra, enche = balao(raiz, 5.6 * escala)
		local x: Boneco = {
			m = m, b = b, raiz = raiz, juntas = juntas, andar = Personalidades.tipos[visual].andar, escala = escala, pos = pos, mostrada = pos, giro = 0, fase = 0,
			semente = (m:GetAttribute("Semente") or 0) % 100, queda = 0, gui = gui, fala = fala, pedido = pedido, barra = barra, enche = enche, produto = "", itens = "", pulo = 0,
		}
		gui.Parent = raiz
		raiz.CFrame = CF(pos)
		b.Parent = m
		bonecos[m] = x
		for _, a in { "Fala", "Pedindo", "Quer", "Paciencia", "Estado" } do
			m:GetAttributeChangedSignal(a):Connect(function()
				pintar(x)
			end)
		end
		m:GetAttributeChangedSignal("Itens"):Connect(function()
			cesta(x)
		end)
		pintar(x)
		cesta(x)
	end)
end
local quadroN = 0
local function quadro(dt: number)
	quadroN += 1
	local t, olho = os.clock(), workspace.CurrentCamera.CFrame.Position
	local n = 0
	for m, x in bonecos do
		n += 1
		local alvo, dir, anda = lugar(m)
		x.pos = alvo
		-- emenda suave entre trechos: persegue a posição exata em vez de saltar
		local salto = (alvo - x.mostrada).Magnitude
		x.mostrada = if salto > 12 then alvo else x.mostrada:Lerp(alvo, 1 - math.exp(-14 * dt))
		local vel = m:GetAttribute("Vel") or 0
		if anda then
			x.fase += dt * math.clamp(vel, 4, 16) * 1.15 / x.escala
		end
		local olhar = m:GetAttribute("Olhar")
		local para = if anda then dir elseif typeof(olhar) == "Vector3" then (olhar - alvo) * PLANO else Vector3.zero
		if para.Magnitude > 0.05 then
			local giro = math.atan2(-para.X, -para.Z) + (if m:GetAttribute("Gesto") == "moonwalk" then math.pi else 0)
			local d = (giro - x.giro + math.pi) % (math.pi * 2) - math.pi
			x.giro += d * (1 - math.exp(-10 * dt))
		end
		x.queda = lerp(x.queda, if m:GetAttribute("Estado") == "caido" then 1 else 0, 1 - math.exp(-12 * dt))
		x.raiz.CFrame = CF(x.mostrada + V(0, x.queda * 0.9 * x.escala, 0)) * ANG(0, x.giro, 0) * ANG(x.queda * math.rad(88), 0, 0)
		local longe = (x.mostrada - olho).Magnitude
		local passo = if longe < 70 then 1 elseif longe < 130 then 3 else 8
		if (quadroN + n) % passo == 0 then
			local p = pose(x, anda, vel, t)
			if x.queda > 0.4 then -- estatelado, pernas e braços para o alto
				local b = math.sin(t * 14 + x.semente)
				p.eX, p.dX, p.pe, p.pd = 1.8 + b * 0.5, 1.8 - b * 0.5, 0.6 + b * 0.4, 0.6 - b * 0.4
			end
			aplicar(x, p, math.min(1, 16 * dt * passo))
		end
	end
end
function M.iniciar()
	local pasta = workspace:WaitForChild("Clientes")
	pasta.ChildAdded:Connect(entrou)
	pasta.ChildRemoved:Connect(function(m)
		bonecos[m] = nil
	end)
	for _, m in pasta:GetChildren() do
		entrou(m)
	end
	RunService.PreRender:Connect(quadro)
end
return M
