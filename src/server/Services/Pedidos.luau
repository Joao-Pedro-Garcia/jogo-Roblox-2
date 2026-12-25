-- Balcão de pedidos: alguém encomenda de 2 a 4 itens com prazo; a equipe busca na prateleira e entrega no balcão.
-- API: criar(absurdo?) -> boolean, atual() -> { itens = {{produto,feito}}, fim, absurdo, texto }?
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Produtos = require(RS.Shared.Produtos)
local Rede = require(RS.Shared.Rede)
local S = require(script.Parent.Parent.Contexto)
local M = {}
local R = Config.RECOMPENSA
type Pedido = { itens: { { produto: string, feito: boolean } }, fim: number, absurdo: boolean, texto: string, ajudou: { [Player]: number } }
local pedido: Pedido? = nil
local balcao: Model
local turno, proximo = 0, 0
local rng = Random.new()
local NORMAIS = { "Encomenda da dona Neusa", "Cesta do escritório", "Lanche da escolinha", "Pedido do seu Jorge", "Rancho da semana" }
local ABSURDOS = {
	"Banquete para um papagaio exigente", "Kit de sobrevivência para maratona de novela", "Ingredientes de um bolo que não existe",
	"Fantasia de supermercado, tamanho G", "Jantar romântico para sete pessoas", "Tudo que cabe numa bicicleta", "Presente para a sogra (é cilada)",
}
local POS = Layout.pedidos.pos + Vector3.new(-1, 5, 0)

local function agora(): number
	return workspace:GetServerTimeNow()
end
local function aviso(t)
	Rede.remoto("Aviso"):FireAllClients(t)
end
local function falta()
	local r = {}
	for _, i in if pedido then pedido.itens else {} do
		if not i.feito then
			table.insert(r, i.produto)
		end
	end
	balcao:SetAttribute("Falta", table.concat(r, ","))
	return #r
end
function M.atual(): Pedido?
	return pedido
end
local function fechar()
	pedido = nil
	proximo = agora() + rng:NextNumber(24, 38)
	falta()
end
function M.criar(absurdo: boolean?): boolean
	if not S.Estado.emTurno() or (pedido and not absurdo) or (pedido and pedido.absurdo) then
		return false
	end
	local livres = {}
	for _, p in Produtos.liberados(S.Estado.get("Nivel")) do
		if S.Estoque.liberado(p.id) then
			table.insert(livres, p.id)
		end
	end
	if #livres == 0 then
		return false
	end
	rng:Shuffle(livres)
	local n = if absurdo then math.min(4, 3 + #Players:GetPlayers() // 3) else rng:NextInteger(2, 3)
	local itens = {}
	for i = 1, n do
		itens[i] = { produto = livres[(i - 1) % #livres + 1], feito = false }
	end
	local lista = if absurdo then ABSURDOS else NORMAIS
	pedido = { itens = itens, fim = agora() + (if absurdo then 26 + n * 11 else 30 + n * 11), absurdo = absurdo == true, texto = lista[rng:NextInteger(1, #lista)], ajudou = {} }
	falta()
	aviso({ texto = if absurdo then "PEDIDO ABSURDO!" else "Novo pedido no balcão", sub = (pedido :: Pedido).texto, cor = if absurdo then "caos" else "info", dur = 3.5, som = "telefone" })
	return true
end
local function entregar(p: Player)
	local ped, c = pedido, S.Carga.get(p)
	if not ped or not c then
		return
	end
	for _, i in ped.itens do
		if not i.feito and i.produto == c.produto then
			i.feito = true
			S.Carga.set(p, nil)
			ped.ajudou[p] = (ped.ajudou[p] or 0) + 1
			S.Economia.ganhar(p, R.pedidoItem, "pedido", POS)
			Rede.remoto("Efeito"):FireAllClients("ploc", POS, {})
			break
		end
	end
	if falta() > 0 then
		return
	end
	-- Completo: o prêmio é dividido pelo tanto que cada um trouxe.
	local valor = 0
	for _, i in ped.itens do
		valor += Produtos.porId[i.produto].preco
	end
	local premio = if ped.absurdo then R.pedidoAbsurdo else R.pedidoCompleto
	for q, n in ped.ajudou do
		if q.Parent == Players then
			S.Economia.ganhar(q, premio * n / #ped.itens, "pedidoCompleto", POS)
			S.Rodada.stat(q, "pedidosFeitos", 1)
		end
	end
	S.Economia.vender(valor * (if ped.absurdo then 2.5 else 1.5))
	S.Economia.reputacao(4)
	Rede.remoto("Efeito"):FireAllClients("confete", POS, {})
	aviso({ texto = "Pedido entregue!", sub = ped.texto, cor = "bom", dur = 3, som = "conquista" })
	fechar()
end
function M.aoIniciarTurno()
	turno += 1
	local meu = turno
	pedido, proximo = nil, agora() + (if S.Estado.get("Turno") <= 1 then 55 else 28)
	falta()
	task.spawn(function()
		while task.wait(0.5) and turno == meu do
			local t = agora()
			if pedido and t >= pedido.fim then
				S.Economia.reputacao(if pedido.absurdo then -3 else -4)
				aviso({ texto = "O pedido venceu", sub = "O cliente desistiu e foi comer pastel", cor = "ruim", dur = 3 })
				fechar()
			elseif not pedido and t >= proximo and S.Estado.get("FimEm") - t > 35 then
				M.criar(false)
			end
		end
	end)
end
function M.aoTerminarTurno()
	turno += 1
	pedido = nil
	falta()
end
function M.iniciar()
	balcao = workspace:WaitForChild("Mercado"):WaitForChild("Pedidos")
	S.Interacao.registrar("Pedidos", entregar)
end
return M
