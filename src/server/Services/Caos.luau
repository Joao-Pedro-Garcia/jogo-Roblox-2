-- Diretor de acontecimentos e medidor de Caos. Cada acontecimento é um módulo em src/server/Acontecimentos:
--   id, nome, icone, texto (tarefa; texto ou função(ev)), peso (número ou função), tensao (1 pequeno, 2 grande),
--   antes (s de aviso), prazo (s, número ou função), resta (s de turno que precisa sobrar), nivel?, cada? (s entre passos),
--   noPrazo? ("ok" se chegar ao fim é vitória), stats? ({ estatistica = true } conta como ajuda), interacoes? ({ Tipo = f(ev?, p, alvo, acao) })
--   pode() -> boolean, avisar(ev), comecar(ev) -> false cancela, passo(ev) -> "ok"|"falha"|nil, terminar(ev, como), pos?(ev) -> Vector3?, limpar?()
-- `como` = "ok" | "falha" | "cancelado" (fim de turno ou erro). `ev.coisas` e `ev.fios` são destruídos em qualquer desfecho.
-- API: disparar(id) -> boolean, ativo(id) -> ev?, ativos() -> { { id, nome, icone, texto, pos, fim, urgente, prog } }, lista() -> { id },
--      ajudou(id, p, n?), soltarGalinha(pos) -> Model?
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Config = require(RS.Shared.Config)
local Rede = require(RS.Shared.Rede)
local S = require(script.Parent.Parent.Contexto)
local M = {}

local defs: { [string]: any } = {}
local ativos: { any } = {}
local turno = 0 -- muda no começo e no fim: aposenta o laço antigo
local info: any = { modo = Config.MODOS.normal, modoId = "normal", mod = "nenhum", nivel = 1, jogadores = 1 }
local comecou, proximo = 0, 0
local ultimo: string? = nil
local usados: { [string]: number } = {}
local roteiro: { { em: number, id: string } } = {}
local rng = Random.new()
M.rng = rng

-- ===== Ferramentas dos acontecimentos =====
function M.info(): any
	return info
end
function M.aviso(texto: string, sub: string?, cor: string?, dur: number?, som: string?)
	Rede.remoto("Aviso"):FireAllClients({ texto = texto, sub = sub, cor = cor or "caos", dur = dur or 4.5, som = som })
end
function M.efeito(nome: string, pos: Vector3?, dados: any?)
	Rede.remoto("Efeito"):FireAllClients(nome, pos, dados or {})
end
-- Chama outro serviço se ele existir. Erro alheio vira aviso no console, nunca acontecimento travado.
function M.chamar(servico: string, metodo: string, ...): any
	local s = S[servico]
	if not s or type(s[metodo]) ~= "function" then
		return nil
	end
	local ok, r = pcall(s[metodo], ...)
	if not ok then
		warn(`[Caos] {servico}.{metodo}: {r}`)
		return nil
	end
	return r
end
function M.tem(servico: string, metodo: string): boolean
	return S[servico] ~= nil and type(S[servico][metodo]) == "function"
end
function M.mapa(nome: string): Instance?
	local mapa = workspace:FindFirstChild("Mercado")
	return mapa and mapa:FindFirstChild(nome)
end
-- Paga todo mundo que ajudou (e ainda está no jogo). Devolve os nomes para o aviso: "Ana, Beto e Caio".
function M.premiar(ev: any, valor: number, motivo: string, pos: Vector3?, stat: string?): string?
	local nomes = {}
	for p in ev.ajudantes do
		if p.Parent == Players then
			S.Economia.ganhar(p, valor, motivo, pos)
			if stat then
				S.Rodada.stat(p, stat, 1)
			end
			table.insert(nomes, p.DisplayName)
		end
	end
	if #nomes == 0 then
		return nil
	end
	local fim = table.remove(nomes) :: string
	return if #nomes == 0 then fim else table.concat(nomes, ", ") .. " e " .. fim
end

-- ===== Ciclo de vida =====
function M.ativo(id: string): any
	for _, ev in ativos do
		if ev.id == id then
			return ev
		end
	end
	return nil
end
local function valor(v: any, ev: any?): any
	return if type(v) == "function" then v(ev) else v
end
local function publicar()
	local dono = nil
	for _, ev in ativos do
		if ev.fase == "ativo" and (not dono or ev.def.tensao >= dono.def.tensao) then
			dono = ev
		end
	end
	S.Estado.set("Evento", if dono then `{dono.def.icone} {dono.def.nome}` else "")
	S.Estado.set("EventoFim", if dono then dono.fim else 0)
end
local function encerrar(ev: any, como: string)
	local i = table.find(ativos, ev)
	if not i then
		return
	end
	table.remove(ativos, i)
	if ev.def.tensao >= 2 then -- respiro depois de coisa grande
		proximo = math.max(proximo, os.clock() + 10 / info.modo.caos)
	end
	local ok, e = pcall(ev.def.terminar, ev, como)
	if not ok then
		warn(`[Caos] {ev.id}.terminar: {e}`)
	end
	for _, f in ev.fios do
		f:Disconnect()
	end
	for _, c in ev.coisas do
		c:Destroy()
	end
	publicar()
