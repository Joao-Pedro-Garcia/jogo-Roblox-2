-- Carrinhos de compras: baia, empurrar, turbo, carga, trombadas, pirâmides de latas e carrinhos desgovernados.
-- Quem empurra simula o carrinho (posse de rede); o servidor mede a velocidade a 10 Hz e decide as consequências.
-- Carrinho (Workspace.Carrinhos): atributos Tipo, Dono (UserId ou 0), Carregadas, Skin, Desgovernado.
-- Jogador: Empurrando (true ou nil), TurboAte e TurboPronto (hora do servidor).
-- API: soltar(p), derrubar(p, vel, dur?) -> boolean, derrubarLatas(pos, raio, vel) -> boolean,
--      desgovernar(n) -> quantos, desgovernados() -> {Model}, acalmar(), frente(p) -> Vector3?
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Modelos = require(RS.Shared.Modelos)
local Rede = require(RS.Shared.Rede)
local S = require(script.Parent.Parent.Contexto)
local M = {}

local MOVEL, CORPOS = "CarrinhoMovel", "Jogadores" -- grupos de colisão: carrinho em movimento atravessa gente
local FOLGA = 0.12 -- rodinhas pairam sobre o piso ao empurrar: não engancham em emenda
local BRACO = 1.5 -- do centro do jogador até a alça
local V_LATAS, V_BATIDA, V_TROMBADA, V_SOLTO, V_LIMITE = 10, 14, 22, 11.5, 80
local IMUNE = 4 -- segundos entre dois atropelamentos da mesma pessoa
local CREDITO = 4 -- segundos em que um carrinho largado ainda conta para quem o largou

type Carga = { produto: string, qtd: number, modelo: Model }
type Carrinho = {
	modelo: Model,
	base: BasePart,
	skin: string,
	caixas: { Carga },
	dono: Player?,
	longe: number, -- segundos seguidos longe do dono
	presos: { Instance }, -- juntas que existem só enquanto alguém empurra (ou enquanto está desgovernado)
	fios: { RBXScriptConnection },
	autor: Player?,
	autorAte: number,
	antes: Vector3, -- velocidade no passo anterior
	bateEm: number,
	sustoEm: number,
	rumo: Vector3?, -- direção, se desgovernado
	virouEm: number,
	virarEm: number,
}
type Piramide = { latas: { { peca: BasePart, cf: CFrame } }, centro: Vector3, raio: number, caiu: boolean }

local pasta: Folder
local carrinhos: { Carrinho } = {}
local deJogador: { [Player]: Carrinho } = {}
local imune: { [Player]: number } = {}
local piramides: { Piramide } = {}
local vezLatas = 0
local deslize = false -- modificador "encerado"
local rodando = false
local rng = Random.new()
local sonda = OverlapParams.new()
local mira = RaycastParams.new()

local function efeito(nome: string, pos: Vector3, dados: any?)
	Rede.remoto("Efeito"):FireAllClients(nome, pos, dados or {})
end
-- Outros serviços podem faltar (ou falhar) sem derrubar a física dos carrinhos.
local function chamar(servico: string, metodo: string, ...): any
	local s = S[servico]
	if not s or type(s[metodo]) ~= "function" then
		return nil
	end
	local ok, r = pcall(s[metodo], ...)
	if not ok then
		warn(`[Carrinhos] {servico}.{metodo}: {r}`)
		return nil
	end
	return r
