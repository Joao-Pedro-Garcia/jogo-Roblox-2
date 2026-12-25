--!nocheck
-- SIMULADOR ROBLOX HEADLESS (Lune). Abre o .rbxl real, executa o servidor e, se pedido, clientes.
--
-- FIEL:
--  * Propriedades, enums, somente-leitura e valores padrão: banco de reflexão do Lune (versão 0.741).
--    Nome inexistente, tipo errado, escrita em propriedade só de leitura ou NaN dão erro com arquivo:linha.
--  * task/RBXScriptSignal com relógio virtual; sinais nos modos Imediato (última conexão primeiro) e Adiado.
--  * Um DataModel por cliente, com réplica servidor→cliente (instâncias, propriedades, atributos, tags) com
--    latência; instância que o cliente não conhece chega nil no remote; argumentos são copiados.
--  * Destroy trava Parent e corta conexões; instância destruída continua legível; WaitForChild avisa após 5 s.
--  * DataStore por JSON, com latência, falha injetável e vários servidores na mesma nuvem.
--  * Posse de rede: erro ao chamar SetNetworkOwner em peça ancorada, fora do Workspace ou no cliente.
-- APROXIMADO:
--  * Física: gravidade, colisão de caixa por ponto mais próximo, atrito, forças comuns, Touched. Personagem é
--    cinemático (o bot o move); não há empilhamento estável, torque de contato, Rope/Hinge/Spring.
--  * Humanoid: estados, vida, MoveTo em linha reta. Animações e sons só contam tempo (1 s cada). Motor6D.C0 animado
--    não reposiciona peça decorativa.
--  * GUI: AbsoluteSize/Position por UDim2 e AnchorPoint; UIListLayout, UIScale e AutomaticSize não reposicionam.
-- NÃO FAZ: renderização, terreno, Pathfinding, HTTP, compras, RemoteFunction. Método real sem simulação
--  dá erro "[SIMULADOR] ... existe no Roblox mas não é simulado" e aparece no fim da suíte.
local roblox = require("@lune/roblox")
local Classes = require("./classes")
local Dom = require("./dom")
local Fisica = require("./fisica")
local Nuvem = require("./nuvem")
local Relogio = require("./relogio")
local Servicos = require("./servicos")
local VM = require("./vm")
local V3, CF, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum
local noDe, tipoDe, falha, eu, disparar = Dom.noDe, Dom.tipoDe, Dom.falha, Dom.eu, Dom.disparar
local Mundo = {}
Mundo.__index = Mundo
Mundo.Dom, Mundo.Nuvem, Mundo.Relogio, Mundo.Fisica, Mundo.Servicos, Mundo.VM = Dom, Nuvem, Relogio, Fisica, Servicos, VM

local REPLICA = {}
for s in string.gmatch("Workspace ReplicatedStorage ReplicatedFirst Players Lighting SoundService StarterGui StarterPack StarterPlayer Teams TextChatService MaterialService", "%S+") do
	REPLICA[s] = true
end
local SO_DONO = { PlayerGui = true, Backpack = true, StarterGear = true, PlayerScripts = true }

---------------------------------------------------------------- criação
local function registrar(self, dom)
	dom.mundo = self
	Fisica.novo(dom)
	dom.aoTrocarServico = function(no, velho, novo)
		dom.fis:trocou(no, velho, novo)
	end
end
-- opc: { molde, relogio?, nuvem?, semente?, adiado?, studio?, jobId?, dt?, latencia?, ordemSaida? }
function Mundo.novo(opc)
	local r = opc.relogio or Relogio.novo(opc.dt)
	local self = setmetatable({
		relogio = r, nuvem = opc.nuvem or Nuvem.nova(), latencia = opc.latencia or 0.05, semente = opc.semente or 1,
		jogadores = {}, erros = {}, avisos = {}, rede = {}, lote = {}, adiado = opc.adiado or false,
		ordemSaida = opc.ordemSaida or "jogador", clientes = 0, proximoId = 100,
	}, Mundo)
	r.aoErro = r.aoErro or function(dom, msg, tb)
		dom.mundo:registrarErro(dom, msg, tb)
	end
	local dom = Dom.novo(r, {
		nome = opc.jobId or "servidor", servidor = true, adiado = self.adiado,
		avisar = function(d, texto)
			table.insert(self.avisos, { lado = d.nome, texto = texto, t = r.agora })
		end,
	})
	registrar(self, dom)
	self.servidor = dom
	dom.fis.simula = function(m) -- o que o servidor entregou a um cliente de verdade é simulado lá
		local dono = m.raiz.dono and noDe(m.raiz.dono)
		local j = dono and self:jogadorDe(dono)
		return not (j and j.cliente)
	end
	dom.studio, dom.nuvem = opc.studio, self.nuvem
	dom.jogo.v.JobId = opc.jobId or "servidor"
	dom.aoMorrer = function(hum)
		self:morreu(hum)
	end
	dom.aoCarregarPersonagem = function(no)
		self:carregarPersonagem(self:jogadorDe(no))
	end
	dom.aoExpulsar = function(no)
		self:sair(self:jogadorDe(no))
	end
	VM.nova(r, dom, { semente = self.semente })
	for s in REPLICA do
		dom:servico(s)
	end
	dom:instanciar(opc.molde)
	if not Dom.filhoPorNome(dom.ws, "Terrain") then -- todo lugar tem Terrain, mesmo vazio
		Dom.mudarPai(dom:criar("Terrain", "Terrain"), dom.ws)
	end
	local cam = dom:criar("Camera", "Camera")
	Dom.mudarPai(cam, dom.ws)
	dom.ws.v.CurrentCamera = cam.px
	table.insert(r.mundos, self)
	for _, s in { "ServerScriptService", "Workspace" } do
		Dom.cadaDescendente(dom:servico(s), function(no)
			if no.c.nome == "Script" and no.v.Disabled ~= true and no.v.Enabled ~= false then
				dom.vm:rodar(no)
			end
		end)
	end
	r:descarregar()
	return self
end
function Mundo:registrarErro(dom, msg, tb)
	table.insert(self.erros, { lado = dom.nome, texto = msg, tb = tb, t = self.relogio.agora })
end
function Mundo:avancar(seg: number, cond)
	return self.relogio:avancar(seg, cond)
