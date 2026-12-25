-- Mãos de todos os jogadores: desenha a carga (atributo Carga) e dobra os braços por cima da animação padrão.
-- Mãos na alça do carrinho também são daqui: usa AlcaE/AlcaD do carrinho cujo Dono é o jogador.
-- Cada pose é só o lugar das palmas no espaço do tronco; ombro e cotovelo saem por cinemática inversa, em R15 e R6.
-- API: gesto(jogador, nome), gestoPerto(nome, pos), esforco(ligado)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local CargaS = require(RS.Shared.Carga)
local Cosmeticos = require(RS.Shared.Cosmeticos)
local Modelos = require(RS.Shared.Modelos)
local C = require(script.Parent.Parent.Contexto)
local M = {}
local eu = Players.LocalPlayer
local V = Vector3.new
local FRENTE = V(0, 0, -1)
local LONGE = 150 -- studs da câmera além dos quais ninguém ganha pose

-- As duas juntas que um avatar atual pode ter; as duas aceitam .Transform.
type Junta = { j: any, c0: CFrame, c1: CFrame }
type Braco = { ombro: Junta, cotovelo: Junta?, base: Vector3, a: number, b: number, r1: CFrame, r2: CFrame, fora: number }
type Mao = { pos: Vector3, peso: number }
type Estado = {
	char: Model?, tronco: BasePart?, hum: Humanoid?, D: Braco?, E: Braco?, tentar: number,
	maoD: Mao, maoE: Mao,
	texto: string, carga: CargaS.Carga?, objeto: Model?, solda: Weld?, entrou: number,
	gesto: string?, desde: number, esforco: boolean, carro: Model?, procura: number,
}
local estados: { [Player]: Estado } = {}

-- ===== Esqueleto =====
-- Base ortonormal de um osso: aponta para `u` (em repouso, para baixo) com a frente do braço virada para `f`.
local function eixo(u: Vector3, f: Vector3): CFrame
	local y = -u.Unit
	local z = y * f:Dot(y) - f
	z = if z.Magnitude > 1e-3 then z.Unit else y:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix(Vector3.zero, y:Cross(z), y, z)
end
local function ler(j: any): Junta?
	if not j then
		return nil
	elseif j:IsA("Motor6D") then
		return { j = j, c0 = j.C0, c1 = j.C1 }
	end
	local a0, a1 = j.Attachment0, j.Attachment1
	return if a0 and a1 then { j = j, c0 = a0.CFrame, c1 = a1.CFrame } else nil
end
local function lerBraco(juntas: { [string]: Instance }, lado: string): Braco?
	local fora = if lado == "Right" then 1 else -1
	local ombro, cotovelo, punho = ler(juntas[lado .. "Shoulder"]), ler(juntas[lado .. "Elbow"]), ler(juntas[lado .. "Wrist"])
	if ombro and cotovelo and punho then
		local va = cotovelo.c0.Position - ombro.c1.Position
		local vb = punho.c0.Position - cotovelo.c1.Position - punho.c1.Position
		return { ombro = ombro, cotovelo = cotovelo, base = ombro.c0.Position, a = va.Magnitude, b = vb.Magnitude, r1 = eixo(va, FRENTE):Inverse(), r2 = eixo(vb, FRENTE):Inverse(), fora = fora }
	end
	local r6 = ler(juntas[lado .. " Shoulder"])
	if r6 then
		local va = V(0, -0.9, 0) - r6.c1.Position
		return { ombro = r6, base = r6.c0.Position, a = va.Magnitude, b = 0, r1 = eixo(va, FRENTE):Inverse(), r2 = CFrame.identity, fora = fora }
	end
	return nil
end
local function lerCorpo(p: Player, s: Estado): boolean
	local char = p.Character
	local tronco = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not tronco or not hum then
		return false
	end
	local juntas: { [string]: Instance } = {}
	for _, d in char:GetDescendants() do
		if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			juntas[d.Name] = d
		end
	end
	s.D, s.E = lerBraco(juntas, "Right"), lerBraco(juntas, "Left")
	s.char, s.tronco, s.hum = char, tronco, hum
	return s.D ~= nil and s.E ~= nil
end
local function girar(j: Junta, giro: CFrame, peso: number)
	j.j.Transform = j.j.Transform:Lerp(j.c0.Rotation:Inverse() * giro * j.c1.Rotation, peso)
