-- Galinhas fugidas do depósito: ciscam, correm de gente, botam ovo escorregadio. Agarre e leve ao galinheiro.
-- Cada galinha é um corpo físico simulado no servidor, que anda aos pulinhos.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Modelos = require(RS.Shared.Modelos)
local S = require(script.Parent.Parent.Contexto)
local R = Config.RECOMPENSA
local D = { id = "galinhas", nome = "GALINHAS À SOLTA", icone = "🐔", peso = 13, tensao = 2, antes = 2.5, prazo = 55, resta = 45, cada = 0.5, stats = { galinhas = true } }
local MAX = 12
local GEMA = Color3.fromRGB(255, 196, 40)
type Bicho = { m: Model, corpo: BasePart, vira: AlignOrientation, pulaEm: number, ovoEm: number }
local bichos: { Bicho } = {}
local granjaEm = math.huge -- próximo nascimento no modificador "galinhas"

local function rng()
	return S.Caos.rng
end
function D.soltar(pos: Vector3): Model?
	if #bichos >= MAX then
		return nil
	end
	local m = Modelos.galinha()
	local corpo = m.PrimaryPart :: BasePart
	-- a caixa de colisão é o próprio corpo; o resto é enfeite sem massa
	corpo.CanCollide = true
	corpo.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.9, 0, 10, 1)
	m:SetAttribute("Tipo", "Galinha")
	m:PivotTo(CFrame.new(pos.X, math.max(pos.Y, 0.6), pos.Z))
	local eixo = Instance.new("Attachment")
	eixo.Parent = corpo
	local vira = Instance.new("AlignOrientation")
	vira.Mode = Enum.OrientationAlignmentMode.OneAttachment
	vira.Attachment0 = eixo
	vira.MaxTorque = 1e5
	vira.Responsiveness = 25
	vira.CFrame = CFrame.Angles(0, rng():NextNumber(0, 6), 0)
	vira.Parent = corpo
	m:AddTag("Interativo")
	m.Parent = workspace.Soltos
	corpo:SetNetworkOwner(nil)
	local t = os.clock()
	table.insert(bichos, { m = m, corpo = corpo, vira = vira, pulaEm = t + rng():NextNumber(0, 0.5), ovoEm = t + rng():NextNumber(9, 18) })
	S.Caos.efeito("penas", corpo.Position)
	return m
end
local function tirar(i: number)
	local b = table.remove(bichos, i) :: Bicho
	b.m:Destroy()
end
-- Foge de quem está perto; sem perigo, cisca; longe da loja, volta.
local function rumo(pos: Vector3): (Vector3, boolean)
	for _, p in Players:GetPlayers() do
		local r = S.Interacao.raiz(p)
		local d = r and (pos - r.Position) * Vector3.new(1, 0, 1)
		if d and d.Magnitude < 9 and d.Magnitude > 0.1 then
			return (d.Unit + rng():NextUnitVector() * 0.5) * Vector3.new(1, 0, 1), true
		end
	end
	local i = Layout.interior
	if pos.X < i.x0 + 5 or pos.X > i.x1 - 5 or pos.Z < i.z0 + 4 or pos.Z > i.z1 - 7 then
		return (Vector3.new(0, 0, 9) - pos) * Vector3.new(1, 0, 1), false
	end
	return rng():NextUnitVector() * Vector3.new(1, 0, 1), false