end
-- Tabela Contexto do servidor (S.Estado, S.Rodada...).
function Mundo:S()
	local server = Dom.filhoPorNome(self.servidor:servico("ServerScriptService"), "Server")
	return self.servidor.vm:requerer(Dom.filhoPorNome(server, "Contexto").px)
end
-- Roda f(...) numa thread do DataModel `dom` e avança o tempo até terminar.
function Mundo:executar(dom, f, ...)
	local r, erro
	self.relogio:spawn(dom, function(...)
		local t = table.pack(xpcall(f, function(e)
			return `{tostring(Relogio.texto(e))}\n{debug.traceback("", 2)}`
		end, ...))
		if t[1] then
			r = t
		else
			erro = t[2]
		end
	end, ...)
	self:avancar(120, function()
		return r or erro
	end)
	if not r then
		error(erro or "executar: a função não terminou em 120 s (espera infinita?)", 0)
	end
	return table.unpack(r, 2, r.n)
end
-- f(S, ...) dentro do servidor, com a tabela de serviços do jogo.
function Mundo:noServidor(f, ...)
	return self:executar(self.servidor, f, self:S(), ...)
end

---------------------------------------------------------------- jogadores
local Jogador = {}
Jogador.__index = Jogador
function Mundo:jogadorDe(no)
	for _, j in self.jogadores do
		if j.no == no then
			return j
		end
	end
	return nil
end
-- opc: { nome?, id?, cliente?: boolean, toque?: boolean, tela?, destroiNaReplica?: boolean }
function Mundo:entrar(opc)
	opc = opc or {}
	self.proximoId += 1
	local id = opc.id or self.proximoId
	local nome = opc.nome or "Jogador" .. id
	local dom = self.servidor
	local no = dom:criar("Player", nome)
	no.v.UserId, no.v.DisplayName, no.v.CharacterAppearanceId = id, nome, id
	local j = setmetatable({ no = no, px = no.px, nome = nome, id = id, mundo = self, recebidos = {}, ouvintes = {}, saiu = false }, Jogador)
	table.insert(self.jogadores, j)
	for _, c in { "PlayerGui", "Backpack", "StarterGear" } do
		Dom.mudarPai(dom:criar(c, c), no)
	end
	local players = dom:servico("Players")
	Dom.mudarPai(no, players)
	disparar(players, "PlayerAdded", no.px)
	if opc.cliente then
		self:abrirCliente(j, opc)
	end
	if Dom.ler(players, "CharacterAutoLoads") then
		self.relogio:delay(dom, 0.2, function()
			if not j.saiu then
				self:carregarPersonagem(j)
			end
		end)
	end
	return j
end
local PARTES = {
	{ "UpperTorso", 2, 1.6, 1, 0, 0.8 }, { "LowerTorso", 2, 0.4, 1, 0, -0.2 }, { "Head", 1.2, 1.2, 1.2, 0, 2.2 },
	{ "LeftUpperArm", 1, 1.2, 1, -1.5, 1 }, { "LeftLowerArm", 1, 1.1, 1, -1.5, 0.2 }, { "LeftHand", 1, 0.3, 1, -1.5, -0.5 },
	{ "RightUpperArm", 1, 1.2, 1, 1.5, 1 }, { "RightLowerArm", 1, 1.1, 1, 1.5, 0.2 }, { "RightHand", 1, 0.3, 1, 1.5, -0.5 },
	{ "LeftUpperLeg", 1, 1.4, 1, -0.5, -1 }, { "LeftLowerLeg", 1, 1.2, 1, -0.5, -2 }, { "LeftFoot", 1, 0.3, 1, -0.5, -2.8 },
	{ "RightUpperLeg", 1, 1.4, 1, 0.5, -1 }, { "RightLowerLeg", 1, 1.2, 1, 0.5, -2 }, { "RightFoot", 1, 0.3, 1, 0.5, -2.8 },
}
local JUNTAS = {
	Root = { "HumanoidRootPart", "LowerTorso" }, Waist = { "LowerTorso", "UpperTorso" }, Neck = { "UpperTorso", "Head" },
	LeftShoulder = { "UpperTorso", "LeftUpperArm" }, LeftElbow = { "LeftUpperArm", "LeftLowerArm" }, LeftWrist = { "LeftLowerArm", "LeftHand" },
	RightShoulder = { "UpperTorso", "RightUpperArm" }, RightElbow = { "RightUpperArm", "RightLowerArm" }, RightWrist = { "RightLowerArm", "RightHand" },
	LeftHip = { "LowerTorso", "LeftUpperLeg" }, LeftKnee = { "LeftUpperLeg", "LeftLowerLeg" }, LeftAnkle = { "LeftLowerLeg", "LeftFoot" },
	RightHip = { "LowerTorso", "RightUpperLeg" }, RightKnee = { "RightUpperLeg", "RightLowerLeg" }, RightAnkle = { "RightLowerLeg", "RightFoot" },
}
local ANEXOS = {
	HumanoidRootPart = { "RootAttachment" }, Head = { "HatAttachment", "HairAttachment", "FaceFrontAttachment" }, RightHand = { "RightGripAttachment" },
	LeftHand = { "LeftGripAttachment" }, UpperTorso = { "BodyBackAttachment", "BodyFrontAttachment", "NeckAttachment" }, LowerTorso = { "WaistBackAttachment" },
}
local function montarPersonagem(dom, nome, cf)
	local m = dom:criar("Model", nome)
	local function filho(classe, n, pai, v)
		local x = dom:criar(classe, n)
		for k, val in v or {} do
			x.v[k] = val
		end
		x.p = pai
		table.insert(pai.f, x)
		return x
	end
	local por = {}
	local raiz = filho("Part", "HumanoidRootPart", m, { Size = V3.new(2, 2, 1), CFrame = cf, Transparency = 1, CanCollide = false })
	por.HumanoidRootPart = raiz
	for _, p in PARTES do
		por[p[1]] = filho("MeshPart", p[1], m, { Size = V3.new(p[2], p[3], p[4]), CFrame = cf * CF.new(p[5], p[6], 0), CanCollide = p[1] == "Head" or string.find(p[1], "Torso") ~= nil })
	end
	for n, j in JUNTAS do
		local a, b = por[j[1]], por[j[2]]
		filho("Motor6D", n, b, { Part0 = a.px, Part1 = b.px, C0 = a.v.CFrame:ToObjectSpace(b.v.CFrame) })
	end
	for parte, nomes in ANEXOS do
		for _, a in nomes do
			filho("Attachment", a, por[parte])
		end
	end
	local sp = dom:servico("StarterPlayer")
	local hum = filho("Humanoid", "Humanoid", m, {
		RigType = Enum.HumanoidRigType.R15, HipHeight = 2, DisplayName = nome, WalkSpeed = Dom.ler(sp, "CharacterWalkSpeed"),
		JumpPower = Dom.ler(sp, "CharacterJumpPower"), UseJumpPower = Dom.ler(sp, "CharacterUseJumpPower"),
	})
	filho("Animator", "Animator", hum)
	filho("BodyColors", "Body Colors", m)
	filho("Shirt", "Shirt", m)
	filho("Pants", "Pants", m)
	local chapeu = filho("Accessory", "CabeloQualquer", m)
	local alca = filho("Part", "Handle", chapeu, { Size = V3.new(1, 0.6, 1), CFrame = cf * CF.new(0, 2.8, 0), CanCollide = false })
	filho("Weld", "AccessoryWeld", alca, { Part0 = alca.px, Part1 = por.Head.px, C1 = CF.new(0, 0.6, 0) })
	m.v.PrimaryPart = raiz.px
	return m
