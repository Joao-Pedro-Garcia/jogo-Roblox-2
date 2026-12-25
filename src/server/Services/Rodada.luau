-- Ciclo: Intervalo (voto) → Turno → Resultado → repete. Chama aoIniciarTurno(info)/aoTerminarTurno() nos serviços.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Rede = require(RS.Shared.Rede)
local Config = require(RS.Shared.Config)
local Sinal = require(RS.Shared.Sinal)
local S = require(script.Parent.Parent.Contexto)
local M = {}
M.aoStat = Sinal.novo() -- (jogador, stat, n)
M.escala = 1 -- testes aceleram o relógio das fases com isto
local votos: { [Player]: string } = {}
local estat: { [Player]: { [string]: number } } = {}
local rng = Random.new()

function M.stat(p: Player, nome: string, n: number)
	if not S.Estado.emTurno() then
		return
	end
	local e = estat[p]
	if not e then
		e = {}
		estat[p] = e
	end
	e[nome] = (e[nome] or 0) + n
	local perfil = S.Perfil.get(p)
	if perfil then
		perfil.stats[nome] = (perfil.stats[nome] or 0) + n
		S.Perfil.conquistas(p, nome)
	end
	M.aoStat:Fire(p, nome, n)
end
-- Cada serviço pago estende o relógio no modo Contra o Relógio.
function M.servico(_p: Player)
	local modo = Config.MODOS[S.Estado.get("Modo")]
	if modo.tempoExtra and S.Estado.emTurno() then
		local agora = workspace:GetServerTimeNow()
		S.Estado.set("FimEm", math.min(S.Estado.get("FimEm") + modo.tempoExtra / math.max(1, #Players:GetPlayers() * 0.7), agora + 90))
	end
end
local function contarVotos()
	local n = {}
	for _, v in votos do
		n[v] = (n[v] or 0) + 1
	end
	for id in Config.MODOS do
		S.Estado.set("Votos_" .. id, n[id] or 0)
	end
	return n
end
local function escolherModo(): string
	local n, melhor, empate = contarVotos(), 0, {}
	for id, q in n do
		if q > melhor then
			melhor, empate = q, { id }
		elseif q == melhor then
			table.insert(empate, id)
		end
	end
	return if #empate > 0 then empate[rng:NextInteger(1, #empate)] else "normal"
end
local function sortearModificador()
	if S.Estado.get("Turno") <= 1 then
		return Config.MODIFICADORES[1]
	end
	local total = 0
	for _, m in Config.MODIFICADORES do
		total += m.peso
	end
	local r = rng:NextNumber() * total
	for _, m in Config.MODIFICADORES do
		r -= m.peso
		if r <= 0 then
			return m
		end
	end
	return Config.MODIFICADORES[1]
end
local function chamar(metodo: string, ...)
	for nome, s in S do
		if type(s) == "table" and s ~= M and type(s[metodo]) == "function" then
			local ok, e = pcall(s[metodo], ...)
			if not ok then
				warn(`[Mercado] {nome}.{metodo}: {e}`)
			end
		end
	end
end
local function fase(nome: string, dur: number)
	S.Estado.set("FimEm", workspace:GetServerTimeNow() + dur * M.escala)
	S.Estado.set("Fase", nome)
end
local function esperar(cond: (() -> boolean)?)
	while workspace:GetServerTimeNow() < S.Estado.get("FimEm") do
		if cond and cond() then
			return
		end
		task.wait(0.25)
	end
end
local PREMIOS = {
	{ stat = "cestas", nome = "Cestinha do Turno", icone = "🏀" },
	{ stat = "ladroes", nome = "Xerife da Gôndola", icone = "🤠" },
	{ stat = "galinhas", nome = "Encantador de Galinhas", icone = "🐔" },
	{ stat = "tombos", nome = "Melhor Amigo do Chão", icone = "🤕" },
	{ stat = "trombadas", nome = "Barbeiro do Carrinho", icone = "💥" },
	{ stat = "clientesAtendidos", nome = "Dedo Nervoso do Caixa", icone = "💳" },
	{ stat = "pocasLimpas", nome = "Realeza do Rodo", icone = "🧽" },
	{ stat = "caixasRepostas", nome = "Coluna de Aço", icone = "📦" },
}
local function resumo()
	local receita = S.Estado.get("Receita")
	local estrelas = 0
	for i = 1, 3 do
		if receita >= S.Estado.get("Meta" .. i) then
			estrelas = i
		end
	end
	-- Reputação no chão custa uma estrela: caos ignorado tem consequência.
	if S.Estado.get("Reputacao") < 35 then
		estrelas = math.max(0, estrelas - 1)
	end
	local jogadores = {}
	for _, p in Players:GetPlayers() do
		local perfil = S.Perfil.get(p)
		if perfil and estat[p] then
			if estrelas > 0 then
				M.statDireto(p, "estrelas", estrelas)
				S.Economia.ganhar(p, estrelas * Config.RECOMPENSA.estrela * Config.MODOS[S.Estado.get("Modo")].premio, "estrelas", nil, true)
			end
			M.statDireto(p, "turnos", 1)
			local moedas = p:GetAttribute("MoedasTurno") or 0
			local recorde = moedas > (perfil.recorde or 0)
			if recorde then
				perfil.recorde = moedas
			end
			S.Perfil.mudou(p)
			table.insert(jogadores, { id = p.UserId, nome = p.DisplayName, moedas = moedas, recorde = recorde, stats = table.clone(estat[p]) })
		end
	end
	table.sort(jogadores, function(a, b)
		return a.moedas > b.moedas
	end)
	local premios, usados = {}, {}
	for _, pr in PREMIOS do
		local melhor, val = nil, 0
		for _, j in jogadores do
			local v = j.stats[pr.stat] or 0
			if v > val and not usados[j.id] then
				melhor, val = j, v
			end
		end
		if melhor then
			usados[melhor.id] = true
			table.insert(premios, { nome = pr.nome, icone = pr.icone, jogador = melhor.nome, valor = val })
		end
	end
	local r = { receita = receita, estrelas = estrelas, metas = { S.Estado.get("Meta1"), S.Estado.get("Meta2"), S.Estado.get("Meta3") }, reputacao = S.Estado.get("Reputacao"), modo = S.Estado.get("Modo"), jogadores = jogadores, premios = premios }
	if S.Recordes then
		r.recordeEquipe = S.Recordes.registrar(receita, jogadores)
	end
	Rede.remoto("Resumo"):FireAllClients(r)
	return r
end
-- Estatística permanente fora do turno (estrelas, turnos).
function M.statDireto(p: Player, nome: string, n: number)
	local perfil = S.Perfil.get(p)
	if perfil then
		perfil.stats[nome] = (perfil.stats[nome] or 0) + n
		S.Perfil.conquistas(p, nome)
	end
end
function M.umTurno()
	votos = {}
	contarVotos()
	fase(Config.FASES.Intervalo, Config.TEMPO_INTERVALO)
	esperar()
	while #Players:GetPlayers() == 0 do
		task.wait(1)
	end
	local modoId = escolherModo()
	local modo = Config.MODOS[modoId]
	S.Estado.soma("Turno", 1)
	local mod = sortearModificador()
	S.Estado.set("Modo", modoId)
	S.Estado.set("Modificador", mod.id)
	S.Estado.set("ModNome", mod.nome)
	S.Estado.set("ModDesc", mod.desc)
	local n = math.max(1, #Players:GetPlayers())
	local nivel = S.Estado.get("Nivel")
	local meta = Config.META_BASE * (1 + 0.45 * (n - 1)) * (1 + 0.18 * (nivel - 1)) * modo.clientes
	for i, k in { 1, 1.7, 2.6 } do
		S.Estado.set("Meta" .. i, math.floor(meta * k / 10 + 0.5) * 10)
	end
	S.Estado.set("Receita", 0)
	S.Estado.set("Reputacao", 100)
	S.Estado.set("Caos", 0)
	estat = {}
	for _, p in Players:GetPlayers() do
		estat[p] = {}
		p:SetAttribute("MoedasTurno", 0)
		p:SetAttribute("Combo", 0)
	end
	fase(Config.FASES.Turno, modo.tempo)
	chamar("aoIniciarTurno", { modo = modo, modoId = modoId, mod = mod.id, nivel = nivel, jogadores = n })
	esperar(function()
		return #Players:GetPlayers() == 0
	end)
	fase(Config.FASES.Resultado, Config.TEMPO_RESULTADO)
	chamar("aoTerminarTurno")
	resumo()
	esperar()
end
function M.iniciar()
	contarVotos()
	S.Interacao.ouvir("Votar", function(p, id)
		if type(id) ~= "string" or S.Estado.get("Fase") ~= "Intervalo" then
			return
		end
		local modo = Config.MODOS[id]
		if modo and S.Estado.get("Nivel") >= modo.nivel then
			votos[p] = id
			contarVotos()
		end
	end)
	-- Quem entra no meio do turno participa, com estatística zerada.
	local function entrou(p)
		p:SetAttribute("MoedasTurno", 0)
		if S.Estado.emTurno() then
			estat[p] = estat[p] or {}
		end
	end
	Players.PlayerAdded:Connect(entrou)
	Players.PlayerRemoving:Connect(function(p)
		votos[p] = nil
		estat[p] = nil
		contarVotos()
	end)
end
function M.rodar()
	while true do
		local ok, e = xpcall(M.umTurno, debug.traceback)
		if not ok then
			warn("[Mercado] turno abortado: " .. tostring(e))
			chamar("aoTerminarTurno")
			task.wait(2)
		end
	end
end
return M
