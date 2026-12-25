-- Todos os efeitos do contrato. Tudo é reciclado: partículas em 3 emissores por tipo, cacos e letreiros em filas com limite.
-- API: tocar(nome, pos?, dados?), flutuar(texto, pos, op?)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local Rede = require(RS.Shared.Rede)
local C = require(script.Parent.Parent.Contexto)
local M = {}
local eu = Players.LocalPlayer
local rng = Random.new()
local rgb = Color3.fromRGB
local AMARELO, VERMELHO, CREME, AZUL, VERDE = rgb(255, 210, 31), rgb(228, 38, 44), rgb(255, 246, 220), rgb(34, 38, 75), rgb(47, 163, 90)

-- ===== Partículas (texturas embutidas) =====
local TEX = "rbxasset://textures/particles/"
local FUMACA, BRILHO, FOGO = TEX .. "smoke_main.dds", TEX .. "sparkles_main.dds", TEX .. "fire_main.dds"
local ESFERA = Vector2.new(180, 180)
local PARTICULAS: { [string]: { [string]: any } } = {
	poeira = { Texture = FUMACA, Color = ColorSequence.new(rgb(240, 228, 200)), Size = NumberSequence.new(0.9, 3), Transparency = NumberSequence.new(0.45, 1), Lifetime = NumberRange.new(0.4, 0.9), Speed = NumberRange.new(5, 11), Drag = 5, Acceleration = Vector3.new(0, 2, 0) },
	fumaca = { Texture = FUMACA, Color = ColorSequence.new(rgb(84, 82, 92)), Size = NumberSequence.new(1.2, 4.5), Transparency = NumberSequence.new(0.35, 1), Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(2, 5), Drag = 1, Acceleration = Vector3.new(0, 5, 0) },
	vapor = { Texture = FUMACA, Color = ColorSequence.new(rgb(255, 255, 255)), Size = NumberSequence.new(0.6, 2.4), Transparency = NumberSequence.new(0.5, 1), Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(2, 5), Drag = 2, Acceleration = Vector3.new(0, 7, 0) },
	respingo = { Texture = FUMACA, Color = ColorSequence.new(rgb(170, 222, 255)), Size = NumberSequence.new(0.4, 1.6), Transparency = NumberSequence.new(0.45, 1), Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(4, 9), Drag = 3 },
	faisca = { Texture = BRILHO, Color = ColorSequence.new(rgb(255, 240, 150), rgb(255, 120, 20)), Size = NumberSequence.new(0.55, 0), Transparency = NumberSequence.new(0), Lifetime = NumberRange.new(0.2, 0.6), Speed = NumberRange.new(12, 26), Drag = 1, Acceleration = Vector3.new(0, -70, 0), LightEmission = 1 },
	brilho = { Texture = BRILHO, Color = ColorSequence.new(AMARELO, rgb(255, 255, 255)), Size = NumberSequence.new(0.9, 0), Transparency = NumberSequence.new(0, 0.4), Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(4, 10), Drag = 3, LightEmission = 0.8 },
	fogo = { Texture = FOGO, Color = ColorSequence.new(rgb(255, 200, 90), rgb(230, 60, 20)), Size = NumberSequence.new(1.6, 0.2), Transparency = NumberSequence.new(0.1, 1), Lifetime = NumberRange.new(0.4, 0.9), Speed = NumberRange.new(2, 6), Acceleration = Vector3.new(0, 8, 0), LightEmission = 0.7 },
}
local emissores: { [string]: { i: number, fila: { { lugar: Attachment, p: ParticleEmitter } } } } = {}
local function emitir(nome: string, pos: Vector3, n: number)
	local e = emissores[nome]
	e.i = e.i % #e.fila + 1
	local x = e.fila[e.i]
	x.lugar.Position = pos -- o Terrain fica na origem, então local = mundo
	x.p:Emit(math.ceil(n))
end