end
function D.sempre(t: number)
	if t >= granjaEm then
		granjaEm = t + 18
		D.soltar(Vector3.new(rng():NextNumber(-9, 9), 1, -24))
	end
	for i = #bichos, 1, -1 do
		local b = bichos[i]
		local pos = b.corpo.Position
		if not b.m.Parent or pos.Y < -10 or math.abs(pos.X) > 72 or math.abs(pos.Z) > 108 then
			tirar(i)
			continue
		end
		if t >= b.pulaEm then
			local dir, medo = rumo(pos)
			if dir.Magnitude > 0.05 then
				dir = dir.Unit
				local v = if medo then 15 else 6
				b.corpo.AssemblyLinearVelocity = dir * v + Vector3.new(0, if medo then 20 else 12, 0)
				b.vira.CFrame = CFrame.lookAt(Vector3.zero, dir)
			end
			b.pulaEm = t + (if medo then rng():NextNumber(0.28, 0.45) else rng():NextNumber(0.6, 1.5))
		end
		if t >= b.ovoEm then
			b.ovoEm = t + rng():NextNumber(16, 28)
			if #S.Limpeza.pocas() < 6 then
				S.Limpeza.criarPoca(pos, GEMA, 1.3)
			end
		end
	end
end
function D.limpar()
	for i = #bichos, 1, -1 do
		tirar(i)
	end
	granjaEm = math.huge
end
function D.aoIniciarTurno(info)
	granjaEm = if info.mod == "galinhas" then os.clock() + 12 else math.huge
end
local function carregadas(): number
	local n = 0
	for _, p in Players:GetPlayers() do
		local c = S.Carga.get(p)
		n += if c and c.tipo == "galinha" then 1 else 0
	end
	return n
end
function D.texto(ev)
	return `Leve as galinhas ao galinheiro ({ev.sobra or 0} soltas)`
end
function D.pos()
	return if bichos[1] then bichos[1].corpo.Position + Vector3.new(0, 3, 0) else Layout.galinheiro + Vector3.new(0, 4, 0)
end
function D.pode()
	return #bichos <= 3
end
function D.avisar()
	S.Caos.efeito("penas", Layout.galinheiro + Vector3.new(0, 3, 0))
	S.Caos.aviso("Có... có... CÓ?!", "O galinheiro do depósito está quieto demais", "info", 2.4)
end
function D.comecar(ev)
	local n = math.min(3 + math.ceil(S.Caos.info().jogadores / 2), 7)
	for i = 1, n do
		D.soltar(Vector3.new((i - (n + 1) / 2) * 2.4, 1, -26 + i % 2 * 2))
	end
	ev.total = #bichos
	S.Caos.aviso("FUGA DAS GALINHAS!", "Agarre e devolva ao galinheiro no depósito", "caos", 4.5, "galinha")
	return true
end
function D.passo(ev)
	ev.sobra = #bichos + carregadas()
	ev.prog = math.clamp(1 - ev.sobra / math.max(ev.total, 1), 0, 1)
	return if ev.sobra == 0 then "ok" else nil
end
function D.terminar(ev, como)
	if como == "ok" then
		local quem = S.Caos.premiar(ev, 20, "galinhas")
		S.Caos.aviso("Granja sob controle!", if quem then `{quem} fala fluentemente galinhês` else nil, "bom", 3)
	elseif como == "falha" then
		S.Economia.reputacao(-3)
		S.Caos.aviso("As galinhas cansaram da loja", "Deixaram uma avaliação de duas estrelas", "ruim", 3)
		if granjaEm == math.huge then
			for i = #bichos, 1, -1 do
				S.Caos.efeito("penas", bichos[i].corpo.Position)
				tirar(i)
			end
		end
	end
end
D.interacoes = {
	Galinha = function(_, p, alvo)
		for i, b in bichos do
			if b.m == alvo then
				S.Caos.efeito("penas", b.corpo.Position)
				tirar(i)
				S.Carga.set(p, { tipo = "galinha" })
				return
			end
		end
	end,
	Galinheiro = function(_, p)
		S.Carga.set(p, nil)
		S.Economia.ganhar(p, R.galinha, "galinha", Layout.galinheiro + Vector3.new(0, 4, 0))
		S.Rodada.stat(p, "galinhas", 1)
		S.Caos.efeito("coracao", Layout.galinheiro + Vector3.new(0, 4, 0))
	end,
}
return D
