-- Prateleiras, paletes, forno e mercadoria solta no chão. A verdade do estoque são os atributos dos modelos do mapa.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CargaS = require(RS.Shared.Carga)
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Modelos = require(RS.Shared.Modelos)
local Produtos = require(RS.Shared.Produtos)
local Rede = require(RS.Shared.Rede)
local S = require(script.Parent.Parent.Contexto)
local M = {}
local R = Config.RECOMPENSA
local rng = Random.new()

local VOO_MAX = 3 -- segundos em que a caixa arremessada ainda pode virar cesta
local CESTA_MIN = 8 -- studs: mais perto que isso é só repor com preguiça
local CESTA_LONGE = 25 -- daqui em diante a loja inteira fica sabendo
local MIRA = 3 -- folga em volta da prateleira: quem mirou certo merece
local PANCADAS = 4 -- para a geladeira voltar a pensar
local AGUA = Color3.fromRGB(120, 200, 255)
local PLANO = Vector3.new(1, 0, 1)

type Voo = { autor: Player?, de: Vector3, ant: Vector3, ate: number, rastro: Trail?, cheia: boolean? }
local prats: { [string]: Model } = {}
local paletes: { [string]: Model } = {}
local forno: Model
local soltos: Folder
local caixas: { Model }, itens: { Model } = {}, {} -- da mais antiga para a mais nova
local voos: { [Model]: Voo } = {}
local caindo: { [Model]: number } = {} -- itens que ainda estão se acomodando no chão
local tremores: { [string]: number } = {} -- prateleira → hora em que desaba
local sossego: { [string]: number } = {} -- prateleira → até quando ninguém consegue fazê-la tremer de novo
local defeitos: { [string]: { faltam: number, perde: number, molha: number } } = {}
local aGuardar: { [string]: number } = {} -- caixas de entrega que ainda pagam ao irem para o palete
local daCasa: { [Player]: CargaS.Carga } = {} -- o que o jogador tirou do próprio estoque: voltar não paga
local imune: { [Player]: number } = {}
local fornada = 0 -- pães dentro do forno
local turno = 0 -- muda a cada início e fim: laço velho percebe e para
local soMapa = RaycastParams.new()

local function agora(): number
	return workspace:GetServerTimeNow()
end
local function efeito(nome: string, pos: Vector3?, dados: any?)
	Rede.remoto("Efeito"):FireAllClients(nome, pos, dados or {})
end
local function aviso(t: any)
	Rede.remoto("Aviso"):FireAllClients(t)
end
-- Ponto logo à frente da prateleira, na altura do peito.
local function frente(id: string): Vector3
	local l = Layout.prateleiras[id]
	return l.pos + l.face * (math.abs(l.tam:Dot(l.face)) / 2 + 0.8) + Vector3.yAxis * math.min(l.tam.Y, 4)
end

-- ===== Consulta e movimentação =====
function M.prateleira(id: string): Model?
	return prats[id]
end
function M.palete(id: string): Model?
	return paletes[Produtos.insumo(id)]
end
function M.liberado(id: string): boolean
	local m = prats[id] or paletes[id]
	return m ~= nil and not m:GetAttribute("Bloqueada")
end
-- Unidades que dá para pegar agora: prateleira desabada ou em obras não vende.
function M.estoque(id: string): number
	local m = prats[id]
	if not m or m:GetAttribute("Bloqueada") or m:GetAttribute("Desabada") then
		return 0
	end
	return m:GetAttribute("Estoque")
end
function M.tirar(id: string, n: number): boolean
	local q = M.estoque(id)
	if n <= 0 or q < n then
		return false
	end
	prats[id]:SetAttribute("Estoque", q - n)
	return true
end
function M.por(id: string, n: number): number
	local m = prats[id]
	if not m or m:GetAttribute("Bloqueada") then
		return 0
	end
	local q = m:GetAttribute("Estoque")
	local coube = math.clamp(n, 0, math.max(0, m:GetAttribute("Capacidade") - q))
	m:SetAttribute("Estoque", q + coube)
	return coube
end

-- ===== Mercadoria solta =====
-- Tira do mundo uma vez só: dois jogadores no mesmo instante nunca saem com a mesma caixa.
local function consumir(lista: { Model }, m: Model): boolean
	local i = table.find(lista, m)
	if not i then
		return false
	end
	table.remove(lista, i)
	m:Destroy()
	return true
