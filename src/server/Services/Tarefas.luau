-- Quadro de tarefas: a cada segundo lê o estado real da loja e manda a cada jogador as 6 coisas mais urgentes.
-- Também sorteia as 3 metas coletivas do turno e conduz quem está no primeiro turno.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Produtos = require(RS.Shared.Produtos)
local Rede = require(RS.Shared.Rede)
local S = require(script.Parent.Parent.Contexto)
local M = {}
local rng = Random.new()
local turno = 0
local metas: { { stat: string, texto: string, atual: number, alvo: number, feito: boolean } } = {}
type Tarefa = { id: string, icone: string, texto: string, pos: Vector3?, urgente: boolean?, prog: number?, peso: number }
-- { stat, texto, alvo base, extra por jogador, nível mínimo }
local MOLDES = {
	{ "caixasRepostas", "Repor caixas", 6, 4, 1 }, { "cestas", "Repor arremessando", 2, 2, 1 }, { "clientesAtendidos", "Atender no caixa", 6, 4, 1 },
	{ "pocasLimpas", "Limpar poças", 3, 2, 1 }, { "itensRecolhidos", "Recolher itens do chão", 8, 5, 1 }, { "entregasGuardadas", "Guardar caixas da entrega", 4, 2, 1 },
	{ "pedidosFeitos", "Completar pedidos", 1, 1, 1 }, { "ajudas", "Ajudar clientes perdidos", 2, 1, 1 }, { "consertos", "Consertar coisas", 3, 1, 1 },
	{ "paesAssados", "Assar pães", 12, 6, 2 },
}
local ALTO = Vector3.new(0, 4, 0)

local function nome(id: string): string
	return Produtos.porId[id].nome
end
local function sortearMetas(info)
	metas = {}
	local lista = {}
	for _, m in MOLDES do
		if info.nivel >= m[5] :: number then
			table.insert(lista, m)
		end
	end
	rng:Shuffle(lista)
	for i = 1, 3 do
		local m = lista[i]
		metas[i] = { stat = m[1], texto = m[2], atual = 0, alvo = m[3] + m[4] * (info.jogadores - 1), feito = false }
	end
end
local function contou(_, stat: string, n: number)
	for _, m in metas do
		if m.stat == stat and not m.feito then
			m.atual = math.min(m.alvo, m.atual + n)
			if m.atual >= m.alvo then
				m.feito = true
				for _, p in Players:GetPlayers() do
					S.Economia.ganhar(p, Config.RECOMPENSA.meta, "meta")
				end
				Rede.remoto("Aviso"):FireAllClients({ texto = "Meta batida!", sub = `{m.texto}: {m.alvo}`, cor = "bom", dur = 3, som = "conquista" })
			end
		end
	end
end
-- Insumo a buscar para abastecer `id`: palete com estoque, caixa solta ou nada (esperar entrega).
local function origem(id: string): Vector3?
	local palete = S.Estoque.palete(id)
	if palete and palete:GetAttribute("Estoque") > 0 then
		return palete:GetPivot().Position + ALTO
	end
	local insumo = Produtos.insumo(id)
	for _, m in workspace.Soltos:GetChildren() do
		if m:GetAttribute("Tipo") == "Caixa" and m:GetAttribute("Produto") == insumo then
			return (m :: Model):GetPivot().Position + ALTO
		end
	end
	return nil