end
function M.ajudou(id: string, p: Player, n: number?)
	local ev = M.ativo(id)
	if ev and p then
		ev.ajudantes[p] = (ev.ajudantes[p] or 0) + (n or 1)
	end
end
local function resta(): number
	return S.Estado.get("FimEm") - workspace:GetServerTimeNow()
end
function M.disparar(id: string): boolean
	local def = defs[id]
	if not def or M.ativo(id) or not S.Estado.emTurno() then
		return false
	end
	local ok, pode = pcall(def.pode)
	if not ok then
		warn(`[Caos] {id}.pode: {pode}`)
	end
	if not ok or not pode then
		return false
	end
	local ev = { id = id, def = def, fase = "aviso", comeca = os.clock() + def.antes, limite = math.huge, passoEm = 0, fim = 0, ajudantes = {}, coisas = {}, fios = {} }
	table.insert(ativos, ev)
	ultimo = id
	usados[id] = (usados[id] or 0) + 1
	local okA, e = pcall(def.avisar, ev)
	if not okA then
		warn(`[Caos] {id}.avisar: {e}`)
		encerrar(ev, "cancelado")
		return false
	end
	return true
end
local function andar(ev: any, agora: number)
	local def = ev.def
	if ev.fase == "aviso" then
		if agora < ev.comeca then
			return
		end
		local prazo = valor(def.prazo, ev)
		ev.fase, ev.limite, ev.fim = "ativo", agora + prazo, workspace:GetServerTimeNow() + prazo
		local ok, r = pcall(def.comecar, ev)
		if not ok then
			warn(`[Caos] {ev.id}.comecar: {r}`)
		end
		if not ok or r == false then
			encerrar(ev, "cancelado")
		else
			publicar()
		end
	elseif agora >= ev.limite then
		encerrar(ev, def.noPrazo or "falha")
	elseif agora >= ev.passoEm then
		ev.passoEm = agora + (def.cada or 0.5) - 0.02
		local ok, r = pcall(def.passo, ev)
		if not ok then
			warn(`[Caos] {ev.id}.passo: {r}`)
			encerrar(ev, "cancelado")
		elseif r then
			encerrar(ev, r)
		end
	end
end
function M.lista(): { string }
	local r = {}
	for id in defs do
		table.insert(r, id)
	end
	table.sort(r)
	return r
end
function M.ativos(): { any }
	local r = {}
	for _, ev in ativos do
		if ev.fase == "ativo" then
			local ok, pos = pcall(ev.def.pos or function() end, ev)
			table.insert(r, {
				id = ev.id, nome = ev.def.nome, icone = ev.def.icone, texto = valor(ev.def.texto, ev), pos = if ok then pos else nil,
				fim = ev.fim, urgente = true, prog = ev.prog,
			})
		end
	end
	return r
end
function M.soltarGalinha(pos: Vector3): Model?
	return if defs.galinhas and S.Estado.emTurno() then defs.galinhas.soltar(pos) else nil
end

