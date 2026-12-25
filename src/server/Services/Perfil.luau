-- Persistência com trava de sessão. Se o DataStore falhar, o jogador joga com perfil temporário que NUNCA é salvo.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local Rede = require(RS.Shared.Rede)
local Config = require(RS.Shared.Config)
local Cosmeticos = require(RS.Shared.Cosmeticos)
local Conquistas = require(RS.Shared.Conquistas)
local S = require(script.Parent.Parent.Contexto)
local M = {}
local CHAVE, TRAVA_VENCE, AUTOSAVE = "jogador_", 180, 60
local SESSAO = game.JobId ~= "" and game.JobId or "studio-" .. tostring(os.time())
local store: GlobalDataStore? = nil
local dados: { [Player]: any } = {}
local meta: { [Player]: { salva: boolean, sujo: boolean, enviar: boolean, saiu: boolean? } } = {}
local encerrando = false
local saindo: { [number]: boolean } = {} -- UserId com save final em andamento: quem volta rápido espera por ele

local function novo()
	return {
		v = 1, moedas = 0, moedasTotais = 0, possui = { u_padrao = true, h_nenhum = true, c_padrao = true, f_padrao = true },
		equipado = table.clone(Cosmeticos.padrao), stats = {}, conquistas = {}, titulo = "Estagiário", recorde = 0,
		mercado = { nivel = 1, xp = 0, melhorias = {} }, ultimoDia = 0,
	}
end
-- Completa campos ausentes e descarta tipos errados (dados antigos ou corrompidos).
local function reconciliar(d: any)
	local base = novo()
	if type(d) ~= "table" then
		return base
	end
	for k, v in base do
		if type(d[k]) ~= type(v) then
			d[k] = v
		elseif type(v) == "table" then
			for k2, v2 in v do
				if d[k][k2] == nil or type(d[k][k2]) ~= type(v2) then
					d[k][k2] = v2
				end
			end
		end
	end
	for cat, id in d.equipado do
		local item = Cosmeticos.porId[id]
		if not item or item.cat ~= cat or not d.possui[id] then
			d.equipado[cat] = Cosmeticos.padrao[cat]
		end
	end
	return d
end
M._reconciliar = reconciliar
local function chave(p: Player)
	return CHAVE .. p.UserId
end
local function carregar(p: Player): (any, boolean)
	if not store then
		return novo(), false
	end
	while saindo[p.UserId] do
		task.wait(0.1)
	end
	for tentativa = 1, 6 do
		local ocupado = false
		local ok, r = pcall(function()
			return (store :: any):UpdateAsync(chave(p), function(v)
				v = v or {}
				local t = v.trava
				if t and t.sessao ~= SESSAO and os.time() - t.hora < TRAVA_VENCE and tentativa < 6 then
					ocupado = true
					return nil
				end
				ocupado = false
				v.trava = { sessao = SESSAO, hora = os.time() }
				return v
			end)
		end)
		if ok and r and not ocupado then
			return reconciliar(r.dados), true
		end
		if not p.Parent then
			break
		end
		task.wait(if ocupado then 4 else 2 ^ math.min(tentativa, 4) / 2)
	end
	return novo(), false
end
local function salvar(p: Player, liberar: boolean?): boolean
	local d, m = dados[p], meta[p]
	if not store or not d or not m or not m.salva then
		return false
	end
	m.sujo = false
	for tentativa = 1, 4 do
		if m.saiu and not liberar then
			return false -- o save final já cuida (ou cuidou) deste jogador
		end
		local perdida = false
		local ok, e = pcall(function()
			(store :: any):UpdateAsync(chave(p), function(v)
				v = v or {}
				if m.saiu and not liberar then
					return nil -- autosave atrasado não pode travar de novo o save de quem saiu
				end
				if v.trava and v.trava.sessao ~= SESSAO then
					perdida = true -- outro servidor assumiu: não sobrescrever
					return nil
				end
				v.dados = d
				v.trava = if liberar then nil else { sessao = SESSAO, hora = os.time() }
				return v
			end)
		end)
		if ok then
			if perdida then
				m.salva = false
			end
			return not perdida
		end
		warn(`[Perfil] falha ao salvar ({tentativa}): {e}`)
		task.wait(2 ^ tentativa / 2)
	end
	m.sujo = true
	return false
end
M.salvar = salvar
function M.get(p: Player): any
	return dados[p]
end
local function publicar(p: Player)
	local d = dados[p]
	if not d then
		return
	end
	p:SetAttribute("Titulo", d.titulo)
	p:SetAttribute("Uniforme", d.equipado.uniforme)
	p:SetAttribute("Chapeu", d.equipado.chapeu)
	p:SetAttribute("Ferramenta", d.equipado.ferramenta)
	p:SetAttribute("CarrinhoSkin", d.equipado.carrinho)
	local ls = p:FindFirstChild("leaderstats")
	if ls then
		(ls:FindFirstChild("Moedas") :: IntValue).Value = d.moedas
	end
	Rede.remoto("Perfil"):FireClient(p, {
		moedas = d.moedas, possui = d.possui, equipado = d.equipado, stats = d.stats, conquistas = d.conquistas,
		titulo = d.titulo, recorde = d.recorde, temporario = not meta[p].salva,
	})
end
-- Marca para salvar e reenvia ao cliente (agrupado: no máximo ~4 envios/s).
function M.mudou(p: Player)
	local m = meta[p]
	if not m then
		return
	end
	m.sujo = true
	if not m.enviar then
		m.enviar = true
		task.delay(0.25, function()
			if meta[p] then
				meta[p].enviar = false
				publicar(p)
			end
		end)
	end