end
local function daLoja(): { Tarefa }
	local t: { Tarefa } = {}
	local function por(peso: number, id: string, icone: string, texto: string, pos: Vector3?, urgente: boolean?, prog: number?)
		table.insert(t, { id = id, icone = icone, texto = texto, pos = pos, urgente = urgente or nil, prog = prog, peso = peso })
	end
	for _, ev in S.Caos.ativos() do
		por(100, "ev_" .. ev.id, ev.icone, ev.texto, ev.pos, true, ev.prog)
	end
	for _, p in Produtos.liberados(S.Estado.get("Nivel")) do
		local m = S.Estoque.prateleira(p.id)
		if not m or m:GetAttribute("Bloqueada") then
			continue
		end
		local l = Layout.prateleiras[p.id]
		local pos, q = l.abordagem + ALTO, m:GetAttribute("Estoque")
		if m:GetAttribute("Tremendo") then
			por(110, "treme_" .. p.id, "💪", `Segure {p.nome}!`, pos, true)
		elseif m:GetAttribute("Desabada") then
			por(85, "desab_" .. p.id, "🔨", `Arrume a prateleira: {p.nome}`, pos, true)
		elseif m:GetAttribute("Defeito") then
			por(80, "def_" .. p.id, "👊", "Geladeira pifou: dê umas pancadas", pos, true)
		elseif q <= Config.ESTOQUE_BAIXO then
			local de = origem(p.id)
			if de then
				por((if q == 0 then 72 else 44) - q, "repor_" .. p.id, "📦", (if q == 0 then "ACABOU: " else "Repor ") .. p.nome, de, q == 0)
			end
		end
	end
	for i, l in Layout.caixas do
		local fila = #S.Clientes.fila(i)
		local m = workspace.Mercado.Caixas["Caixa" .. l.id]
		if l.auto and m:GetAttribute("Travado") then
			por(66, "trava", "👊", "Autoatendimento emburrou", l.balcao + ALTO, true)
		elseif not l.auto and m:GetAttribute("Operador") == 0 and i == 1 then
			local total = #S.Clientes.fila(3) + #S.Clientes.fila(2) + fila
			if total >= 2 then
				por(50 + total * 4, "operar", "💳", `{total} na fila: opere o caixa`, l.operador + ALTO, total >= 5)
			end
		end
	end
	local forno = workspace.Mercado:FindFirstChild("Forno")
	local estado = forno and forno:GetAttribute("Estado")
	if estado == "pronto" then
		por(78, "forno", "🥖", "Pão pronto: tire do forno!", Layout.forno.pos + ALTO, true)
	elseif estado == "queimado" then
		por(82, "forno", "🧯", "Apague o forno", Layout.forno.pos + ALTO, true)
	end
	local poca = S.Limpeza.pocas()[1]
	if poca then
		local n = #S.Limpeza.pocas()
		por(38 + n * 5, "poca", "🧽", if n == 1 then "Limpar a poça" else `Limpar {n} poças`, poca:GetPivot().Position + ALTO, n >= 4)
	end
	local ped = S.Pedidos.atual()
	if ped then
		for _, i in ped.itens do
			if not i.feito then
				por(if ped.absurdo then 76 else 48, "pedido", "🎁", `Pedido: levar {nome(i.produto)}`, Layout.prateleiras[i.produto].abordagem + ALTO, ped.absurdo)
				break
			end
		end
	end
	local chao, umItem = 0, nil
	for _, m in workspace.Soltos:GetChildren() do
		if m:GetAttribute("Tipo") == "ItemSolto" then
			chao += 1
			umItem = umItem or m
		end
	end
	if chao >= 4 then
		por(30 + math.min(chao, 20), "chao", "🖐️", `Recolher {chao} itens do chão`, (umItem :: Model):GetPivot().Position + ALTO)
	end
	local entrega = S.Entregas.naZona()
	if entrega > 0 then
		por(28 + entrega, "entrega", "🚚", `Guardar entrega ({entrega} caixas)`, Layout.zonaEntrega.centro + ALTO)
	end
	for _, m in S.Clientes.lista() do
		local quer = m:GetAttribute("Pedindo")
		if quer and quer ~= "" then
			por(58, "quer", "🙋", `Cliente quer {nome(quer)}`, S.Clientes.posicaoDe(m) + ALTO * 1.6, (m:GetAttribute("Paciencia") or 1) < 0.35)
			break
		elseif m:GetAttribute("Estado") == "perdido" then
			por(40, "perdido", "👉", "Cliente perdido: mostre o caminho", S.Clientes.posicaoDe(m) + ALTO * 1.6)
			break
		end
	end
	table.sort(t, function(a, b)
		return a.peso > b.peso
	end)
	return t