-- ===== Cacos: pecinhas com voo próprio (papel, vidro, penas, moedas, casca de melancia) =====
type Estilo = { forma: Enum.PartType, tam: Vector3, cores: { Color3 }, material: Enum.Material?, transp: number?, sobe: NumberRange, abre: number, raio: number?, grav: number, arrasto: number, vida: number, flutua: number?, giro: number }
local ESTILOS: { [string]: Estilo } = {
	papel = { forma = Enum.PartType.Block, tam = Vector3.new(0.36, 0.05, 0.24), cores = { AMARELO, VERMELHO, CREME, VERDE, rgb(80, 150, 235) }, sobe = NumberRange.new(14, 32), abre = 13, grav = 26, arrasto = 1.8, vida = 2.6, flutua = 3, giro = 10 },
	vidro = { forma = Enum.PartType.Wedge, tam = Vector3.new(0.06, 0.45, 0.5), cores = { rgb(200, 235, 255), rgb(235, 250, 255) }, material = Enum.Material.Glass, transp = 0.35, sobe = NumberRange.new(8, 24), abre = 13, grav = 90, arrasto = 0.3, vida = 1.2, giro = 13 },
	gota = { forma = Enum.PartType.Ball, tam = Vector3.new(0.3, 0.3, 0.3), cores = { rgb(120, 200, 255), rgb(190, 230, 255) }, transp = 0.25, sobe = NumberRange.new(8, 22), abre = 8, grav = 85, arrasto = 0.3, vida = 0.8, giro = 0 },
	pena = { forma = Enum.PartType.Block, tam = Vector3.new(0.2, 0.05, 0.62), cores = { rgb(255, 255, 255), CREME, rgb(240, 226, 196) }, sobe = NumberRange.new(9, 18), abre = 9, grav = 9, arrasto = 3, vida = 2.4, flutua = 5, giro = 3 },
	moeda = { forma = Enum.PartType.Cylinder, tam = Vector3.new(0.12, 0.6, 0.6), cores = { rgb(255, 200, 40), AMARELO }, sobe = NumberRange.new(22, 36), abre = 7, grav = 95, arrasto = 0.2, vida = 1.1, giro = 14 },
	casca = { forma = Enum.PartType.Wedge, tam = Vector3.new(0.8, 0.9, 1.1), cores = { rgb(48, 140, 62), rgb(112, 190, 88), rgb(240, 70, 80), rgb(228, 50, 66) }, sobe = NumberRange.new(20, 48), abre = 24, raio = 2, grav = 90, arrasto = 0.3, vida = 1.9, giro = 9 },
	polpa = { forma = Enum.PartType.Ball, tam = Vector3.new(0.55, 0.55, 0.55), cores = { rgb(240, 70, 80), rgb(255, 110, 110), rgb(40, 30, 34) }, sobe = NumberRange.new(14, 40), abre = 20, raio = 1.6, grav = 80, arrasto = 0.4, vida = 1.5, giro = 0 },
}
local MAX_CACOS = 120
local LONGE = CFrame.new(0, 5000, 0)
type Caco = { peca: Part, pos: Vector3, vel: Vector3, rot: CFrame, giro: Vector3, nasceu: number, vida: number, fase: number, e: Estilo }
local ativos: { Caco }, livres: { Caco } = {}, {}
local movidas: { BasePart }, destinos: { CFrame } = {}, {}
local voo: RBXScriptConnection? = nil
local function voar(dt: number)
	local agora = os.clock()
	table.clear(movidas)
	table.clear(destinos)
	for i = #ativos, 1, -1 do
		local c, cf = ativos[i], LONGE
		local k = (agora - c.nasceu) / c.vida
		if k >= 1 then
			table.remove(ativos, i)
			table.insert(livres, c)
		else
			c.vel = (c.vel - Vector3.new(0, c.e.grav * dt, 0)) * math.max(0, 1 - c.e.arrasto * dt)
			local pos = c.pos + c.vel * dt
			if c.e.flutua then
				pos += Vector3.new(math.sin(agora * 5 + c.fase), 0, math.cos(agora * 4.3 + c.fase)) * (c.e.flutua * dt)
			end
			if pos.Y < 0.12 and c.vel.Y < 0 then -- piso em Y=0
				pos = Vector3.new(pos.X, 0.12, pos.Z)
				c.vel = Vector3.new(c.vel.X * 0.5, -c.vel.Y * 0.35, c.vel.Z * 0.5)
			end
			c.pos = pos
			c.rot *= CFrame.Angles(c.giro.X * dt, c.giro.Y * dt, c.giro.Z * dt)
			cf = CFrame.new(pos) * c.rot
			if k > 0.75 then
				c.peca.Size = c.e.tam * math.max(0.06, (1 - k) * 4)
			end
		end
		table.insert(movidas, c.peca)
		table.insert(destinos, cf)
	end
	workspace:BulkMoveTo(movidas, destinos, Enum.BulkMoveMode.FireCFrameChanged)
	if #ativos == 0 and voo then
		voo:Disconnect()
		voo = nil
	end