end
function M.conquistas(p: Player, stat: string)
	local d = dados[p]
	if not d then
		return
	end
	for _, c in Conquistas do
		if c.stat == stat and not d.conquistas[c.id] and (d.stats[stat] or 0) >= c.alvo then
			d.conquistas[c.id] = true
			S.Economia.ganhar(p, c.premio, "conquista", nil, true)
			Rede.remoto("Aviso"):FireClient(p, { texto = "Conquista: " .. c.nome, sub = `Título "{c.titulo}" liberado  +{c.premio}`, cor = "bom", dur = 5, som = "conquista" })
		end
	end
end
-- ===== Mercado coletivo: usa o melhor nível/melhorias entre os presentes e devolve o progresso a todos. =====
local function aplicarMercado()
	S.Estado.set("XPProx", Config.XP_NIVEL[S.Estado.get("Nivel")] or 0)
end
local function gravarMercado()
	for p, d in dados do
		d.mercado.nivel = math.max(d.mercado.nivel, S.Estado.get("Nivel"))
		if d.mercado.nivel == S.Estado.get("Nivel") then
			d.mercado.xp = math.max(if d.mercado.nivelXp == d.mercado.nivel then d.mercado.xp else 0, S.Estado.get("XP"))
			d.mercado.nivelXp = d.mercado.nivel
		end
		for _, m in Config.MELHORIAS do
			d.mercado.melhorias[m.id] = math.max(d.mercado.melhorias[m.id] or 0, S.Estado.melhoria(m.id))
		end
		if meta[p] then
			meta[p].sujo = true
		end
	end
end
M.gravarMercado = gravarMercado
local function juntarMercado(d: any)
	local e = S.Estado
	local n = math.clamp(math.floor(d.mercado.nivel), 1, Config.NIVEL_MAX)
	if n > e.get("Nivel") then
		e.set("Nivel", n)
		e.set("XP", d.mercado.xp)
	elseif n == e.get("Nivel") then
		e.set("XP", math.max(e.get("XP"), d.mercado.xp))
	end
	for _, m in Config.MELHORIAS do
		e.set("M_" .. m.id, math.clamp(math.max(e.melhoria(m.id), d.mercado.melhorias[m.id] or 0), 0, #m.precos))
	end
	aplicarMercado()
end
function M.xpMercado(v: number)
	local e = S.Estado
	local nivel, xp = e.get("Nivel"), e.get("XP") + v
	while nivel < Config.NIVEL_MAX and xp >= Config.XP_NIVEL[nivel] do
		xp -= Config.XP_NIVEL[nivel]
		nivel += 1
		Rede.remoto("Aviso"):FireAllClients({ texto = `MERCADO NÍVEL {nivel}!`, sub = "Novidades chegam no próximo turno", cor = "bom", dur = 6, som = "nivel" })
		Rede.remoto("Efeito"):FireAllClients("confete", nil, {})
	end
	e.set("Nivel", nivel)
	e.set("XP", xp)
	aplicarMercado()
	gravarMercado()
end
local function entrou(p: Player)
	if dados[p] then
		return
	end
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local mo = Instance.new("IntValue")
	mo.Name = "Moedas"
	mo.Parent = ls
	ls.Parent = p
	local d, salva = carregar(p)
	if not p.Parent then
		if salva then -- saiu durante o carregamento: devolve a trava
			dados[p], meta[p] = d, { salva = true, sujo = true, enviar = false }
			salvar(p, true)
			dados[p], meta[p] = nil, nil
		end
		return
	end
	dados[p], meta[p] = d, { salva = salva, sujo = false, enviar = false }
	juntarMercado(d)
	gravarMercado()
	publicar(p)
	local dia = math.floor(os.time() / 86400)
	if d.ultimoDia < dia then
		d.ultimoDia = dia
		S.Economia.ganhar(p, Config.RECOMPENSA.diario, "diario", nil, true)
	end
	if not salva and not RunService:IsStudio() then
		Rede.remoto("Aviso"):FireClient(p, { texto = "Progresso temporário", sub = "Não conseguimos abrir seu save. Nada será sobrescrito.", cor = "ruim", dur = 8 })
	end
end
function M.iniciar()
	local ok, r = pcall(function()
		return DataStoreService:GetDataStore("MercadoMaluco_v1")
	end)
	store = if ok then r else nil
	if not ok then
		warn("[Perfil] DataStore indisponível; progresso temporário nesta sessão.")
	end
	Players.PlayerAdded:Connect(entrou)
	for _, p in Players:GetPlayers() do
		task.spawn(entrou, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		local m, id = meta[p], p.UserId
		if m then
			m.saiu = true
		end
		if not encerrando then
			saindo[id] = true
			pcall(salvar, p, true)
			saindo[id] = nil
		end
		dados[p], meta[p] = nil, nil
	end)
	S.Interacao.ouvir("Pronto", function(p)
		publicar(p)
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE)
			for p, m in table.clone(meta) do
				if m.salva then
					salvar(p) -- também renova a trava de sessão
					task.wait(0.5)
				end
			end
		end
	end)
	game:BindToClose(function()
		encerrando = true
		local faltam = 0
		for p in table.clone(dados) do
			faltam += 1
			task.spawn(function()
				salvar(p, true)
				faltam -= 1
			end)
		end
		local t = os.clock()
		while faltam > 0 and os.clock() - t < 25 do
			task.wait(0.1)
		end
	end)
end
return M