end
function Mundo:carregarPersonagem(j)
	if not j or j.saiu then
		return
	end
	local dom = self.servidor
	self:removerPersonagem(j)
	local spawns = {}
	Dom.cadaDescendente(dom.ws, function(no)
		if no.c.nome == "SpawnLocation" and no.v.Enabled ~= false then
			table.insert(spawns, no)
		end
	end)
	self.giro = (self.giro or 0) + 1
	local s = spawns[(self.giro - 1) % math.max(1, #spawns) + 1]
	local cf = if s then Fisica.cfDe(s) * CF.new(0, Dom.ler(s, "Size").Y / 2 + 3, 0) else CF.new(0, 3, 0)
	local m = montarPersonagem(dom, j.nome, cf)
	j.char, j.raiz, j.hum = m, Dom.filhoPorNome(m, "HumanoidRootPart"), Dom.filhoPorNome(m, "Humanoid")
	Dom.cadaDescendente(m, function(no)
		if no.c.eh.BasePart then
			no.personagem, no.dono = j, j.px
		end
	end)
	Dom.definir(j.no, "Character", m.px)
	Dom.mudarPai(m, dom.ws)
	disparar(j.no, "CharacterAdded", m.px)
	disparar(j.no, "CharacterAppearanceLoaded", m.px)
end
function Mundo:removerPersonagem(j)
	local m = j.char
	if m then
		disparar(j.no, "CharacterRemoving", m.px)
		j.char, j.raiz, j.hum = nil, nil, nil
		Dom.definir(j.no, "Character", nil)
		Dom.destruir(m)
	end
end
function Mundo:morreu(hum)
	for _, j in self.jogadores do
		if j.hum == hum then
			self.relogio:delay(self.servidor, Dom.ler(self.servidor:servico("Players"), "RespawnTime"), function()
				if not j.saiu and j.hum == hum then
					self:carregarPersonagem(j)
				end
			end)
		end
	end
end
-- A ordem PlayerRemoving × CharacterRemoving não é garantida pelo Roblox: `ordemSaida` cobre as duas.
function Mundo:sair(j)
	if j.saiu then
		return
	end
	j.saiu = true
	local players = self.servidor:servico("Players")
	if self.ordemSaida == "personagem" then
		self:removerPersonagem(j)
	end
	disparar(players, "PlayerRemoving", j.px)
	self:removerPersonagem(j)
	Dom.destruir(j.no)
	table.remove(self.jogadores, table.find(self.jogadores, j) :: number)
	if j.cliente then
		j.cliente.desligado = true
		self.clientes -= 1
		if self.clientes == 0 then
			self.servidor.replicar = nil
		end
	end
end
-- Encerra o servidor: BindToClose com teto de 30 s. Devolve true se todos os callbacks terminaram.
function Mundo:fechar(jogadoresAntes: boolean?): boolean
	local dom = self.servidor
	local lista = table.clone(self.jogadores)
	if jogadoresAntes then
		for _, j in lista do
			self:sair(j)
		end
	end
	local faltam = 0
	for _, f in dom.aoFechar or {} do
		faltam += 1
		self.relogio:spawn(dom, function()
			f(Enum.CloseReason.DeveloperShutdown)
			faltam -= 1
		end)
	end
	if not jogadoresAntes then
		for _, j in lista do
			self:sair(j)
		end
	end
	self:avancar(30, function()
		return faltam == 0
	end)
	self:matar()
	return faltam == 0
end
-- Queda brusca: nada mais roda neste servidor.
function Mundo:matar()
	self.servidor.desligado = true
	for _, j in self.jogadores do
		if j.cliente then
			j.cliente.desligado = true
		end
	end
	local i = table.find(self.relogio.mundos, self)
	if i then
		table.remove(self.relogio.mundos, i)
	end
end

---------------------------------------------------------------- remotes
-- Copia argumentos como a rede faz e avisa do que se perderia no caminho.
local function empacotar(dom, v, onde: string, prof: number)
	local t = tipoDe(v)
	if t == "table" then
		if prof > 60 then
			falha(`{onde}: tables cannot be cyclic`)
		end
		local r, n, total = {}, #v, 0
		for k, x in v do
			total += 1
			local tk = type(k)
			if (n > 0 and tk ~= "number") or (tk ~= "string" and tk ~= "number") or (n == 0 and tk == "number") then
				dom:avisar(`[SIMULADOR] {onde}: tabela mista, com buracos ou com chave {tipoDe(k)} perde dados na rede ({Dom.posicao()})`)
			end
			r[k] = empacotar(dom, x, onde, prof + 1)
		end
		if n > 0 and total > n then
			for k in r do
				if type(k) ~= "number" or k > n then
					r[k] = nil
				end
			end
		end
		return r
	elseif t == "function" or t == "thread" then
		dom:avisar(`[SIMULADOR] {onde}: {t} não atravessa a rede ({Dom.posicao()})`)
		return nil
	elseif t == "Instance" then
		return v
	elseif type(v) == "userdata" and noDe(v) == nil and type(getmetatable(v)) == "table" then
		falha(`{onde}: Cannot pass {t} through a remote`)
	end
	return v
end
local function pacote(dom, onde: string, ...)
	local r = table.pack(...)
	for i = 1, r.n do
		r[i] = empacotar(dom, r[i], onde, 0)
	end
	return r
end
local function mapear(v, mapa)
	if type(v) == "table" then
		local r = {}
		for k, x in v do
			r[k] = mapear(x, mapa)
		end
		return r
	end
	local no = noDe(v)
	if no and no.c then
		local x = mapa[no]
		return x and x.px or nil
	end
	return v
end
local function mapearTudo(p, mapa)
	local r = { n = p.n }
	for i = 1, p.n do
		r[i] = mapear(p[i], mapa)
	end
	return r
end
-- `chegada` roda para todos os pacotes do quadro antes do primeiro `f`: no Roblox as referências a instâncias são
-- resolvidas ao receber, então dois pedidos simultâneos pela mesma caixa chegam ambos com a caixa ainda viva.
function Mundo:transmitir(f, chegada)
	table.insert(self.rede, { t = self.relogio.agora + self.latencia, f = f, chegada = chegada })
end
-- Remote sem ouvinte guarda os eventos até alguém conectar, como no Roblox.
local function chegar(no, evento: string, args)
	local s = Dom.sinalDe(no, evento)
	if #s.lista == 0 then
		no.guardados = no.guardados or {}
		table.insert(no.guardados, args)
		if #no.guardados == 256 then
			no.dom:avisar(`Remote event invocation queue exhausted for {Dom.caminho(no)}; did you forget to implement {evento}?`)
		end
		return
	end
	s:disparar(table.unpack(args, 1, args.n))
end
local function entregarGuardados(mundo)
	for _, no in mundo.comFila or {} do
		if no.guardados and #Dom.sinalDe(no, no.evento).lista > 0 then
			local g = no.guardados
			no.guardados = nil
			for _, args in g do
				disparar(no, no.evento, table.unpack(args, 1, args.n))
			end
		end
	end
end
function Mundo:paraCliente(remoto, j, p)
	self:transmitir(function()
		if j.saiu then
			return
		end
		table.insert(j.recebidos, { nome = remoto.n, args = p, t = self.relogio.agora })
		local cb = j.ouvintes[remoto.n]
		if cb then
			cb(table.unpack(p, 1, p.n))
		end
		if j.cliente then
			local x = j.cliente.mapa[remoto]
			if x then
				x.evento = "OnClientEvent"
				self.comFila = self.comFila or {}
				if not table.find(self.comFila, x) then
					table.insert(self.comFila, x)
				end
				chegar(x, "OnClientEvent", mapearTudo(p, j.cliente.mapa))
			end
		end
	end)
end
local REMOTE = {
	FireClient = function(px, jogador, ...)
		local no = eu(px, "FireClient")
		if not no.dom.servidor then
			falha("FireClient can only be called from the server")
		end
		local pj = noDe(jogador)
		if not pj or pj.c.nome ~= "Player" then
			falha("FireClient: player argument must be a Player object")
		end
		local p = pacote(no.dom, no.n, ...)
		local j = no.dom.mundo:jogadorDe(pj)
		if j then
			no.dom.mundo:paraCliente(no, j, p)
		end
	end,
	FireAllClients = function(px, ...)
		local no = eu(px, "FireAllClients")
		if not no.dom.servidor then
			falha("FireAllClients can only be called from the server")
		end
		local p = pacote(no.dom, no.n, ...)
		for _, j in no.dom.mundo.jogadores do
			no.dom.mundo:paraCliente(no, j, p)
		end
	end,
	FireServer = function(px, ...)
		local no = eu(px, "FireServer")
		if no.dom.servidor then
			falha("FireServer can only be called from the client")
		end
		local j = no.dom.jogo.j
		j:enviarNo(no.dom.inverso[no], mapearTudo(pacote(no.dom, no.n, ...), no.dom.inverso))
	end,
}
Classes.metodos.RemoteEvent = REMOTE
Classes.metodos.UnreliableRemoteEvent = REMOTE
function Jogador:enviarNo(remoto, p)
	local m = self.mundo
	m:transmitir(function()
		if not self.saiu and remoto and not remoto.morto then
			disparar(remoto, "OnServerEvent", self.px, table.unpack(p, 1, p.n))
		end
	end, function()
		for i = 1, p.n do -- instância que já não existe no servidor chega nil
			local no = noDe(p[i])
			if no and no.c and not no.d and no.c.nome ~= "DataModel" then
				p[i] = nil
			end
		end
	end)
end
-- Bot: o que um cliente (honesto ou não) mandaria pelo remote `nome`.
function Jogador:enviar(nome: string, ...)
	local pasta = Dom.filhoPorNome(self.mundo.servidor:servico("ReplicatedStorage"), "Remotes")
	local r = pasta and Dom.filhoPorNome(pasta, nome)
	assert(r, "remote inexistente: " .. nome)
	local p = table.pack(...)
	for i = 1, p.n do
		p[i] = if type(p[i]) == "function" then nil else p[i]
	end
	self:enviarNo(r, p)
end
-- Últimos argumentos recebidos num remote (nil se nenhum).
function Jogador:ultimo(nome: string)
	for i = #self.recebidos, 1, -1 do
		local r = self.recebidos[i]
		if r.nome == nome then
			return table.unpack(r.args, 1, r.args.n)
		end
	end
	return nil
end
function Jogador:contarRecebidos(nome: string): number
	local n = 0
	for _, r in self.recebidos do
		n += if r.nome == nome then 1 else 0
	end
	return n
end
function Jogador:pos()
	return self.raiz and Fisica.cfDe(self.raiz).Position or nil
end
-- Coloca o personagem ali (o cliente é dono da própria física, então o servidor só recebe a posição).
function Jogador:irPara(p, olhar)
	if not self.raiz then
		return false
	end
	p = V3.new(p.X, 3, p.Z)
	local d = olhar and (olhar - p) * V3.new(1, 0, 1)
	local cf = if d and d.Magnitude > 0.05 then CF.lookAt(p, p + d) else Fisica.cfDe(self.raiz).Rotation + p
	local dom = self.cliente
	local alvo = dom and dom.mapa[self.raiz]
	if alvo then
		dom.fis:mover(alvo, cf)
	else
		self.mundo.servidor.fis:mover(self.raiz, cf)
	end
	return true
end

---------------------------------------------------------------- réplica servidor → cliente
local function replicavel(no, servico): boolean
	if not servico or not REPLICA[servico.c.nome] then
		return false
	end
	local a = no
	while a do
		if a.c.nome == "Camera" and a.p == a.dom.ws then
			return false
		end
		a = a.p
	end
	return true
end
local function foto(no)
	local r = { no = no, c = no.c.nome, n = no.n, v = table.clone(no.v), a = no.a and table.clone(no.a), t = no.t and table.clone(no.t), fonte = no.fonte, f = {} }
	for _, f in no.f do
		if not (f.c.nome == "Camera" and no == no.dom.ws) then
			table.insert(r.f, foto(f))
		end
	end
	return r
end
local function ligarRefs(dom, x, v)
	for k, val in v do
		local alvo = noDe(val)
		if alvo then
			local m = dom.mapa[alvo]
			if m then
				x.v[k] = m.px
			else
				x.v[k] = nil
				dom.orfas[alvo] = dom.orfas[alvo] or {}
				table.insert(dom.orfas[alvo], { x, k })
			end
		end
	end
end
local function plantar(dom, r)
	if SO_DONO[r.c] and r.no.p ~= dom.jogo.j.no then
		return nil -- conteúdo privado de outro jogador
	end
	local x = dom:criar(r.c, r.n)
	x.v, x.a, x.t, x.fonte, x.rep = table.clone(r.v), r.a and table.clone(r.a), r.t and table.clone(r.t), r.fonte, true
	x.personagem = r.no.personagem -- movido por passoPersonagem ou pela rede, nunca pela física
	dom.mapa[r.no], dom.inverso[x] = x, r.no
	for _, f in r.f do
		local y = plantar(dom, f)
		if y then
			y.p = x
			table.insert(x.f, y)
		end
	end
	return x
end
local function resolverRefs(dom, r)
	local x = dom.mapa[r.no]
	if not x then
		return
	end
	ligarRefs(dom, x, r.v)
	local o = dom.orfas[r.no]
	if o then
		dom.orfas[r.no] = nil
		table.insert(dom.chegadas, { x, o })
	end
	for _, f in r.f do
		resolverRefs(dom, f)
	end
end
local function ehMinha(dom, x)
	-- peças do próprio personagem e as que o servidor entregou a este jogador são simuladas aqui
	local s = dom.inverso[x]
	return s and s.dono == dom.jogo.j.px
end
local function trocarPersonagem(x, novo)
	local velho = x.v.Character
	if velho == novo then
		return
	end
	if velho then
		disparar(x, "CharacterRemoving", velho)
	end
	Dom.definir(x, "Character", novo)
	if novo then
		disparar(x, "CharacterAdded", novo)
	end
end
-- Referências que chegaram antes da instância (Player.Character, Weld.Part1...) são ligadas agora.
local function ligarOrfas(dom)
	local l = dom.chegadas
	dom.chegadas = {}
	for _, c in l do
		for _, par in c[2] do
			if par[2] == "Character" and par[1].c.nome == "Player" then
				trocarPersonagem(par[1], c[1].px)
			else
				par[1].px[par[2]] = c[1].px
			end
		end
	end
end
local APLICAR = {
	criar = function(dom, o)
		local pai = dom.mapa[o.pai]
		if not pai then
			return
		end
		if dom.mapa[o.no] then
			Dom.mudarPai(dom.mapa[o.no], pai)
			return
		end
		local x = plantar(dom, o.foto)
		if x then
			resolverRefs(dom, o.foto)
			Dom.mudarPai(x, pai)
			ligarOrfas(dom)
			if x.c.nome == "Player" then
				disparar(dom:servico("Players"), "PlayerAdded", x.px)
				if x.v.Character then
					disparar(x, "CharacterAdded", x.v.Character)
				end
			end
		end
	end,
	mover = function(dom, o)
		local x, pai = dom.mapa[o.no], dom.mapa[o.pai]
		if x and pai then
			Dom.mudarPai(x, pai)
		elseif x then
			Dom.mudarPai(x, nil)
		end
	end,
	remover = function(dom, o)
		local x = dom.mapa[o.no]
		if x then
			if x.c.nome == "Player" then
				disparar(dom:servico("Players"), "PlayerRemoving", x.px)
			end
			local function esquecer(n)
				local s = dom.inverso[n]
				if s then
					dom.mapa[s], dom.inverso[n] = nil, nil
				end
				if not dom.destroiNaReplica and Dom.temConexao(n) then
					table.insert(dom.presas, n)
				end
				for _, f in n.f do
					esquecer(f)
				end
			end
			-- Motor antigo (`destroiNaReplica = false`): no cliente só o Parent virava nil, Destroying não disparava e a
			-- conexão cujo tratador guarda a própria instância nunca era solta. `presas` reproduz esse vazamento.
			if dom.destroiNaReplica then
				esquecer(x)
				Dom.destruir(x)
			else
				Dom.mudarPai(x, nil)
				esquecer(x)
			end
		end
	end,
	prop = function(dom, o)
		local x = dom.mapa[o.no]
		if not x then
			return
		end
		local v = o.v
		if noDe(v) then
			local m = dom.mapa[noDe(v)]
			if not m then
				dom.orfas[noDe(v)] = dom.orfas[noDe(v)] or {}
				table.insert(dom.orfas[noDe(v)], { x, o.k })
			end
			v = m and m.px or nil
		end
		if o.k == "Character" and x.c.nome == "Player" then
			trocarPersonagem(x, v)
		elseif o.k == "CFrame" and x.c.eh.BasePart then
			-- CFrame escrito por script do servidor teleporta até o dono; só o eco da própria posição é ignorado
			if o.eco ~= dom.jogo.j then
				dom.fis:gravar(x, v)
			end
		elseif x.c.props[o.k] and x.c.props[o.k].escreve then
			x.px[o.k] = v
		else
			Dom.definir(x, o.k, v)
		end
	end,
	attr = function(dom, o)
		local x = dom.mapa[o.no]
		if x then
			Dom.definirAtributo(x, o.k, o.v)
		end
	end,
	tag = function(dom, o)
		local x = dom.mapa[o.no]
		if x then
			Dom.marcar(x, o.k, o.v)
		end
	end,
	nome = function(dom, o)
		local x = dom.mapa[o.no]
		if x then
			x.px.Name = o.k
		end
	end,
	fis = function(dom, o)
		for _, par in o.partes do
			local x = dom.mapa[par[1]]
			if x and not ehMinha(dom, x) then
				dom.fis:gravar(x, par[2], true)
			end
		end
	end,
}
-- LocalTransparencyModifier etc. não replicam; o resto das propriedades graváveis, sim.
local NAO_REPLICA = { LocalTransparencyModifier = true, Transform = true, CurrentCamera = true, MoveDirection = true }
function Mundo:ligarReplica()
	local dom = self.servidor
	dom.replicar = function(op, no, a, b, c)
		if op == "pai" then
			local antes, agora = c and REPLICA[c.c.nome], replicavel(no, no.d)
			if agora and antes then
				table.insert(self.lote, { op = "mover", no = no, pai = b })
			elseif agora then
				table.insert(self.lote, { op = "criar", no = no, pai = b })
			elseif antes then
				table.insert(self.lote, { op = "remover", no = no })
			end
		elseif op == "fis" then
			self.mexidas = self.mexidas or {}
			self.mexidas[a] = true
		elseif replicavel(no, no.d) and not (op == "prop" and NAO_REPLICA[a]) then
			table.insert(self.lote, { op = op, no = no, k = a, v = b, eco = self.eco })
		end
	end
end
function Mundo:fimDoQuadro()
	entregarGuardados(self)
	if self.clientes == 0 then
		return
	end
	if self.mexidas and self.relogio.quadro % 3 == 0 then -- ~20 Hz
		for m in self.mexidas do
			local partes = {}
			for _, p in m.partes do
				if p.d == self.servidor.ws then
					table.insert(partes, { p, Fisica.cfDe(p) })
				end
			end
			table.insert(self.lote, { op = "fis", partes = partes })
		end
		self.mexidas = nil
	end
	local lote = self.lote
	if #lote > 0 then
		self.lote = {}
		local pronto, tarde = {}, {}
		for _, o in lote do
			if o.op == "criar" then
				if o.no.morto or not o.no.d then
					continue
				end
				o.foto = foto(o.no)
				if o.no.c.nome == "Model" and Dom.filhoPorNome(o.no, "HumanoidRootPart") then
					-- personagem chega em fatias: CharacterAdded pode disparar no cliente antes dos filhos existirem
					local filhos = o.foto.f
					o.foto.f = {}
					table.insert(tarde, { no = o.no, filhos = filhos })
				end
			end
			table.insert(pronto, o)
		end
		if #tarde > 0 then
			self.relogio:delay(self.servidor, self.relogio.dt * 2, function()
				for _, t in tarde do
					for _, ft in t.filhos do
						if not ft.no.morto and ft.no.p == t.no then
							table.insert(self.lote, { op = "criar", no = ft.no, pai = t.no })
						end
					end
				end
			end)
		end
		self:transmitir(function()
			for _, j in self.jogadores do
				local dom = j.cliente
				if dom then
					for _, o in pronto do
						APLICAR[o.op](dom, o)
					end
				end
			end
		end)
	end
	for _, j in self.jogadores do -- cliente → servidor: posição do que o cliente simula
		local dom = j.cliente
		if dom and dom.minhas and self.relogio.quadro % 3 == 0 then
			local envio = {}
			for raiz in dom.minhas do
				table.insert(envio, { dom.inverso[raiz], Fisica.cfDe(raiz), raiz.vel })
			end
			dom.minhas = nil
			self:transmitir(function()
				self.eco = j
				for _, e in envio do
					local s = e[1]
					if s and s.d == self.servidor.ws and s.dono == j.px then
						local d = (e[2].Position - Fisica.cfDe(s).Position) / (self.relogio.dt * 3)
						self.servidor.fis:mover(s, e[2])
						s.vel = if e[3] and e[3].Magnitude > 0.1 then e[3] elseif d.Magnitude < 80 then d else nil
					end
				end
				self.eco = nil
			end)
		end
	end
end

---------------------------------------------------------------- cliente
function Mundo:abrirCliente(j, opc)
	local r = self.relogio
	self.clientes += 1
	if self.clientes == 1 then
		self.lote = {}
		self:ligarReplica()
	end
	local dom = Dom.novo(r, {
		nome = "cliente " .. j.nome, servidor = false, adiado = self.adiado,
		avisar = function(d, texto)
			table.insert(self.avisos, { lado = d.nome, texto = texto, t = r.agora })
		end,
	})
	registrar(self, dom)
	j.cliente = dom
	dom.jogo.j = j
	dom.mapa, dom.inverso, dom.orfas, dom.chegadas = {}, {}, {}, {}
	dom.presas = {}
	dom.destroiNaReplica = opc.destroiNaReplica ~= false
	dom.nasceu, dom.toque, dom.tela = r.agora, opc.toque, opc.tela
	dom.fis.grupos = self.servidor.fis.grupos
	dom.fis.simula = function(m)
		return not m.raiz.rep or ehMinha(dom, m.raiz) == true
	end
	VM.nova(r, dom, { semente = self.semente + j.id, relogioBase = 7777 + j.id }) -- os.clock diferente do servidor
	if opc.toque then
		local u = dom:servico("UserInputService")
		u.v.TouchEnabled, u.v.KeyboardEnabled, u.v.MouseEnabled = true, false, false
	end
	local fotos = {}
	for _, s in self.servidor.jogo.f do
		if REPLICA[s.c.nome] then
			local x = dom:servico(s.c.nome)
			local ft = foto(s)
			dom.mapa[s], dom.inverso[x] = x, s
			x.a = ft.a
			for k, v in ft.v do
				if not noDe(v) then
					x.v[k] = v
				end
			end
			table.insert(fotos, { x, ft })
		end
	end
	for _, par in fotos do
		for _, f in par[2].f do
			plantar(dom, f)
		end
	end
	for _, par in fotos do
		for _, f in par[2].f do
			resolverRefs(dom, f)
		end
		for _, f in par[2].f do
			local x = dom.mapa[f.no]
			if x then
				Dom.mudarPai(x, par[1])
			end
		end
	end
	local cam = dom:criar("Camera", "Camera")
	cam.v.CFrame = CF.new(0, 20, 40)
	Dom.mudarPai(cam, dom.ws)
	dom.ws.v.CurrentCamera = cam.px
	local eu2 = dom.mapa[j.no]
	dom.jogador = eu2
	dom.replicar = function(op, no, a, b)
		if not no.rep then
			return -- só existe neste cliente
		end
		local raiz = if op == "fis" then no elseif op == "prop" and a == "CFrame" and no.c.eh.BasePart and no.d == dom.ws then dom.fis:montagem(no).raiz else nil
		if raiz and ehMinha(dom, raiz) then
			dom.minhas = dom.minhas or {}
			dom.minhas[raiz] = true
		end
	end
	local scripts = dom:criar("PlayerScripts", "PlayerScripts")
	local pm = dom:criar("ModuleScript", "PlayerModule")
	pm.fonte = "local C = {} function C:Enable() end function C:Disable() end function C:GetMoveVector() return Vector3.zero end return { GetControls = function() return C end, GetCameras = function() return {} end }"
	Dom.mudarPai(pm, scripts)
	for _, f in (Dom.filhoPorNome(dom:servico("StarterPlayer"), "StarterPlayerScripts") or { f = {} }).f do
		local x = Dom.clonar(f)
		Dom.mudarPai(x, scripts)
	end
	Dom.mudarPai(scripts, eu2)
	r:delay(dom, 0.1, function()
		local gui = Dom.filhoPorNome(eu2, "PlayerGui")
		for _, f in dom:servico("StarterGui").f do
			Dom.mudarPai(Dom.clonar(f), gui)
		end
		Dom.cadaDescendente(scripts, function(no)
			if no.c.nome == "LocalScript" and no.v.Disabled ~= true and no.v.Enabled ~= false then
				dom.vm:rodar(no)
			end
		end)
	end)
	return dom
end
-- Contexto (tabela C) do cliente.
function Jogador:C()
	local scripts = Dom.filhoPorNome(self.cliente.jogador, "PlayerScripts")
	return self.cliente.vm:requerer(Dom.filhoPorNome(Dom.filhoPorNome(scripts, "Client"), "Contexto").px)
end
local function usarAparelho(dom, tipo)
	if dom.ultimaEntrada ~= tipo then
		dom.ultimaEntrada = tipo
		disparar(dom:servico("UserInputService"), "LastInputTypeChanged", tipo)
	end
end
-- Entrada falsa: dispara UserInputService e ContextActionService como o motor faria.
function Jogador:entrada(tipo, tecla, estado, pos)
	local dom = self.cliente
	local io = dom:criar("InputObject")
	io.v.UserInputType, io.v.KeyCode, io.v.UserInputState = tipo, tecla or Enum.KeyCode.None, estado
	io.v.Position = pos or V3.new(640, 360, 0)
	dom.teclas = dom.teclas or {}
	local chave = if tecla and tecla ~= Enum.KeyCode.None then tecla else tipo
	dom.teclas[chave] = estado == Enum.UserInputState.Begin or nil
	usarAparelho(dom, tipo)
	local consumida = false
	local lista = {}
	for nome, a in dom.acoes or {} do
		table.insert(lista, { nome = nome, a = a })
	end
	table.sort(lista, function(a, b)
		return a.a.p > b.a.p or (a.a.p == b.a.p and a.nome < b.nome)
	end)
	for _, x in lista do
		if table.find(x.a.teclas, chave) then
			local r
			self.mundo.relogio:spawn(dom, function()
				r = x.a.f(x.nome, estado, io.px)
			end)
			if r ~= Enum.ContextActionResult.Pass then
				consumida = true
				break
			end
		end
	end
	local uis = dom:servico("UserInputService")
	disparar(uis, if estado == Enum.UserInputState.Begin then "InputBegan" elseif estado == Enum.UserInputState.End then "InputEnded" else "InputChanged", io.px, consumida)
	if tecla == Enum.KeyCode.Space and estado == Enum.UserInputState.Begin then
		disparar(uis, "JumpRequest")
	end
end
function Jogador:tecla(tecla, seg: number?)
	self:entrada(Enum.UserInputType.Keyboard, tecla, Enum.UserInputState.Begin)
	self.mundo:avancar(seg or 0.1)
	if self.cliente and not self.saiu then
		self:entrada(Enum.UserInputType.Keyboard, tecla, Enum.UserInputState.End)
	end
end
-- Botão realmente clicável? Todos os ancestrais visíveis e ligados.
function Jogador:visivel(no): boolean
	local a = no
	while a do
		if a.c.eh.GuiObject and Dom.ler(a, "Visible") == false then
			return false
		elseif a.c.eh.LayerCollector then
			return Dom.ler(a, "Enabled") ~= false and a.d ~= nil
		end
		a = a.p
	end
	return false
end
-- Clique ou toque de `seg` segundos no centro do botão, com os eventos do próprio botão e do UserInputService.
function Jogador:clicar(no, seg: number?): boolean
	if not self:visivel(no) then
		return false
	end
	local dom = self.cliente
	local p, t = Servicos.absoluto(no)
	local uis = dom:servico("UserInputService")
	local io = dom:criar("InputObject")
	io.v.UserInputType = if dom.toque then Enum.UserInputType.Touch else Enum.UserInputType.MouseButton1
	io.v.UserInputState, io.v.Position = Enum.UserInputState.Begin, V3.new(p.X + t.X / 2, p.Y + t.Y / 2, 0)
	usarAparelho(dom, io.v.UserInputType)
	disparar(no, "InputBegan", io.px)
	disparar(uis, "InputBegan", io.px, true)
	disparar(no, "MouseButton1Down", io.v.Position.X, io.v.Position.Y)
	self.mundo:avancar(seg or 0.05)
	io.v.UserInputState = Enum.UserInputState.End
	disparar(no, "InputEnded", io.px)
	disparar(uis, "InputEnded", io.px, true)
	if not self.saiu and not no.morto and self:visivel(no) then
		disparar(no, "MouseButton1Up", io.v.Position.X, io.v.Position.Y)
		disparar(no, "MouseButton1Click")
		disparar(no, "Activated", io.px, 1)
	end
	return true
end
-- Personagem local: MoveDirection × WalkSpeed, gravidade, pulo e velocidade imposta por script.
local function passoPersonagem(dom, dt)
	local char = noDe(dom.jogador.v.Character)
	local raiz = char and Dom.filhoPorNome(char, "HumanoidRootPart")
	local hum = char and Dom.filhoPorNome(char, "Humanoid")
	if not raiz or not hum or raiz.d ~= dom.ws or raiz.v.Anchored then
		return
	end
	local cam = noDe(dom.ws.v.CurrentCamera)
	if cam and (Dom.ler(cam, "CameraType") == Enum.CameraType.Custom or not cam.v.CameraType) then
		-- câmera padrão do Roblox, simplificada: atrás e acima, no rumo do personagem
		cam.v.CameraSubject = hum.px
		local r = Fisica.cfDe(raiz)
		cam.v.CFrame = CF.lookAt(r.Position - r.LookVector * V3.new(1, 0, 1) * 12 + V3.new(0, 9, 0), r.Position + V3.new(0, 2, 0))
		cam.v.Focus = CF.new(r.Position)
	end
	local HE = Enum.HumanoidStateType
	local estado = hum.estado or HE.Running
	local solto = estado == HE.Physics or estado == HE.Ragdoll or estado == HE.PlatformStanding or estado == HE.FallingDown or estado == HE.Dead
	local vel = raiz.vel or V3.zero
	local cf = Fisica.cfDe(raiz)
	local chao = 3
	if not solto then
		local d = (hum.v.MoveDirection or V3.zero) * Dom.ler(hum, "WalkSpeed")
		vel = V3.new(d.X, vel.Y, d.Z)
		if d.Magnitude > 0.1 and Dom.ler(hum, "AutoRotate") then
			cf = CF.lookAt(cf.Position, cf.Position + d)
		end
	end
	local noChao = cf.Y <= chao + 0.05
	if hum.pular and noChao and not solto then
		vel = V3.new(vel.X, Dom.ler(hum, "JumpPower"), vel.Z)
		Servicos.estadoHumanoide(hum, HE.Jumping)
	end
	hum.pular = nil
	if not noChao or vel.Y > 0 then
		vel -= V3.new(0, 196.2 * dt, 0)
	else
		vel = V3.new(vel.X * (if solto then 0.92 else 1), 0, vel.Z * (if solto then 0.92 else 1))
	end
	local p = cf.Position + vel * dt
	if p.Y < chao then
		p = V3.new(p.X, chao, p.Z)
		if estado == HE.Jumping or estado == HE.Freefall then
			Servicos.estadoHumanoide(hum, HE.Landed)
			Servicos.estadoHumanoide(hum, HE.Running)
		end
	end
	raiz.vel = vel
	if (p - Fisica.cfDe(raiz).Position).Magnitude > 1e-3 or cf ~= Fisica.cfDe(raiz) then
		dom.fis:mover(raiz, cf.Rotation + p)
	end
end

---------------------------------------------------------------- quadro
function Mundo:rodarQuadro(dt)
	local r = self.relogio
	local n = 0
	while self.rede[n + 1] and self.rede[n + 1].t <= r.agora + 1e-9 do
		n += 1
		if self.rede[n].chegada then
			self.rede[n].chegada()
		end
	end
	local chegaram = table.move(self.rede, 1, n, 1, {})
	if n > 0 then
		self.rede = table.move(self.rede, n + 1, #self.rede, 1, {})
	end
	for _, p in chegaram do
		p.f()
	end
	r:descarregar()
	local doms = { self.servidor }
	for _, j in self.jogadores do
		if j.cliente then
			table.insert(doms, j.cliente)
		end
	end
	for _, j in self.jogadores do -- personagem movido por bot: o servidor enxerga a velocidade de quem anda
		if j.raiz and not j.cliente then
			local p = Fisica.cfDe(j.raiz).Position
			local v = j.antes and (p - j.antes) / dt or V3.zero
			j.raiz.vel = if v.Magnitude > 80 then nil else v -- acima disso foi teleporte
			j.antes = p
		end
	end
	for _, dom in doms do
		local rs = dom.servicos.RunService
		if not dom.servidor then
			passoPersonagem(dom, dt)
			for _, b in table.clone(dom.render or {}) do
				r:spawn(dom, b.f, dt)
			end
			if rs then
				disparar(rs, "PreRender", dt)
				disparar(rs, "RenderStepped", dt)
			end
		end
		if rs then
			disparar(rs, "PreAnimation", dt)
			disparar(rs, "Stepped", r.agora, dt)
			disparar(rs, "PreSimulation", dt)
		end
		dom.fis:passo(dt)
		Servicos.quadro(dom, dt)
		if rs then
			disparar(rs, "PostSimulation", dt)
			disparar(rs, "Heartbeat", dt)
		end
		r:descarregar()
	end
end

---------------------------------------------------------------- diagnóstico
-- Fotografia do que está vivo, para comparar entre turnos.
function Mundo:retrato(dom)
	dom = dom or self.servidor
	Relogio.coletar()
	local inst, total, soltas = {}, 0, {}
	local function contar(no, cam)
		for _, f in no.f do
			total += 1
			local c = if no.c.nome == "PlayerGui" then f.n elseif no.c.eh.LayerCollector then `{no.n}.{f.n}` else cam -- telas: uma linha por bloco
			inst[c] = (inst[c] or 0) + 1
			contar(f, c)
		end
	end
	for _, s in dom.jogo.f do
		for _, f in s.f do
			total += 1
			local c = s.n .. "." .. f.n
			inst[c] = (inst[c] or 0) + 1
			contar(f, c)
		end
	end
	for no in dom.vivos do
		local topo = no
		while topo.p do
			topo = topo.p
		end
		if topo.c.nome ~= "DataModel" and topo.origem then
			soltas[topo.origem] = (soltas[topo.origem] or 0) + 1
		end
	end
	return { total = total, instancias = inst, conexoes = dom:contarConexoes(), threads = self.relogio:contarVivas(dom), soltas = soltas }
end
return Mundo