end
local function podar(lista: { Model }, max: number)
	for i = #lista, 1, -1 do
		if not lista[i].Parent or not lista[i].PrimaryPart then -- caiu do mundo
			table.remove(lista, i):Destroy()
		end
	end
	while #lista > max do
		table.remove(lista, 1):Destroy()
	end
end
-- Largar de cara para a parede: fica deste lado dela.
local function semParede(cf: CFrame): CFrame
	local atras = (cf * CFrame.new(0, 0, 2.6)).Position
	local rumo = cf.Position - atras
	local bate = workspace:Raycast(atras, rumo * 1.45, soMapa)
	return if bate then cf.Rotation + (bate.Position - rumo * 0.45) else cf
end
-- Carga.soltar não conta de onde veio o que larga: quem tirou aquilo do nosso estoque e está a um passo dali denuncia.
-- Sem isto bastava pegar, largar, recolher e repetir para imprimir dinheiro.
local function eraDaCasa(produto: string, pos: Vector3): boolean
	for p, c in daCasa do
		local raiz = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if c.produto == produto and S.Carga.get(p) ~= c and raiz and (raiz.Position - pos).Magnitude < 4 then
			daCasa[p] = nil
			return true
		end
	end
	return false
end
local function soltar(m: Model, tipo: string, produto: string, cf: CFrame, vel: Vector3): BasePart
	m:SetAttribute("Tipo", tipo)
	m:SetAttribute("Produto", produto)
	m:PivotTo(cf)
	m:AddTag("Interativo")
	m.Parent = soltos
	local corpo = m.PrimaryPart :: BasePart
	corpo:SetNetworkOwner(nil) -- o servidor simula: ninguém teleporta caixa para a prateleira
	corpo.AssemblyLinearVelocity = vel
	return corpo
end
-- Fita na cor do produto atrás de caixa arremessada.
local function fita(corpo: BasePart, cor: Color3): Trail
	local t = Instance.new("Trail")
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, 0.9, 0), Vector3.new(0, -0.9, 0)
	a.Parent, b.Parent = corpo, corpo
	t.Attachment0, t.Attachment1 = a, b
	t.Color = ColorSequence.new(cor)
	t.Transparency = NumberSequence.new(0.35, 1)
	t.Lifetime = 0.3
	t.FaceCamera = true
	t.Parent = corpo
	return t
end
-- `autor` = arremesso que pode virar cesta. `entrega` = veio do caminhão: guardar no palete paga.
function M.soltarCaixa(produto: string, qtd: number, cf: CFrame, vel: Vector3?, autor: Player?, entrega: boolean?): Model?
	if not S.Estado.emTurno() then
		return nil
	end
	local m = Modelos.caixa(produto, qtd)
	m:SetAttribute("Qtd", qtd)
	m:SetAttribute("DaCasa", eraDaCasa(produto, cf.Position) or nil)
	local corpo = soltar(m, "Caixa", produto, semParede(cf), vel or Vector3.zero)
	table.insert(caixas, m)
	podar(caixas, Config.MAX_CAIXAS_SOLTAS)
	if entrega then
		aGuardar[produto] = (aGuardar[produto] or 0) + 1
	end
	if autor or entrega then
		corpo.AssemblyAngularVelocity = rng:NextUnitVector() * 5
		voos[m] = { autor = autor, de = cf.Position, ant = cf.Position, ate = agora() + VOO_MAX, rastro = if autor then fita(corpo, Produtos.porId[produto].cor) else nil }
	end
	return m
end
local function criarItem(produto: string, cf: CFrame, vel: Vector3): Model
	local m = Modelos.produto(produto)
	local corpo = soltar(m, "ItemSolto", produto, cf, vel)
	corpo.CanCollide = true
	table.insert(itens, m)
	podar(itens, Config.MAX_ITENS_SOLTOS)
	caindo[m] = agora()
	return m
end
function M.soltarItem(produto: string, cf: CFrame, vel: Vector3?): Model?
	if not S.Estado.emTurno() then
		return nil
	end
	local daMao = eraDaCasa(produto, cf.Position)
	local m = criarItem(produto, semParede(cf), vel or Vector3.zero)
	m:SetAttribute("DaCasa", daMao or nil)
	return m
end

