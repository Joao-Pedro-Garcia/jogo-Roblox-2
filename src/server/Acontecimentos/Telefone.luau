-- O telefone toca. Quem atende recebe um pedido absurdo, que paga muito bem.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Produtos = require(RS.Shared.Produtos)
local S = require(script.Parent.Parent.Contexto)
local R = Config.RECOMPENSA

local D = { id = "telefone", nome = "TELEFONE TOCANDO", icone = "📞", peso = 12, tensao = 1, antes = 0.2, prazo = 18, resta = 70, cada = 1, texto = "Atenda o telefone no balcão de pedidos" }
local function tocar(sim: boolean)
	local t = S.Caos.mapa("Telefone")
	if t then
		t:SetAttribute("Tocando", sim)
	end
end
function D.pode()
	local p = S.Pedidos.atual()
	return S.Caos.mapa("Telefone") ~= nil and not (p and p.absurdo)
end
function D.pos()
	return Layout.telefone
end
function D.avisar() end
function D.comecar()
	tocar(true)
	return true
end
function D.passo(ev)
	if ev.feito then
		return "ok"
	end
	ev.n = (ev.n or 0) + 1
	if ev.n % 2 == 1 then
		S.Caos.efeito("telefone", Layout.telefone)
	end
	return nil
end
function D.terminar(_, como)
	tocar(false)
	if como == "falha" then
		S.Economia.reputacao(-2)
		S.Caos.aviso("Caiu na caixa postal", "A caixa postal também está cheia", "ruim", 2.5)
	end
end
D.interacoes = { Telefone = function(ev, p)
	if ev and ev.fase == "ativo" and not ev.feito then
		ev.feito = true
		S.Economia.ganhar(p, 6, "telefone", Layout.telefone)
		S.Pedidos.criar(true)
	end
end }
return D