end
local function sorteio(): number
	return rng:NextNumber(-1, 1)
end
local function soltar(nome: string, pos: Vector3, n: number)
	local e = ESTILOS[nome]
	if GuiService.ReducedMotionEnabled then
		n *= 0.4
	end
	for _ = 1, math.ceil(n) do
		local c = table.remove(livres) or table.remove(ativos, 1)
		if not c then
			return -- ainda aquecendo
		end
		local ang, aberto = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0.25, 1) * e.abre
		c.e = e
		c.pos = pos + Vector3.new(sorteio(), sorteio(), sorteio()) * (e.raio or 0.4)
		c.vel = Vector3.new(math.cos(ang) * aberto, rng:NextNumber(e.sobe.Min, e.sobe.Max), math.sin(ang) * aberto)
		c.rot = CFrame.Angles(sorteio() * 3, sorteio() * 3, sorteio() * 3)
		c.giro = Vector3.new(sorteio(), sorteio(), sorteio()) * e.giro
		c.nasceu, c.vida, c.fase = os.clock(), e.vida * rng:NextNumber(0.75, 1.1), rng:NextNumber(0, 6)
		c.peca.Shape = e.forma
		c.peca.Size = e.tam
		c.peca.Material = e.material or Enum.Material.SmoothPlastic
		c.peca.Transparency = e.transp or 0
		c.peca.Color = e.cores[rng:NextInteger(1, #e.cores)]
		table.insert(ativos, c)
	end
	if not voo then
		voo = RunService.Heartbeat:Connect(voar)
	end
end

-- ===== Letreiros que sobem e somem (ganhos, onomatopeias, corações) =====
type Letreiro = { lugar: Attachment, gui: BillboardGui, texto: TextLabel, borda: UIStroke, escala: UIScale }
local letreiros: { Letreiro } = {}
local vezLetreiro = 0
type OpTexto = { cor: Color3?, tam: number?, sobe: number?, vida: number?, giro: number? }
function M.flutuar(texto: string, pos: Vector3, op: OpTexto?)
	if #letreiros == 0 then
		return
	end
	local o: OpTexto = op or {}
	vezLetreiro = vezLetreiro % #letreiros + 1
	local l = letreiros[vezLetreiro]
	local vida, tam = o.vida or 1.1, o.tam or 1
	l.lugar.Position = pos
	l.gui.Size = UDim2.new(7 * tam, 90, 1.1 * tam, 14)
	l.gui.StudsOffsetWorldSpace = Vector3.zero
	l.gui.Enabled = true
	l.texto.Text = texto
	l.texto.TextColor3 = o.cor or AMARELO
	l.texto.Rotation = o.giro or sorteio() * 6
	l.texto.TextTransparency = 0
	l.borda.Transparency = 0
	l.escala.Scale = 0.3
	TweenService:Create(l.escala, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(l.gui, TweenInfo.new(vida, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = Vector3.new(0, o.sobe or 2.6, 0) }):Play()
	local some = TweenInfo.new(vida * 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, vida * 0.65)
	TweenService:Create(l.borda, some, { Transparency = 1 }):Play()
	local fim = TweenService:Create(l.texto, some, { TextTransparency = 1 })
	fim.Completed:Once(function(como)
		if como == Enum.PlaybackState.Completed then -- cancelado = o letreiro já foi reaproveitado
			l.gui.Enabled = false
		end
	end)
	fim:Play()
end

-- ===== Contrato =====
local function som(nome: string, pos: Vector3?, op: any?)
	if C.Audio then
		C.Audio.tocar(nome, pos, op)
	end
end
local function impacto(forca: number, pos: Vector3?)
	if C.Camera then
		C.Camera.tremer(forca, pos)
		C.Camera.vibrar(forca * C.Camera.perto(pos), 0.1 + forca * 0.2)
	end
end
local function aqui(): Vector3
	local char = eu.Character
	if char then
		return char:GetPivot().Position
	end
	return workspace.CurrentCamera.CFrame.Position
end
local function um(lista: { string }): string
	return lista[rng:NextInteger(1, #lista)]
end
local function enxame(simbolo: string, pos: Vector3, n: number, cor: Color3?)
	for i = 1, n do
		task.delay((i - 1) * 0.12, M.flutuar, simbolo, pos + Vector3.new(sorteio() * 1.2, sorteio() * 0.4, sorteio() * 1.2), { cor = cor, tam = 0.9, sobe = 3, vida = 1.2, giro = sorteio() * 18 })
	end
end
local EFEITOS: { [string]: (Vector3, any, boolean) -> () } = {
	confete = function(pos, _, semLugar)
		if semLugar then
			for _ = 1, 5 do -- chuva em volta de quem comemora
				soltar("papel", pos + Vector3.new(sorteio() * 9, 5, sorteio() * 9), 13)
			end
		else
			soltar("papel", pos, 36)
		end
		emitir("brilho", pos, 14)
	end,
	compra = function(pos)
		soltar("papel", pos + Vector3.new(0, 2, 0), 18)
		emitir("brilho", pos, 20)
		som("compra")
	end,
	abrirLoja = function()
		som("abrir")
	end,
	cesta = function(pos, d)
		local dist = math.floor((tonumber(d.dist) or 0) + 0.5)
		local k = math.clamp(dist / 30, 0.2, 1)
		soltar("papel", pos, 14 + 24 * k)
		emitir("brilho", pos, 10 + 14 * k)
		M.flutuar(if dist >= 25 then "CESTAÇA!" else "CESTA!", pos + Vector3.new(0, 1.6, 0), { tam = 1.3 + k * 0.8, vida = 1.6, sobe = 3.4 })
		if dist > 0 then
			M.flutuar(`{dist} metros`, pos + Vector3.new(0, 0.4, 0), { cor = CREME, tam = 0.9, vida = 1.6, sobe = 3.2 })
		end
		som("cesta", pos, { pitch = 0.95 + k * 0.2 })
	end,
	poeira = function(pos)
		emitir("poeira", pos, 10)
	end,
	batida = function(pos, d)
		local f = math.clamp(tonumber(d.forca) or 0.5, 0.15, 1)
		emitir("poeira", pos, 6 + 12 * f)
		emitir("brilho", pos, 5 * f)
		if f > 0.45 then
			M.flutuar(um({ "CRÁS!", "PAF!", "BONC!", "TÓIN!" }), pos + Vector3.new(0, 1.5, 0), { cor = CREME, tam = 0.9 + f * 0.6 })
		end
		impacto(f * 0.55, pos)
		som("batida", pos, { volume = 0.5 + f * 0.6, pitch = 1.25 - f * 0.35 })
	end,
	vidro = function(pos)
		soltar("vidro", pos, 16)
		impacto(0.2, pos)
		som("vidro", pos)
	end,
	faisca = function(pos)
		emitir("faisca", pos, 16)
		som("faisca", pos)
	end,
	fumaca = function(pos)
		emitir("fumaca", pos, 14)
		emitir("fogo", pos, 6)
	end,
	agua = function(pos)
		soltar("gota", pos, 12)
		emitir("respingo", pos, 9)
		som("agua", pos)
	end,
	penas = function(pos)
		soltar("pena", pos, 11)
		if rng:NextNumber() < 0.6 then
			M.flutuar(um({ "PÓ PÓ PÓ!", "CÓ-CÓ!", "POOOÓ!" }), pos + Vector3.new(0, 1.6, 0), { cor = CREME })
		end
		som("galinha", pos)
	end,
	dinheiro = function(pos, d)
		soltar("moeda", pos, math.clamp((tonumber(d.valor) or 20) / 8, 3, 14))
		emitir("brilho", pos, 6)
		som("moeda", pos)
	end,
	coracao = function(pos)
		enxame("❤️", pos, 3)
		som("coracao", pos)
	end,
	raiva = function(pos)
		enxame("💢", pos, 3)
		emitir("fumaca", pos, 3)
		som("raiva", pos)
	end,
	bip = function(pos)
		emitir("brilho", pos, 3)
		som("bip", pos)
		if C.Maos then
			C.Maos.gestoPerto("bipar", pos)
		end
	end,
	bipErro = function(pos)
		M.flutuar("✖", pos, { cor = VERMELHO, tam = 1.2, vida = 0.7, giro = 0 })
		som("bipErro", pos)
	end,
	gaveta = function(pos)
		soltar("moeda", pos, 4)
		som("gaveta", pos)
	end,
	pancada = function(pos)
		emitir("brilho", pos, 8)
		emitir("poeira", pos, 5)
		M.flutuar(um({ "PÁ!", "TUM!", "PIMBA!", "TOMA!", "POU!" }), pos + Vector3.new(0, 1, 0), { cor = VERMELHO, tam = 1.4, vida = 0.8 })
		impacto(0.35, pos)
		som("pancada", pos)
	end,
	apagao = function(_, d)
		impacto(0.3)
		som(if d.ligado then "apagao" else "energia")
	end,
	telefone = function(pos)
		M.flutuar("TRIM TRIM!", pos + Vector3.new(0, 1.4, 0), { cor = VERMELHO })
		som("telefone", pos)
	end,
	buzina = function(pos)
		M.flutuar("FOM FOM!", pos + Vector3.new(0, 5, 0), { tam = 2.2, vida = 1.4 })
		som("buzina", pos)
	end,
	melanciaBate = function(pos)
		emitir("poeira", pos, 18)
		M.flutuar(um({ "BUM!", "TUMP!", "CATAPLÁU!" }), pos + Vector3.new(0, 2, 0), { cor = VERDE, tam = 1.6 })
		impacto(0.6, pos)
		som("melanciaBate", pos)
	end,
	melanciaQuebra = function(pos)
		soltar("casca", pos, 18)
		soltar("polpa", pos, 24)
		emitir("respingo", pos, 16)
		M.flutuar("SPLASH!", pos + Vector3.new(0, 2.5, 0), { cor = VERMELHO, tam = 2.4, vida = 1.6 })
		impacto(0.85, pos)
		som("melanciaQuebra", pos)
	end,
	ploc = function(pos)
		emitir("poeira", pos, 4)
		som("ploc", pos)
	end,
	alarme = function(pos)
		enxame("🚨", pos + Vector3.new(0, 1.5, 0), 2)
		som("alarme", pos)
	end,
	porta = function(pos)
		som("porta", pos)
	end,
	forno = function(pos)
		emitir("vapor", pos, 12)
		som("forno", pos)
	end,
	som = function(pos, d, semLugar)
		if type(d.nome) == "string" then
			som(d.nome, if semLugar then nil else pos)
		end
	end,
}
function M.tocar(nome: string, pos: Vector3?, dados: any?)
	local f = EFEITOS[nome]
	if f then
		local lugar = if typeof(pos) == "Vector3" then pos else nil
		f(lugar or aqui(), if type(dados) == "table" then dados else {}, lugar == nil)
	end
end
local empilha, ultimoGanho = 0, 0
local function ganho(valor: any, _motivo: any, pos: any)
	if type(valor) ~= "number" then
		return
	end
	local agora = os.clock()
	empilha = if agora - ultimoGanho < 0.45 then (empilha + 1) % 5 else 0
	ultimoGanho = agora
	local lugar = (if typeof(pos) == "Vector3" then pos else aqui() + Vector3.new(0, 2.6, 0)) + Vector3.new(0, 0.8 + empilha * 0.9, 0)
	M.flutuar(`+{valor}`, lugar, { cor = if valor >= 40 then AMARELO else rgb(150, 240, 130), tam = 0.95 + math.clamp(valor / 80, 0, 0.8), vida = 1.2, giro = -4 })
	if valor >= 40 then
		soltar("moeda", lugar, math.clamp(valor / 10, 4, 12))
	end
	som("moeda", nil, { pitch = 1 + empilha * 0.08 })
end

local function aquecer()
	for nome, props in PARTICULAS do
		local fila = {}
		for _ = 1, 3 do
			local lugar = Instance.new("Attachment")
			lugar.Name = "Fx_" .. nome
			local p = Instance.new("ParticleEmitter")
			p.Enabled = false
			p.SpreadAngle = ESFERA
			p.Rotation = NumberRange.new(0, 360)
			p.RotSpeed = NumberRange.new(-90, 90)
			for k, v in props do
				(p :: any)[k] = v
			end
			p.Parent = lugar
			lugar.Parent = workspace.Terrain
			table.insert(fila, { lugar = lugar, p = p })
		end
		emissores[nome] = { i = 0, fila = fila }
	end
	local tela = Instance.new("Folder")
	tela.Name = "Letreiros"
	tela.Parent = eu:WaitForChild("PlayerGui")
	for i = 1, 18 do
		local lugar = Instance.new("Attachment")
		lugar.Name = "Letreiro"
		lugar.Parent = workspace.Terrain
		local gui = Instance.new("BillboardGui")
		gui.Name = "Letreiro" .. i
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.ResetOnSpawn = false
		gui.MaxDistance = 140
		gui.Enabled = false
		gui.Adornee = lugar
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5, 0.5)
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.LuckiestGuy
		t.TextScaled = true
		local borda = Instance.new("UIStroke")
		borda.Color = AZUL
		borda.Thickness = 3
		borda.Parent = t
		local escala = Instance.new("UIScale")
		escala.Parent = t
		t.Parent = gui
		gui.Parent = tela
		table.insert(letreiros, { lugar = lugar, gui = gui, texto = t, borda = borda, escala = escala })
	end
	local pasta = Instance.new("Folder")
	pasta.Name = "Cacos"
	pasta.Parent = workspace
	for i = 1, MAX_CACOS do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = LONGE
		p.Parent = pasta
		table.insert(livres, { peca = p, pos = Vector3.zero, vel = Vector3.zero, rot = CFrame.identity, giro = Vector3.zero, nasceu = 0, vida = 1, fase = 0, e = ESTILOS.papel })
		if i % 30 == 0 then
			task.wait()
		end
	end
end
function M.iniciar()
	task.spawn(aquecer)
	Rede.remoto("Efeito").OnClientEvent:Connect(M.tocar)
	Rede.remoto("Ganho").OnClientEvent:Connect(ganho)
end
return M