-- ===== Forno =====
local BOCA = Layout.forno.pos + Vector3.new(0, 3.5, Layout.forno.tam.Z / 2 + 0.5)
-- TerminaEm = hora em que o estado atual acaba (assando → pronto → queimado).
local function mudarForno(estado: string, dur: number?)
	forno:SetAttribute("TerminaEm", if dur then agora() + dur else nil)
	forno:SetAttribute("Estado", estado)
end
local function assar(qtd: number)
	fornada = qtd
	mudarForno("assando", Config.TEMPO_FORNO * (1 - 0.15 * S.Estado.melhoria("forno")))
	efeito("forno", BOCA)
end
local function vigiarForno(t: number)
	local fim = forno:GetAttribute("TerminaEm")
	if not fim or t < fim then
		return
	elseif forno:GetAttribute("Estado") == "assando" then
		mudarForno("pronto", Config.TEMPO_QUEIMA * (1 + 0.25 * S.Estado.melhoria("forno")))
		efeito("forno", BOCA)
	else
		mudarForno("queimado")
		S.Economia.reputacao(-Config.PENALIDADE_REPUTACAO.queimado)
		efeito("fumaca", BOCA)
		aviso({ texto = "O pão virou carvão", sub = "Alguém apague o forno, por gentileza.", cor = "ruim", dur = 3 })
	end
end

-- ===== Arremesso =====
-- A caixa passou perto o bastante do alvo entre os pontos a e b? Repõe, paga e comemora. true = acabou o voo.
local function encestar(m: Model, v: Voo, a: Vector3, b: Vector3): boolean
	local autor, id, qtd = v.autor :: Player, m:GetAttribute("Produto"), m:GetAttribute("Qtd")
	local massa = id == "massa" -- massa crua vai direto para o forno
	local l = if massa then Layout.forno else Layout.prateleiras[id]
	local centro, toque = l.pos + Vector3.yAxis * (l.tam.Y / 2), nil
	for i = 1, 4 do
		local x = a:Lerp(b, i / 4)
		if ((x - centro):Abs() - l.tam / 2):Max(Vector3.zero).Magnitude <= MIRA then
			toque = x
			break
		end
	end
	if not toque then
		return false
	end
	local coube = 0
	if not massa then
		coube = if prats[id]:GetAttribute("Desabada") then 0 else M.por(id, qtd)
	elseif forno:GetAttribute("Estado") == "vazio" and not forno:GetAttribute("Bloqueada") then
		coube = qtd
		assar(qtd)
	end
	if coube == 0 then
		if not v.cheia then
			v.cheia = true
			Rede.remoto("Aviso"):FireClient(autor, { texto = "Não coube!", sub = "O arremesso foi lindo. A vaga é que não existe.", cor = "info", dur = 2.5 })
		end
		return false
	end
	local dist = ((toque - v.de) * PLANO).Magnitude
	local cesta = dist >= CESTA_MIN
	local valor = if cesta then R.arremesso + (dist - CESTA_MIN) * 0.8 elseif massa then R.assar else R.repor
	if cesta then
		if S.Estado.get("Modificador") == "arremesso" then
			valor *= 3
		end
		efeito("cesta", toque, { dist = dist })
		S.Rodada.stat(autor, "cestas", 1)
		if dist >= CESTA_LONGE then
			aviso({ texto = `CESTA DE {math.floor(dist)} METROS!`, sub = `{autor.DisplayName} repôs {Produtos.porId[id].nome} sem sair do lugar`, cor = "bom", dur = 3.5 })
		end
	end
	S.Economia.ganhar(autor, valor * coube / Produtos.porId[id].porCaixa, if cesta then "arremesso" else "repor", toque)
	if coube == qtd then
		if not massa then
			S.Rodada.stat(autor, "caixasRepostas", 1)
		end
		consumir(caixas, m)
	else -- a sobra cai no pé da prateleira
		m:SetAttribute("Qtd", qtd - coube)
		local texto = m:FindFirstChild("Qtd", true)
		if texto and texto:IsA("TextLabel") then
			texto.Text = `{qtd - coube} un.`
		end
		local corpo = m.PrimaryPart :: BasePart
		corpo.AssemblyLinearVelocity *= 0.2
	end
	return true