end
local function plano(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
local function foraDoMapa(p: Vector3): boolean
	return p.Y < -6 or p.Y > 45 or math.abs(p.X) > 72 or p.Z > 107 or p.Z < -102
end

-- ===== Montagem =====
local function vaga(i: number): CFrame
	local n = #Layout.baiaCarrinhos
	local p = Layout.baiaCarrinhos[math.clamp(i, 1, n)]
	if i > n then -- segunda fileira, da porta para dentro: longe do caminho dos clientes
		p = Layout.baiaCarrinhos[math.max(1, 2 * n + 1 - i)] - Vector3.new(0, 0, 5.4)
	end
	return CFrame.lookAt(p, p + Vector3.zAxis) -- alça virada para dentro da loja
end
local function vagaLivre(c: Carrinho): CFrame
	for i = 1, #carrinhos do
		local cf, livre = vaga(i), true
		for _, o in carrinhos do
			if o ~= c and o.base.Parent and plano(o.base.Position - cf.Position).Magnitude < 3 then
				livre = false
				break
			end
		end
		if livre then
			return cf
		end
	end
	return vaga(1) + Vector3.new(0, 5, 0)
end
local function pesar(c: Carrinho)
	c.base.CustomPhysicalProperties = PhysicalProperties.new(0.6, if deslize then 0.015 else 0.22, 0.25, 100, 1)
end
-- Prende a caixa visual na próxima vaga do cesto.
local function encaixar(c: Carrinho, i: number, produto: string, qtd: number): Model
	local m = Modelos.caixa(produto, qtd)
	local lugar = c.base:FindFirstChild("Vaga" .. i) :: Attachment?
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, true
		end
	end
	m:PivotTo(if lugar then lugar.WorldCFrame else c.base.CFrame * CFrame.new(0, i * 1.2, 0))
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = c.base, m.PrimaryPart
	w.Parent = m
	m.Parent = c.modelo
	return m
end
-- (Re)constrói o modelo com a skin pedida, conservando a carga.
local function montar(c: Carrinho, skin: string, cf: CFrame)
	local velho = c.modelo
	local m = Modelos.carrinho(skin)
	local base = m.PrimaryPart :: BasePart
	c.modelo, c.base, c.skin, c.antes = m, base, skin, Vector3.zero
	pesar(c)
	base.CollisionGroup = MOVEL -- só volta a esbarrar em gente quando estiver parado e livre
	local centro = Instance.new("Attachment")
	centro.Name = "Centro"
	centro.Parent = base
	m:SetAttribute("Skin", skin)
	m:SetAttribute("Dono", 0)
	m:SetAttribute("Carregadas", #c.caixas)
	m:PivotTo(cf)
	for i, cx in c.caixas do
		cx.modelo = encaixar(c, i, cx.produto, cx.qtd)
	end
	m:AddTag("Interativo")
	m.Parent = pasta
	if velho then
		velho:Destroy()
	end
end
local function novo()
	local c = {
		skin = "c_padrao", caixas = {}, longe = 0, presos = {}, fios = {}, autorAte = 0, antes = Vector3.zero, bateEm = 0, sustoEm = 0, virouEm = 0, virarEm = 0,
	} :: any
	table.insert(carrinhos, c)
	montar(c, "c_padrao", vaga(#carrinhos))
end
local function soltarJuntas(c: Carrinho)
	for _, i in c.presos do
		i:Destroy()
	end
	for _, f in c.fios do
		f:Disconnect()
	end
	table.clear(c.presos)
	table.clear(c.fios)
end
-- Duas juntas que levam o carrinho até a posição e a direção desejadas, sem reação sobre o jogador.
local function prender(c: Carrinho, classe: string, props: { [string]: any })
	local j = Instance.new(classe) :: any
	j.Attachment0 = c.base:FindFirstChild("Centro")
	for k, v in props do
		j[k] = v
	end
	j.Parent = c.base
	table.insert(c.presos, j)
	return j
end

-- ===== Empurrar =====
function M.soltar(p: Player)
	local c = deJogador[p]
	if not c then
		return
	end
	deJogador[p] = nil
	c.dono = nil
	c.autor, c.autorAte = p, os.clock() + CREDITO
	soltarJuntas(c)
	p:SetAttribute("Empurrando", nil)
	p:SetAttribute("TurboAte", nil)
	c.modelo:SetAttribute("Dono", 0)
	-- posse automática: quem largou continua simulando, então o carrinho segue embalado sem engasgo
	pcall(c.base.SetNetworkOwnershipAuto, c.base)
end
local ligar: () -> ()
local function pegar(p: Player, c: Carrinho)
	local raiz = S.Interacao.raiz(p)
	local hum = raiz and (raiz.Parent :: Instance):FindFirstChildOfClass("Humanoid")
	if not raiz or not hum or c.dono or c.rumo or deJogador[p] then
		return
	end
	local skin = p:GetAttribute("CarrinhoSkin")
	if type(skin) == "string" and skin ~= c.skin then
		montar(c, skin, c.modelo:GetPivot())
	end
	deJogador[p] = c
	c.dono, c.longe = p, 0
	c.modelo:SetAttribute("Dono", p.UserId)
	p:SetAttribute("Empurrando", true)
	c.base.CollisionGroup = MOVEL
	local alca = c.base:FindFirstChild("AlcaE") :: Attachment?
	local pes = if hum.RigType == Enum.HumanoidRigType.R15 then hum.HipHeight + raiz.Size.Y / 2 else 3
	local alvo = Instance.new("Attachment")
	alvo.Name = "AlvoCarrinho"
	alvo.Position = Vector3.new(0, c.base.Size.Y / 2 + FOLGA - pes, -BRACO - (if alca then alca.Position.Z else 2.5))
	alvo.Parent = raiz
	table.insert(c.presos, alvo)
	local massa = c.base.AssemblyMass
	prender(c, "AlignPosition", { Attachment1 = alvo, ApplyAtCenterOfMass = true, MaxForce = massa * 450, MaxVelocity = 45, Responsiveness = if deslize then 11 else 32 })
	prender(c, "AlignOrientation", { Attachment1 = alvo, MaxTorque = massa * 1200, MaxAngularVelocity = 14, Responsiveness = if deslize then 7 else 22 })
	table.insert(c.fios, hum.Died:Once(function()
		M.soltar(p)
	end))
	table.insert(c.fios, p.CharacterRemoving:Once(function()
		M.soltar(p)
	end))
	pcall(c.base.SetNetworkOwner, c.base, p)
	efeito("ploc", c.base.Position)
	ligar()
end
local function turbo(p: Player)
	local c = deJogador[p]
	local agora = workspace:GetServerTimeNow()
	if not c or agora < (p:GetAttribute("TurboPronto") or 0) then
		return
	end
	p:SetAttribute("TurboPronto", agora + Config.TURBO_RECARGA)
	p:SetAttribute("TurboAte", agora + Config.TURBO_DURACAO)
	efeito("poeira", c.base.Position - c.base.CFrame.LookVector * 2.4 - Vector3.new(0, 1.2, 0))
end
-- Ponto da frente do carrinho de quem está empurrando (a melancia usa para saber quem a empurra).
function M.frente(p: Player): Vector3?
	local c = deJogador[p]
	return if c then c.base.Position + c.base.CFrame.LookVector * 2.3 else nil
end

-- ===== Carga =====
local function carregar(p: Player, c: Carrinho)
	local mao = S.Carga.get(p)
	if not mao or mao.tipo ~= "caixa" or #c.caixas >= Config.CAP_CARRINHO then
		return
	end
	S.Carga.set(p, nil)
	table.insert(c.caixas, { produto = mao.produto, qtd = mao.qtd, modelo = encaixar(c, #c.caixas + 1, mao.produto, mao.qtd) })
	c.modelo:SetAttribute("Carregadas", #c.caixas)
	efeito("ploc", c.base.Position)
end
local function descarregar(p: Player, c: Carrinho)
	local cx = if S.Carga.get(p) then nil else table.remove(c.caixas)
	if cx then
		cx.modelo:Destroy()
		c.modelo:SetAttribute("Carregadas", #c.caixas)
		S.Carga.set(p, { tipo = "caixa", produto = cx.produto, qtd = cx.qtd })
	end
end
local function derramar(c: Carrinho, n: number, vel: Vector3)
	if not S.Estoque then
		return
	end
	for _ = 1, math.min(n, #c.caixas) do
		local cx = table.remove(c.caixas) :: Carga
		cx.modelo:Destroy()
		local lado = Vector3.new(rng:NextNumber(-5, 5), rng:NextNumber(12, 18), rng:NextNumber(-5, 5))
		chamar("Estoque", "soltarCaixa", cx.produto, cx.qtd, CFrame.new(c.base.Position + Vector3.new(0, 4, 0)), vel + lado)
	end
	c.modelo:SetAttribute("Carregadas", #c.caixas)
end

-- ===== Pancadas =====
-- Derruba um jogador, no máximo uma vez a cada IMUNE segundos. Quem faz a cena é o cliente dele.
function M.derrubar(p: Player, vel: Vector3, dur: number?): boolean
	local agora = os.clock()
	if agora < (imune[p] or 0) or not S.Interacao.raiz(p) then
		return false
	end
	imune[p] = agora + IMUNE
	M.soltar(p)
	Rede.remoto("Empurrao"):FireClient(p, if vel.Magnitude > 60 then vel.Unit * 60 else vel, dur or 1.4)
	return true
end
local function lerLatas()
	local mapa = workspace:FindFirstChild("Mercado")
	local grupos = mapa and mapa:FindFirstChild("Piramides")
	for _, g in if grupos then grupos:GetChildren() else {} do
		local latas, soma = {}, Vector3.zero
		for _, d in g:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(latas, { peca = d, cf = d.CFrame })
				soma += d.Position
			end
		end
		if #latas > 0 then
			local centro, raio = soma / #latas, 0
			for _, l in latas do
				raio = math.max(raio, plano(l.cf.Position - centro).Magnitude)
			end
			table.insert(piramides, { latas = latas, centro = centro, raio = raio, caiu = false })
		end
	end
end
function M.derrubarLatas(pos: Vector3, raio: number, vel: Vector3): boolean
	local algum = false
	for _, pir in piramides do
		if pir.caiu or plano(pos - pir.centro).Magnitude > raio + pir.raio then
			continue
		end
		pir.caiu, algum = true, true
		local vez = vezLatas
		for _, l in pir.latas do
			local fora = plano(l.cf.Position - pos)
			l.peca.Anchored = false
			l.peca.AssemblyLinearVelocity = plano(vel) * 0.5 + (if fora.Magnitude > 0.1 then fora.Unit else Vector3.zero) * rng:NextNumber(5, 15) + Vector3.new(0, rng:NextNumber(8, 24), 0)
			l.peca.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), rng:NextNumber(-9, 9))
		end
		efeito("batida", pir.centro, { forca = 1 })
		-- depois do espetáculo as latas viram enfeite de chão: não custam física nem travam o corredor
		task.delay(6, function()
			if vez == vezLatas then
				for _, l in pir.latas do
					l.peca.Anchored, l.peca.CanCollide = true, false
				end
			end
		end)
	end
	return algum
end
local function reporLatas()
	vezLatas += 1
	for _, pir in piramides do
		if pir.caiu then
			pir.caiu = false
			for _, l in pir.latas do
				l.peca.Anchored, l.peca.CanCollide = true, true
				l.peca.CFrame = l.cf
			end
		end
	end
end
local function interativo(i: Instance?): Instance?
	while i and i ~= workspace do
		if i:GetAttribute("Tipo") then
			return i
		end
		i = i.Parent
	end
	return nil
end
local function aFrente(c: Carrinho, pos: Vector3, dir: Vector3): BasePart?
	sonda.FilterDescendantsInstances = { c.modelo }
	return workspace:GetPartBoundsInBox(CFrame.lookAt(pos, pos + dir) * CFrame.new(0, 0.3, -3), Vector3.new(2.8, 2.2, 2), sonda)[1]
end
-- `forca` = velocidade no instante da pancada. Devagar é só barulho; no embalo, tem consequência para todo mundo.
local function bater(c: Carrinho, pos: Vector3, dir: Vector3, forca: number, peca: BasePart, autor: Player?)
	local frente = pos + dir * 2.6
	efeito("batida", frente, { forca = math.clamp((forca - 10) / 20, 0.15, 1) })
	if forca < V_TROMBADA then
		return
	end
	if autor then
		S.Rodada.stat(autor, "trombadas", 1)
	end
	derramar(c, math.ceil(#c.caixas / 2), -dir * 8)
	local alvo = interativo(peca)
	local produto = alvo and alvo:GetAttribute("Tipo") == "Prateleira" and alvo:GetAttribute("Produto")
	if produto and S.Estado.emTurno() then
		for _ = 1, 2 do
			if chamar("Estoque", "tirar", produto, 1) then
				local lado = dir:Cross(Vector3.yAxis) * rng:NextNumber(-7, 7)
				chamar("Estoque", "soltarItem", produto, CFrame.new(frente + Vector3.new(0, 3.5, 0)), -dir * rng:NextNumber(6, 13) + lado + Vector3.new(0, rng:NextNumber(10, 18), 0))
			end
		end
	end
	chamar("Clientes", "assustar", frente, 10)
	if c.dono then
		M.derrubar(c.dono, dir * 15 + Vector3.new(0, 30, 0), 1.3) -- por cima da alça
	end
end
local function colidir(c: Carrinho, pos: Vector3, v: Vector3, rapidez: number, agora: number)
	local antes = c.antes.Magnitude
	-- Encostar na pilha (ancorada) já freia o carrinho: vale o embalo de um passo atrás.
	local embalo = if rapidez >= antes then v else c.antes
	local dir = embalo.Unit
	local autor = c.dono or (if agora < c.autorAte then c.autor else nil)
	if embalo.Magnitude >= V_LATAS and M.derrubarLatas(pos + dir * 2, 1.8, embalo) and autor then
		S.Rodada.stat(autor, "trombadas", 1)
		Rede.remoto("Aviso"):FireAllClients({ texto = "STRIKE!", sub = `{autor.DisplayName} encontrou a pirâmide de latas`, cor = "caos", dur = 3 })
	end
	if rapidez >= V_TROMBADA or (c.rumo and rapidez > 6) then
		for _, p in Players:GetPlayers() do
			local raiz = p ~= autor and S.Interacao.raiz(p)
			local l = raiz and c.base.CFrame:PointToObjectSpace(raiz.Position)
			if l and math.abs(l.X) < 2.7 and math.abs(l.Z) < 4.2 and math.abs(l.Y) < 4 and M.derrubar(p, dir * 24 + Vector3.new(0, 24, 0)) then
				efeito("pancada", raiz.Position)
				if autor then
					S.Rodada.stat(autor, "trombadas", 1)
				end
			end
		end
		if agora >= c.sustoEm then
			c.sustoEm = agora + 0.5
			chamar("Clientes", "escorregarPerto", pos + dir * 2, 3)
			chamar("Clientes", "assustar", pos + dir * 4, 7)
		end
	end
	if antes >= V_BATIDA and rapidez < antes * 0.5 and agora >= c.bateEm then
		local peca = aFrente(c, pos, dir)
		if peca then
			c.bateEm = agora + 0.8
			bater(c, pos, dir, antes, peca, autor)
		end
	end
end

-- ===== Desgovernados =====
local function escolherRumo(pos: Vector3, atual: Vector3): Vector3
	local melhor, nota = atual, -math.huge
	for i = 0, 7 do
		local d = CFrame.Angles(0, i * math.pi / 4 + rng:NextNumber(-0.3, 0.3), 0):VectorToWorldSpace(atual)
		local r = workspace:Raycast(pos, d * 18, mira)
		local n = (if r then r.Distance else 18) + rng:NextNumber(0, 9) + d:Dot(atual) * 4
		local fim, i0 = pos + d * 12, Layout.interior
		if fim.X < i0.x0 or fim.X > i0.x1 or fim.Z < i0.z0 or fim.Z > i0.z1 - 3 then
			n -= 25 -- a confusão é aqui dentro
		end
		if n > nota then
			melhor, nota = d, n
		end
	end
	return melhor
end
local function pilotar(c: Carrinho, pos: Vector3, rapidez: number, agora: number)
	local rumo = c.rumo :: Vector3
	if agora - c.virouEm > 0.5 and (agora >= c.virarEm or rapidez < 4 or workspace:Raycast(pos, rumo * 5, mira)) then
		rumo = escolherRumo(pos, rumo)
		c.rumo, c.virouEm, c.virarEm = rumo, agora, agora + rng:NextNumber(1.2, 2.8)
	end
	for _, j in c.presos :: { any } do
		if j:IsA("LinearVelocity") then
			j.PlaneVelocity = Vector2.new(rumo.X, rumo.Z) * V_SOLTO
		else
			j.CFrame = CFrame.lookAt(Vector3.zero, rumo)
		end
	end
end
local function domesticar(c: Carrinho)
	c.rumo = nil
	soltarJuntas(c)
	c.modelo:SetAttribute("Desgovernado", nil)
	pcall(c.base.SetNetworkOwnershipAuto, c.base)
end
function M.desgovernar(n: number): number
	local livres = {}
	for _, c in carrinhos do
		if not c.dono and not c.rumo then
			table.insert(livres, c)
		end
	end
	n = math.min(n, #livres)
	for _ = 1, n do
		local c = table.remove(livres, rng:NextInteger(1, #livres)) :: Carrinho
		c.rumo, c.virouEm, c.virarEm, c.autor = -Vector3.zAxis, os.clock(), os.clock() + 1.5, nil
		c.modelo:SetAttribute("Desgovernado", true)
		c.base.CollisionGroup = MOVEL
		pcall(c.base.SetNetworkOwner, c.base, nil)
		local massa = c.base.AssemblyMass
		prender(c, "LinearVelocity", {
			VelocityConstraintMode = Enum.VelocityConstraintMode.Plane,
			RelativeTo = Enum.ActuatorRelativeTo.World,
			PrimaryTangentAxis = Vector3.xAxis,
			SecondaryTangentAxis = Vector3.zAxis,
			MaxForce = massa * 90,
		})
		prender(c, "AlignOrientation", { Mode = Enum.OrientationAlignmentMode.OneAttachment, MaxTorque = massa * 900, MaxAngularVelocity = 7, Responsiveness = 14 })
	end
	ligar()
	return n
end
function M.desgovernados(): { Model }
	local r = {}
	for _, c in carrinhos do
		if c.rumo then
			table.insert(r, c.modelo)
		end
	end
	return r
end
function M.acalmar()
	for _, c in carrinhos do
		if c.rumo then
			domesticar(c)
		end
	end
end

-- ===== Vigilância (10 Hz, só com turno ou carrinho em uso) =====
local function devolver(c: Carrinho)
	if c.dono then
		M.soltar(c.dono)
	end
	pcall(c.base.SetNetworkOwner, c.base, nil)
	c.base.AssemblyLinearVelocity, c.base.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	c.base.CollisionGroup = MOVEL
	c.modelo:PivotTo(vagaLivre(c))
	c.antes = Vector3.zero
	efeito("poeira", c.base.Position)
end
local function perto(pos: Vector3, dist: number): boolean
	for _, p in Players:GetPlayers() do
		local raiz = S.Interacao.raiz(p)
		if raiz and (raiz.Position - pos).Magnitude < dist then
			return true
		end
	end
	return false
end
local function passo()
	local agora = os.clock()
	for _, c in carrinhos do
		if not c.base:IsDescendantOf(workspace) then -- caiu no vazio e a engine apagou
			if c.dono then
				M.soltar(c.dono)
			end
			c.rumo = nil
			soltarJuntas(c)
			montar(c, c.skin, vagaLivre(c))
			continue
		end
		local base = c.base
		local pos, vel = base.Position, base.AssemblyLinearVelocity
		local v = plano(vel)
		local rapidez = v.Magnitude
		if foraDoMapa(pos) or vel.Magnitude > V_LIMITE or vel ~= vel then
			devolver(c)
			continue
		end
		if c.dono then
			local raiz = S.Interacao.raiz(c.dono)
			c.longe = if raiz and plano(raiz.Position - pos).Magnitude < 8.5 and math.abs(raiz.Position.Y - pos.Y) < 9 then 0 else c.longe + 0.1
			if not raiz or c.longe > 1.2 then -- preso atrás de alguma coisa: larga, nunca segura o jogador
				M.soltar(c.dono)
			end
		elseif c.rumo then
			pilotar(c, pos, rapidez, agora)
		elseif rapidez < 2 and base.CollisionGroup ~= "Default" and not perto(pos, 3.6) then
			base.CollisionGroup = "Default"
		end
		if rapidez > 3 or c.antes.Magnitude > 3 then
			colidir(c, pos, v, rapidez, agora)
		end
		c.antes = plano(c.base.AssemblyLinearVelocity)
	end
end
local function precisa(): boolean
	if S.Estado.emTurno() or next(deJogador) then
		return true
	end
	for _, c in carrinhos do
		if c.rumo or c.base.CollisionGroup ~= "Default" then
			return true
		end
	end
	return false
end
function ligar()
	if rodando then
		return
	end
	rodando = true
	task.spawn(function()
		while precisa() do
			local ok, e = pcall(passo)
			if not ok then
				warn(`[Carrinhos] {e}`)
			end
			task.wait(0.1)
		end
		rodando = false
	end)
end

-- ===== Ciclo =====
local function esvaziar(c: Carrinho)
	for _, cx in c.caixas do
		cx.modelo:Destroy()
	end
	table.clear(c.caixas)
	c.modelo:SetAttribute("Carregadas", 0)
end
function M.aoIniciarTurno(info)
	deslize = info.mod == "encerado"
	for _ = #carrinhos + 1, math.min(#Layout.baiaCarrinhos + 3, math.max(4, info.jogadores)) do
		novo()
	end
	reporLatas()
	for _, c in carrinhos do
		pesar(c)
		if not c.dono then
			devolver(c)
		end
	end
	ligar()
end
function M.aoTerminarTurno()
	M.acalmar()
	for _, c in carrinhos do
		esvaziar(c)
	end
end
function M.iniciar()
	for _, g in { MOVEL, CORPOS } do
		if not PhysicsService:IsCollisionGroupRegistered(g) then
			PhysicsService:RegisterCollisionGroup(g)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(MOVEL, CORPOS, false)
	PhysicsService:CollisionGroupSetCollidable(MOVEL, MOVEL, false)
	sonda.CollisionGroup, sonda.RespectCanCollide, sonda.MaxParts = MOVEL, true, 1
	mira.CollisionGroup, mira.RespectCanCollide = MOVEL, true
	pasta = Instance.new("Folder")
	pasta.Name = "Carrinhos"
	pasta.Parent = workspace
	mira.FilterDescendantsInstances = { pasta }
	lerLatas()
	for _ = 1, #Layout.baiaCarrinhos do
		novo()
	end
	local function vestir(char: Model)
		local function peca(d: Instance)
			if d:IsA("BasePart") then
				d.CollisionGroup = CORPOS
			end
		end
		char.DescendantAdded:Connect(peca) -- morre com o personagem
		for _, d in char:GetDescendants() do
			peca(d)
		end
	end
	local function entrou(p: Player)
		p.CharacterAdded:Connect(vestir)
		if p.Character then
			vestir(p.Character)
		end
	end
	Players.PlayerAdded:Connect(entrou)
	for _, p in Players:GetPlayers() do
		entrou(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		M.soltar(p)
		imune[p] = nil
		for _, c in carrinhos do
			if c.autor == p then
				c.autor = nil
			end
		end
	end)
	S.Interacao.registrar("Carrinho", function(p, alvo, acao)
		for _, c in carrinhos do
			if c.modelo == alvo then
				if acao == "empurrar" then
					pegar(p, c)
				elseif acao == "carregar" then
					carregar(p, c)
				elseif acao == "descarregar" then
					descarregar(p, c)
				elseif acao == "domar" and c.rumo then
					domesticar(c)
					efeito("coracao", c.base.Position + Vector3.new(0, 3, 0))
					S.Economia.ganhar(p, Config.RECOMPENSA.carrinho, "carrinho", c.base.Position)
					S.Rodada.stat(p, "carrinhosDomados", 1)
				end
				return
			end
		end
	end)
	S.Interacao.ouvir("Carrinho", function(p, acao)
		if acao == "soltar" then
			M.soltar(p)
		elseif acao == "turbo" then
			turbo(p)
		end
	end)
	-- Tombo é visto na tela de quem caiu; os outros ouvem o "ai".
	S.Rodada.aoStat:Connect(function(p, stat)
		local raiz = stat == "tombos" and S.Interacao.raiz(p)
		if raiz then
			efeito("poeira", raiz.Position - Vector3.new(0, 2, 0))
			for _, o in Players:GetPlayers() do
				if o ~= p then
					Rede.remoto("Efeito"):FireClient(o, "som", raiz.Position, { nome = "tombo" })
				end
			end
		end
	end)
	ligar()
end
return M