end
-- Leva a palma até `alvo` (espaço do tronco). O cotovelo cai para baixo e para fora.
local function alcancar(b: Braco, alvo: Vector3, peso: number)
	local v = alvo - b.base
	local dir = if v.Magnitude > 1e-3 then v.Unit else -Vector3.yAxis
	local polo = V(b.fora * 0.7, -1, 0.35)
	local lado = polo - dir * polo:Dot(dir)
	lado = if lado.Magnitude > 1e-3 then lado.Unit else V(b.fora, 0, 0)
	if not b.cotovelo then
		girar(b.ombro, eixo(dir, -lado) * b.r1, peso)
		return
	end
	local d = math.clamp(v.Magnitude, math.abs(b.a - b.b) + 0.05, b.a + b.b - 0.02)
	local c = math.clamp((b.a * b.a + d * d - b.b * b.b) / (2 * b.a * d), -1, 1)
	local braco = dir * (b.a * c) + lado * (b.a * math.sqrt(1 - c * c))
	local e1 = eixo(braco, -lado)
	local y = (braco - dir * d).Unit
	local e2 = CFrame.fromMatrix(Vector3.zero, e1.XVector, y, e1.XVector:Cross(y))
	local g1, g2 = e1 * b.r1, e2 * b.r2
	girar(b.ombro, g1, peso)
	girar(b.cotovelo, g1:Inverse() * g2, peso)
end

-- ===== Poses =====
local function arco(t: number): number
	return math.sin(math.clamp(t, 0, 1) * math.pi)
end
local function espelho(v: Vector3): Vector3
	return V(-v.X, v.Y, v.Z)
end
-- Gestos de mão vazia: duração e palmas (direita, esquerda) em t de 0 a 1. Com carga na mão, o gesto só empurra a carga.
local GESTOS: { [string]: { dur: number, f: (number) -> (Vector3, Vector3?) } } = {
	repor = { dur = 0.34, f = function(t)
		local v = V(0.75, -0.3 + 0.7 * arco(t), -1.05 - 0.55 * arco(t))
		return v, espelho(v)
	end },
	pegar = { dur = 0.3, f = function(t)
		local v = V(0.6, -0.2 - 0.7 * arco(t), -1 - 0.4 * arco(t))
		return v, espelho(v)
	end },
	arremesso = { dur = 0.38, f = function(t)
		local v = V(0.8, -0.2 + 1.4 * arco(t), -1.1 - 0.4 * arco(t))
		return v, espelho(v)
	end },
	usar = { dur = 0.32, f = function(t)
		return V(0.35, 0.3, -0.9 - 0.7 * arco(t))
	end },
	pancada = { dur = 0.38, f = function(t) -- arma devagar, desce de uma vez
		if t < 0.55 then
			return V(0.8, 0.3 + 1.4 * t / 0.55, -0.4)
		end
		local d = (t - 0.55) / 0.45
		return V(0.4, 1.7 - 1.6 * d, -0.4 - 1.2 * d)
	end },
	bipar = { dur = 0.28, f = function(t)
		return V(0.95 - 1.3 * t, 0.2 + 0.15 * arco(t), -1.3), V(-0.65, 0.05, -1.2)
	end },
	esfregar = { dur = 0.42, f = function()
		return V(0.5, -0.3, -1.2)
	end },
}
-- Onde fica o pivô da carga e as duas palmas. `tz` = meia espessura do tronco; `esfrega` = 0..1 do vaivém.
local CX = Modelos.CAIXA
local CARREGA: { [string]: (tz: number, agora: number, esfrega: number) -> (CFrame, Vector3, Vector3) } = {
	caixa = function(tz)
		local mao = V(CX.X / 2 + 0.05, -0.6, -tz - 0.55)
		return CFrame.new(0, -0.2, -tz - 0.1 - CX.Z / 2), mao, espelho(mao)
	end,
	item = function(tz, agora)
		local mao = V(0.56, -0.35, -tz - 0.75)
		return CFrame.new(0, -0.75, -tz - 0.8) * CFrame.Angles(0, math.sin(agora * 2) * 0.08, 0), mao, espelho(mao)
	end,
	galinha = function(tz, agora) -- ela não concorda com isso
		local surto = math.max(0, math.sin(agora * 1.3)) * 0.22
		local mao = V(0.66, -0.15, -tz - 0.85)
		return CFrame.new(0, -1.1 + surto * 0.4 * math.sin(agora * 23), -tz - 0.95) * CFrame.Angles(surto * math.sin(agora * 19), surto * math.sin(agora * 27), 0), mao, espelho(mao)
	end,
	esfregao = function(tz, _, esfrega)
		local vai = math.sin(esfrega * math.pi * 2)
		local cf = CFrame.new(0.3, -0.05, -tz - 0.75) * CFrame.Angles(math.rad(33) + vai * 0.2, vai * 0.25, math.rad(-10))
		return cf, cf * V(0, 0.35, 0), cf * V(0, -0.75, 0)
	end,
}