end
-- Quem estava no caminho leva um tranco (nunca o próprio autor, e no máximo um a cada 4 s).
local function atropelar(v: Voo, a: Vector3, b: Vector3, t: number)
	local rumo = b - a
	if rumo.Magnitude < 1.8 then -- já perdeu a força
		return
	end
	for _, p in Players:GetPlayers() do
		local raiz = S.Interacao.raiz(p)
		if raiz and p ~= v.autor and t >= (imune[p] or 0) then
			local k = math.clamp((raiz.Position - a):Dot(rumo) / rumo:Dot(rumo), 0, 1)
			if (a + rumo * k - raiz.Position).Magnitude < 2.6 then
				imune[p] = t + 4
				Rede.remoto("Empurrao"):FireClient(p, rumo.Unit * 16 + Vector3.new(0, 14, 0), 0.7)
				efeito("batida", raiz.Position, { forca = 0.5 })
			end
		end
	end
end
local function voar(m: Model, v: Voo, t: number)
	local corpo = m.PrimaryPart
	if not m.Parent or not corpo then -- alguém pegou no ar
		voos[m] = nil
		return
	end
	local a, b = v.ant, corpo.Position
	v.ant = b
	atropelar(v, a, b, t)
	if (v.autor and encestar(m, v, a, b)) or t > v.ate or corpo.AssemblyLinearVelocity.Magnitude < 1 then
		voos[m] = nil
		if v.rastro then
			v.rastro.Enabled = false
		end
	end
end

-- ===== Confusão =====
-- As três devolvem false se a prateleira não está em condições de dar problema.
function M.desabar(id: string): boolean
	local m = prats[id]
	if not S.Estado.emTurno() or not M.liberado(id) or m:GetAttribute("Desabada") then
		return false
	end
	tremores[id] = nil
	m:SetAttribute("Tremendo", nil)
	m:SetAttribute("Desabada", true)
	local q = m:GetAttribute("Estoque")
	local caem = math.floor(q / 2)
	m:SetAttribute("Estoque", q - caem)
	local l = Layout.prateleiras[id]
	local meia = math.abs(l.tam:Dot(l.ao)) / 2 - 1
	for _ = 1, caem do
		local pos = frente(id) + l.ao * rng:NextNumber(-meia, meia) + Vector3.yAxis * rng:NextNumber(-2, 1.5)
		criarItem(id, CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), l.face * rng:NextNumber(5, 17) + l.ao * rng:NextNumber(-6, 6) + Vector3.yAxis * rng:NextNumber(6, 18))
	end
	efeito("batida", frente(id), { forca = 1 })
	aviso({ texto = `{l.tipo == "gondola" and "A gôndola" or "O balcão"} desabou!`, sub = `{Produtos.porId[id].nome} para todo lado`, cor = "ruim", dur = 3 })
	return true
end
function M.tremer(id: string, seg: number?): boolean
	local m = prats[id]
	if not S.Estado.emTurno() or not M.liberado(id) or m:GetAttribute("Tremendo") or m:GetAttribute("Desabada") or agora() < (sossego[id] or 0) then
		return false
	end
	tremores[id] = agora() + (seg or 8)
	m:SetAttribute("Tremendo", true)
	return true
end
function M.defeito(id: string): boolean
	local m = prats[id]
	if not S.Estado.emTurno() or not M.liberado(id) or not Produtos.porId[id].gelado or m:GetAttribute("Defeito") or m:GetAttribute("Desabada") then
		return false
	end
	defeitos[id] = { faltam = PANCADAS, perde = agora() + 4, molha = agora() + 1 }
	m:SetAttribute("Defeito", true)
	return true
end
local function pingar(id: string, d: { faltam: number, perde: number, molha: number }, t: number)
	local m, l = prats[id], Layout.prateleiras[id]
	if t >= d.perde then
		d.perde = t + 4
		m:SetAttribute("Estoque", math.max(0, m:GetAttribute("Estoque") - 1))
	end
	if t >= d.molha then
		d.molha = t + 9
		efeito("faisca", frente(id))
		S.Limpeza.criarPoca(l.abordagem + l.ao * rng:NextNumber(-4, 4) - l.face * 1.5, AGUA, 2.2)
	end
end