-- ===== Direção =====
-- Segundos entre um acontecimento e o próximo.
local function ritmo(): number
	local calmo = if S.Estado.get("Turno") <= 1 then 1.25 else 1
	return (34 - 1.5 * math.min(#Players:GetPlayers(), 8)) * calmo * rng:NextNumber(0.8, 1.2) / info.modo.caos
end
local function tensao(): (number, number)
	local soma, grandes = 0, 0
	for _, ev in ativos do
		soma += ev.def.tensao
		grandes += if ev.def.tensao >= 2 then 1 else 0
	end
	return soma, grandes
end
local function sortear(agora: number): string?
	local soma, grandes = tensao()
	local orcamento = (if info.modo.caos >= 2 then 5 elseif info.modo.caos > 1 then 4 else 3) + (if #Players:GetPlayers() >= 5 then 1 else 0)
	local leve = S.Estado.get("Turno") <= 1 and agora - comecou < 90
	local tempo, total, opcoes = resta(), 0, {}
	for id, def in defs do
		local grande = def.tensao >= 2
		if id == ultimo or M.ativo(id) or info.nivel < (def.nivel or 1) or tempo < def.resta or soma + def.tensao > orcamento or (grande and (grandes >= 2 or leve)) then
			continue
		end
		local ok, pode = pcall(def.pode)
		if ok and pode then
			local peso = valor(def.peso) * 0.35 ^ (usados[id] or 0)
			total += peso
			table.insert(opcoes, { id = id, peso = peso })
		end
	end
	local r = rng:NextNumber() * total
	for _, o in opcoes do
		r -= o.peso
		if r <= 0 then
			return o.id
		end
	end
	return nil
end
local function dirigir(agora: number)
	local marcado = roteiro[1]
	if marcado then
		local falta = marcado.em - (agora - comecou)
		if falta <= 0 then
			table.remove(roteiro, 1)
			if M.disparar(marcado.id) then
				proximo = math.max(proximo, agora + ritmo())
			end
			return
		elseif falta < 14 then
			return -- abre espaço para o que está marcado
		end
	end
	if agora < proximo then
		return
	end
	-- Loja pegando fogo por conta própria: o diretor dá um tempo (menos na Sexta Maluca).
	if S.Estado.get("Caos") >= 80 and info.modo.caos < 2 then
		proximo = agora + 5
		return
	end
	local id = sortear(agora)
	proximo = agora + (if id and M.disparar(id) then ritmo() else 3)
end

-- ===== Medidor =====
local PESO: { [string]: (Instance) -> number } = {
	Poca = function(i)
		return 2 + 3 * (i:GetAttribute("Sujeira") or 1)
	end,
	ItemSolto = function()
		return 0.8
	end,
	Galinha = function()
		return 5
	end,
	Cliente = function(i)
		local e = i:GetAttribute("Estado")
		return if e == "bravo" or e == "fugindo" then 6 elseif e == "perdido" or e == "caido" then 2 else 0
	end,
	Prateleira = function(i)
		if i:GetAttribute("Bloqueada") then
			return 0
		end
		return (if i:GetAttribute("Desabada") then 12 elseif i:GetAttribute("Tremendo") then 8 else 0)
			+ (if i:GetAttribute("Defeito") then 7 else 0)
			+ (if i:GetAttribute("Estoque") == 0 then 3 else 0)
	end,
	Forno = function(i)
		return if i:GetAttribute("Estado") == "queimado" then 9 else 0
	end,
	Registradora = function(i)
		return if i:GetAttribute("Travado") then 5 else 0
	end,
	Carrinho = function(i)
		return if i:GetAttribute("Desgovernado") then 5 else 0
	end,
}
local function medir()
	local n = (100 - S.Estado.get("Reputacao")) * 0.12
	for _, ev in ativos do
		n += if ev.fase ~= "ativo" then 0 elseif ev.def.tensao >= 2 then 22 else 8
	end
	for _, i in CollectionService:GetTagged("Interativo") do
		local f = PESO[i:GetAttribute("Tipo")]
		if f and i:IsDescendantOf(workspace) then
			n += f(i)
		end
	end
	-- sobe rápido, desce com calma
	local atual = S.Estado.get("Caos")
	S.Estado.set("Caos", math.floor(math.clamp(atual + math.clamp(n - atual, -8, 20), 0, 100) + 0.5))
end

-- ===== Turno =====
function M.aoIniciarTurno(i: any)
	turno += 1
	local meu = turno
	info = i
	comecou, ultimo, usados, roteiro = os.clock(), nil, {}, {}
	proximo = comecou + math.min(ritmo(), 26)
	if S.Estado.get("Turno") <= 1 then
		-- Primeira impressão do servidor: começa manso, galinhas aos 30 s e a melancia como gran finale.
		proximo = comecou + 50
		roteiro = { { em = 28, id = "galinhas" }, { em = 112, id = "melancia" } }
	end
	for id, def in defs do
		if def.aoIniciarTurno then
			local ok, e = pcall(def.aoIniciarTurno, i)
			if not ok then
				warn(`[Caos] {id}.aoIniciarTurno: {e}`)
			end
		end
	end
	task.spawn(function()
		local segundo = 0
		while turno == meu and S.Estado.emTurno() do
			local agora = os.clock()
			for _, ev in table.clone(ativos) do
				andar(ev, agora)
			end
			for id, def in defs do
				if def.sempre then
					local ok, e = pcall(def.sempre, agora)
					if not ok then
						warn(`[Caos] {id}.sempre: {e}`)
					end
				end
			end
			if agora >= segundo then
				segundo = agora + 1
				local ok, e = pcall(dirigir, agora)
				local ok2, e2 = pcall(medir)
				if not ok or not ok2 then
					warn(`[Caos] {e or e2}`)
				end
			end
			task.wait(0.1)
		end
	end)
end
function M.aoTerminarTurno()
	turno += 1
	roteiro = {}
	for _, ev in table.clone(ativos) do
		encerrar(ev, "cancelado")
	end
	for id, def in defs do
		if def.limpar then
			local ok, e = pcall(def.limpar)
			if not ok then
				warn(`[Caos] {id}.limpar: {e}`)
			end
		end
	end
	S.Estado.set("Caos", 0)
end
function M.iniciar()
	for _, mod in script.Parent.Parent.Acontecimentos:GetChildren() do
		if mod:IsA("ModuleScript") then
			local ok, def = pcall(require, mod)
			if ok then
				defs[def.id] = def
				for tipo, f in def.interacoes or {} do
					S.Interacao.registrar(tipo, function(p, alvo, acao)
						f(M.ativo(def.id), p, alvo, acao)
					end)
				end
			else
				warn(`[Caos] {mod.Name} não carregou: {def}`)
			end
		end
	end
	S.Rodada.aoStat:Connect(function(p, stat, n)
		for _, ev in ativos do
			if ev.fase == "ativo" and ev.def.stats and ev.def.stats[stat] then
				M.ajudou(ev.id, p, n)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		for _, ev in ativos do
			ev.ajudantes[p] = nil
		end
	end)
end
return M