-- ===== Carga desenhada =====
local function largarObjeto(s: Estado)
	if s.objeto then
		s.objeto:Destroy()
	end
	s.objeto, s.solda = nil, nil
end
local function desenharCarga(p: Player, s: Estado)
	largarObjeto(s)
	local c, tronco = s.carga, s.tronco
	if not c or not tronco or not CARREGA[c.tipo] then
		return
	end
	local m: Model
	if c.tipo == "caixa" then
		m = Modelos.caixa(c.produto :: string, c.qtd or 0)
	elseif c.tipo == "item" then
		m = Modelos.produto(c.produto :: string)
	elseif c.tipo == "galinha" then
		m = Modelos.galinha()
	else
		local f = Cosmeticos.porId[p:GetAttribute("Ferramenta") or ""] or Cosmeticos.porId.f_padrao
		m = Modelos.esfregao(f.cor)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, true
		end
	end
	local raiz = m.PrimaryPart :: BasePart
	local w = Instance.new("Weld")
	w.Name = "SoldaCarga"
	w.Part0, w.Part1 = tronco, raiz
	w.C0 = CARREGA[c.tipo](tronco.Size.Z / 2, 0, 0)
	w.C1 = raiz.PivotOffset
	w.Parent = raiz
	m.Name = "CargaVisual"
	m.Parent = s.char
	s.objeto, s.solda = m, w
end
local function mudouCarga(p: Player, s: Estado)
	local texto = p:GetAttribute("Carga") or ""
	if texto == s.texto then
		return
	end
	local antes, depois = s.carga, CargaS.ler(texto)
	s.texto, s.carga = texto, depois
	local novidade = not antes or not depois or antes.tipo ~= depois.tipo or antes.produto ~= depois.produto
	if novidade then
		s.entrou = os.clock()
	end
	lerCorpo(p, s)
	desenharCarga(p, s)
	-- Os outros não avisam o que fizeram: o gesto sai da mudança da carga.
	if p ~= eu then
		M.gesto(p, if depois and novidade then "pegar" else "repor")
	end
	if s.tronco and C.Audio and novidade then
		C.Audio.tocar(if depois then "pegar" else "largar", s.tronco.Position)
	end
end

-- ===== API =====
function M.gesto(p: Player, nome: string)
	local s = estados[p]
	if s and GESTOS[nome] then
		s.gesto, s.desde = nome, os.clock()
	end
end
local function maisPerto(pos: Vector3, raio: number, serve: (Player) -> boolean): Player?
	local melhor, menor = nil, raio
	for p, s in estados do
		local d = if s.tronco and serve(p) then (s.tronco.Position - pos).Magnitude else math.huge
		if d < menor then
			melhor, menor = p, d
		end
	end
	return melhor
end
-- Quem estiver operando o caixa mais perto de `pos` faz o gesto.
function M.gestoPerto(nome: string, pos: Vector3)
	local p = maisPerto(pos, 14, function(p)
		return p:GetAttribute("Caixa") ~= nil
	end)
	if p then
		M.gesto(p, nome)
	end
end
function M.esforco(ligado: boolean)
	if estados[eu] then
		estados[eu].esforco = ligado
	end
end

-- ===== Quadro a quadro =====
local function carrinhoDe(p: Player, s: Estado, agora: number): Model?
	if s.carro and s.carro.Parent and s.carro:GetAttribute("Dono") == p.UserId then
		return s.carro
	end
	s.carro = nil
	if agora >= s.procura then
		s.procura = agora + 0.25
		for _, i in CollectionService:GetTagged("Interativo") do
			if i:GetAttribute("Dono") == p.UserId and i:IsA("Model") then
				s.carro = i
				break
			end
		end
	end
	return s.carro
end
local function alca(carro: Model, nome: string, tronco: BasePart): Vector3?
	local base = carro.PrimaryPart
	local a = base and base:FindFirstChild(nome)
	return if a and a:IsA("Attachment") then tronco.CFrame:PointToObjectSpace(a.WorldPosition) else nil
end
local function mover(m: Mao, b: Braco, alvo: Vector3?, dt: number)
	local antes = m.peso
	m.peso += ((if alvo then 1 else 0) - m.peso) * (1 - math.exp(-16 * dt))
	if alvo then
		m.pos = if antes < 0.05 then alvo else m.pos:Lerp(alvo, 1 - math.exp(-24 * dt))
	end
	if m.peso > 0.02 then
		alcancar(b, m.pos, m.peso)
	elseif antes > 0.02 then -- acabou: devolve as juntas para a animação
		m.peso = 0
		b.ombro.j.Transform = CFrame.identity
		if b.cotovelo then
			b.cotovelo.j.Transform = CFrame.identity
		end
	end