-- ===== Interações =====
local ACAO: { [string]: (Player, Model, string) -> () } = {}
function ACAO.repor(p, _, id)
	local c = S.Carga.get(p)
	local coube = M.por(id, c.qtd)
	local resta = c.qtd - coube
	S.Carga.set(p, if resta > 0 then { tipo = "caixa", produto = id, qtd = resta } else nil)
	S.Economia.ganhar(p, R.repor * coube / Produtos.porId[id].porCaixa, "repor")
	if resta == 0 then
		S.Rodada.stat(p, "caixasRepostas", 1)
	end
end
function ACAO.pegarItem(p, _, id)
	if M.tirar(id, 1) then
		local c = { tipo = "item", produto = id }
		daCasa[p] = c
		S.Carga.set(p, c)
	end
end
function ACAO.devolver(p, _, id)
	M.por(id, 1)
	S.Carga.set(p, nil)
end
function ACAO.segurar(p, m, id)
	tremores[id] = nil
	sossego[id] = agora() + 25
	m:SetAttribute("Tremendo", nil)
	S.Economia.ganhar(p, R.segurar, "segurar")
	S.Rodada.stat(p, "consertos", 1)
	efeito("poeira", frente(id))
	aviso({ texto = "Prateleira salva!", sub = `{p.DisplayName} segurou tudo no braço`, cor = "bom", dur = 2.5 })
end
function ACAO.arrumar(p, m, id)
	sossego[id] = agora() + 25
	m:SetAttribute("Desabada", nil)
	S.Economia.ganhar(p, R.conserto, "conserto")
	S.Rodada.stat(p, "consertos", 1)
	efeito("poeira", frente(id))
end
function ACAO.pancada(p, m, id)
	local d = defeitos[id]
	d.faltam -= 1
	efeito("pancada", frente(id))
	S.Economia.ganhar(p, R.conserto / PANCADAS, "conserto")
	if d.faltam <= 0 then
		defeitos[id] = nil
		m:SetAttribute("Defeito", nil)
		S.Rodada.stat(p, "consertos", 1)
	end
end

-- ===== Turno =====
local function capacidade()
	for _, m in prats do
		m:SetAttribute("Capacidade", Config.CAP_PRATELEIRA + 6 * S.Estado.melhoria("prateleira"))
	end
end
-- Deixa a loja pronta para abrir. Roda também no intervalo: vitrine cheia, e nenhum serviço depende da ordem de início.
local function preparar(jogadores: number)
	local nivel = S.Estado.get("Nivel")
	local livres, inicial = Produtos.liberados(nivel), {}
	rng:Shuffle(livres)
	for i, p in livres do -- algumas abrem magras: há o que fazer desde o primeiro segundo
		inicial[p.id] = if i <= jogadores + 1 then rng:NextInteger(3, 5) else Config.PRATELEIRA_INICIAL + rng:NextInteger(-1, 3)
	end
	capacidade()
	for id, m in prats do
		local fechada = Produtos.porId[id].nivel > nivel
		m:SetAttribute("Estoque", inicial[id] or 0)
		m:SetAttribute("Bloqueada", fechada)
		m:SetAttribute("Tremendo", nil)
		m:SetAttribute("Desabada", nil)
		m:SetAttribute("Defeito", nil)
		local tapume = m:FindFirstChild("Tapume")
		if tapume and not fechada then -- o cliente só o esconde; aqui ele barraria os arremessos
			for _, d in tapume:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanCollide = false
					d.CanQuery = false
				end
			end
		end
	end
	for id, m in paletes do
		local fechado = Produtos.porId[id].nivel > nivel
		m:SetAttribute("Bloqueada", fechado)
		m:SetAttribute("Estoque", if fechado then 0 else Config.PALETE_INICIAL)
	end
	forno:SetAttribute("Bloqueada", Produtos.porId.pao.nivel > nivel)
	mudarForno("vazio")
end
function M.aoIniciarTurno(info)
	preparar(info.jogadores)
	turno += 1
	local meu = turno
	task.spawn(function()
		while task.wait(0.1) and turno == meu do
			local t = agora()
			for m, v in voos do
				voar(m, v, t)
			end
			for m, nasceu in caindo do -- item parado vira enfeite: ninguém tropeça e a física descansa
				local corpo = m.PrimaryPart
				if not m.Parent or not corpo or t - nasceu > 8 then
					caindo[m] = nil
				elseif t - nasceu > 1 and corpo.AssemblyLinearVelocity.Magnitude < 0.5 and corpo.Position.Y < 1.6 then
					caindo[m] = nil
					corpo.Anchored = true
					corpo.CanCollide = false
				end
			end
			for id, ate in tremores do
				if t >= ate then
					M.desabar(id)
				end
			end
			for id, d in defeitos do
				pingar(id, d, t)
			end
			vigiarForno(t)
		end
	end)