end
-- O que ESTE jogador deveria fazer agora: a carga na mão manda; no primeiro turno, o passo a passo.
local function pessoal(p: Player): Tarefa?
	local c = S.Carga.get(p)
	local perfil = S.Perfil.get(p)
	if p:GetAttribute("Caixa") then
		return nil
	end
	if c and c.tipo == "caixa" then
		if c.produto == "massa" then
			return { id = "mao", icone = "🔥", texto = "Leve a massa ao forno", pos = Layout.forno.abordagem + ALTO, peso = 0 }
		end
		return { id = "mao", icone = "📥", texto = `Leve até a prateleira: {nome(c.produto)}`, pos = Layout.prateleiras[c.produto].abordagem + ALTO, peso = 0 }
	elseif c and c.tipo == "galinha" then
		return { id = "mao", icone = "🐔", texto = "Leve a galinha ao galinheiro", pos = Layout.galinheiro + ALTO, peso = 0 }
	elseif c and c.tipo == "item" then
		local ped = S.Pedidos.atual()
		for _, i in if ped then ped.itens else {} do
			if not i.feito and i.produto == c.produto then
				return { id = "mao", icone = "🎁", texto = "Entregue no balcão de pedidos", pos = Layout.pedidos.abordagem + ALTO, peso = 0 }
			end
		end
		for _, m in S.Clientes.lista() do
			if m:GetAttribute("Pedindo") == c.produto then
				return { id = "mao", icone = "🎁", texto = "Entregue ao cliente", pos = S.Clientes.posicaoDe(m) + ALTO * 1.6, peso = 0 }
			end
		end
		return nil
	end
	if perfil and (perfil.stats.turnos or 0) == 0 and not c then
		if (perfil.stats.caixasRepostas or 0) == 0 then
			local pior, menos = nil, math.huge
			for _, x in Produtos.liberados(1) do
				local q, de = S.Estoque.estoque(x.id), origem(x.id)
				if de and q < menos then
					pior, menos = x, q
				end
			end
			if pior then
				return { id = "guia", icone = "📦", texto = `Pegue uma caixa de {pior.nome}`, pos = origem(pior.id), peso = 0 }
			end
		elseif (perfil.stats.clientesAtendidos or 0) == 0 then
			local m = workspace.Mercado.Caixas.Caixa1
			local l = Layout.caixas[if m:GetAttribute("Operador") == 0 then 1 else 2]
			return { id = "guia", icone = "💳", texto = "Agora opere um caixa", pos = l.operador + ALTO, peso = 0 }
		end
	end
	return nil
end
local function publicar()
	local loja = daLoja()
	local ped = S.Pedidos.atual()
	local pedido = ped and { itens = ped.itens, fim = ped.fim, absurdo = ped.absurdo, texto = ped.texto } or nil
	for _, p in Players:GetPlayers() do
		local lista, minha = {}, pessoal(p)
		if minha then
			table.insert(lista, minha)
		end
		for _, t in loja do
			if #lista >= 6 then
				break
			end
			table.insert(lista, t)
		end
		Rede.remoto("Tarefas"):FireClient(p, { tarefas = lista, metas = metas, pedido = pedido })
	end
end
function M.aoIniciarTurno(info)
	turno += 1
	local meu = turno
	sortearMetas(info)
	task.spawn(function()
		while turno == meu do
			local ok, e = pcall(publicar)
			if not ok then
				warn(`[Tarefas] {e}`)
			end
			task.wait(1)
		end
	end)
end
function M.aoTerminarTurno()
	turno += 1
	Rede.remoto("Tarefas"):FireAllClients({ tarefas = {}, metas = metas })
end
function M.metas()
	return metas
end
function M.iniciar()
	S.Rodada.aoStat:Connect(contou)
end
return M