end
local function posar(p: Player, s: Estado, agora: number, dt: number)
	local tronco, hum = s.tronco :: BasePart, s.hum :: Humanoid
	local g = if s.gesto then GESTOS[s.gesto] else nil
	local t = if g then (agora - s.desde) / g.dur else 1
	if t >= 1 then
		s.gesto, g = nil, nil
	end
	local d: Vector3?, e: Vector3? = nil, nil
	if hum.Health <= 0 then
		d, e = nil, nil
	elseif p == eu and hum.PlatformStand then -- caindo: braço para tudo que é lado
		d = V(1.4, 1.1 + math.sin(agora * 21) * 0.5, -0.3)
		e = V(-1.4, 1.1 + math.cos(agora * 18) * 0.5, -0.3)
	elseif p:GetAttribute("Empurrando") then
		local carro = carrinhoDe(p, s, agora)
		d = carro and alca(carro, "AlcaD", tronco) or V(0.85, -0.1, -1.4)
		e = carro and alca(carro, "AlcaE", tronco) or V(-0.85, -0.1, -1.4)
	elseif s.carga and s.solda then
		local esfrega = if g and s.gesto == "esfregar" then t else 0
		local cf
		cf, d, e = CARREGA[s.carga.tipo](tronco.Size.Z / 2, agora, esfrega)
		local desvio = if g and esfrega == 0 then V(0, 0.4, -0.55) * arco(t) else Vector3.zero
		local chega = (agora - s.entrou) / 0.24
		if chega < 1 then -- pulinho ao pegar
			desvio += V(0, -1.1, 0.2) * (1 - TweenService:GetValue(math.max(0, chega), Enum.EasingStyle.Back, Enum.EasingDirection.Out))
		end
		d, e = (d :: Vector3) + desvio, (e :: Vector3) + desvio
		s.solda.C0 = cf + desvio
	elseif g then
		d, e = g.f(t)
	elseif s.esforco then
		local treme = math.sin(agora * 40) * 0.05
		d, e = V(0.7, 0.3 + treme, -1.45), V(-0.7, 0.3 - treme, -1.45)
	elseif p:GetAttribute("Caixa") ~= nil then
		d, e = V(0.7, 0.05, -1.2), V(-0.7, 0.05, -1.2)
	end
	mover(s.maoD, s.D :: Braco, d, dt)
	mover(s.maoE, s.E :: Braco, e, dt)
end
local function quadro(dt: number)
	local agora, olho = os.clock(), workspace.CurrentCamera.CFrame.Position
	for p, s in estados do
		local char, D = p.Character, s.D
		local inteiro = char ~= nil and s.char == char and s.tronco ~= nil and s.tronco.Parent == char and D ~= nil and s.E ~= nil and D.ombro.j:IsDescendantOf(char)
		if not inteiro and char and agora >= s.tentar then -- corpo novo, ou peças trocadas quando o avatar termina de carregar
			s.tentar = agora + 0.3
			inteiro = lerCorpo(p, s)
			if inteiro then
				desenharCarga(p, s)
			end
		end
		if inteiro and ((s.tronco :: BasePart).Position - olho).Magnitude < LONGE then
			posar(p, s, agora, dt)
		end
	end
end
function M.iniciar()
	local function entrou(p: Player)
		if estados[p] then
			return
		end
		local s: Estado = { tentar = 0, maoD = { pos = Vector3.zero, peso = 0 }, maoE = { pos = Vector3.zero, peso = 0 }, texto = "", entrou = 0, desde = 0, esforco = false, procura = 0 }
		estados[p] = s
		p:GetAttributeChangedSignal("Carga"):Connect(function()
			mudouCarga(p, s)
		end)
		mudouCarga(p, s)
	end
	Players.PlayerAdded:Connect(entrou)
	for _, p in Players:GetPlayers() do
		entrou(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		if estados[p] then
			largarObjeto(estados[p])
			estados[p] = nil
		end
	end)
	-- Ninguém avisa quando outro jogador esfrega; a poça encolhendo avisa.
	local function poca(i: Instance)
		task.defer(function()
			if i:GetAttribute("Tipo") == "Poca" then
				i:GetAttributeChangedSignal("Sujeira"):Connect(function()
					local quem = maisPerto((i :: PVInstance):GetPivot().Position, 12, function(p)
						return p ~= eu and p:GetAttribute("Carga") == "esfregao"
					end)
					if quem then
						M.gesto(quem, "esfregar")
					end
				end)
			end
		end)
	end
	CollectionService:GetInstanceAddedSignal("Interativo"):Connect(poca)
	for _, i in CollectionService:GetTagged("Interativo") do
		poca(i)
	end
	RunService.PreSimulation:Connect(quadro) -- depois do Animator, antes da física: é a hora de mexer em Transform
end
return M