end
function M.aoTerminarTurno()
	turno += 1
	for _, lista in { caixas, itens } do
		for _, m in lista do
			m:Destroy()
		end
		table.clear(lista)
	end
	for _, t in { voos, caindo, tremores, sossego, defeitos, aGuardar, daCasa } :: { any } do
		table.clear(t)
	end
	preparar(1)
end
function M.iniciar()
	soltos = Instance.new("Folder")
	soltos.Name = "Soltos"
	soltos.Parent = workspace
	local mapa = workspace:WaitForChild("Mercado")
	soMapa.FilterType = Enum.RaycastFilterType.Include
	soMapa.FilterDescendantsInstances = { mapa }
	soMapa.RespectCanCollide = true
	for id in Layout.prateleiras do
		prats[id] = mapa.Prateleiras[id]
	end
	for id in Layout.paletes do
		paletes[id] = mapa.Paletes[id]
	end
	forno = mapa.Forno
	preparar(1)
	S.Estado.inst:GetAttributeChangedSignal("M_prateleira"):Connect(capacidade)
	S.Estado.inst:GetAttributeChangedSignal("Nivel"):Connect(function() -- setor novo só abre entre turnos
		if not S.Estado.emTurno() then
			preparar(1)
		end
	end)

	S.Interacao.registrar("Prateleira", function(p, m, acao)
		ACAO[acao](p, m, m:GetAttribute("Produto"))
	end)
	S.Interacao.registrar("Palete", function(p, m, acao)
		local id, q = m:GetAttribute("Produto"), m:GetAttribute("Estoque")
		if acao == "pegarCaixa" then
			local c = { tipo = "caixa", produto = id, qtd = Produtos.porId[id].porCaixa }
			m:SetAttribute("Estoque", q - 1)
			daCasa[p] = c
			S.Carga.set(p, c)
			return
		end
		local nossa = daCasa[p] == S.Carga.get(p)
		m:SetAttribute("Estoque", q + 1)
		S.Carga.set(p, nil)
		if not nossa and (aGuardar[id] or 0) > 0 then
			aGuardar[id] -= 1
			S.Economia.ganhar(p, R.guardar, "guardar")
			S.Rodada.stat(p, "entregasGuardadas", 1)
		end
	end)
	S.Interacao.registrar("Caixa", function(p, m)
		local c = { tipo = "caixa", produto = m:GetAttribute("Produto"), qtd = m:GetAttribute("Qtd") }
		local nossa = m:GetAttribute("DaCasa")
		if consumir(caixas, m) then
			daCasa[p] = if nossa then c else nil
			S.Carga.set(p, c)
		end
	end)
	S.Interacao.registrar("ItemSolto", function(p, m)
		local id, pos, nossa = m:GetAttribute("Produto"), m:GetPivot().Position, m:GetAttribute("DaCasa")
		if consumir(itens, m) then
			M.por(id, 1)
			efeito("ploc", pos)
			if not nossa then
				S.Economia.ganhar(p, R.recolher, "recolher", pos)
				S.Rodada.stat(p, "itensRecolhidos", 1)
			end
		end
	end)
	S.Interacao.registrar("Forno", function(p, _, acao)
		if acao == "assar" then
			local c = S.Carga.get(p)
			S.Carga.set(p, nil)
			assar(c.qtd)
			S.Economia.ganhar(p, R.assar * c.qtd / Produtos.porId.massa.porCaixa, "assar", BOCA)
		elseif acao == "tirar" then
			mudarForno("vazio")
			S.Carga.set(p, { tipo = "caixa", produto = "pao", qtd = fornada })
			S.Rodada.stat(p, "paesAssados", fornada)
			efeito("forno", BOCA)
		else
			mudarForno("vazio")
			S.Economia.ganhar(p, R.apagar, "apagar", BOCA)
			efeito("agua", BOCA)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		for _, v in voos do
			if v.autor == p then
				v.autor = nil
			end
		end
		task.defer(function() -- depois que Carga largar o que ele tinha na mão
			daCasa[p] = nil
			imune[p] = nil
		end)
	end)
end
return M
