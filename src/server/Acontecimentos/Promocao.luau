-- Promoção relâmpago: todo mundo corre atrás do mesmo produto. Mantenha a prateleira cheia.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Produtos = require(RS.Shared.Produtos)
local S = require(script.Parent.Parent.Contexto)
local R = Config.RECOMPENSA

local D = { id = "promocao", nome = "PROMOÇÃO RELÂMPAGO", icone = "📣", peso = 13, tensao = 1, antes = 3, prazo = 32, resta = 45, noPrazo = "ok", stats = { caixasRepostas = true, clientesAtendidos = true } }
local function candidatas()
	local r = {}
	for _, p in Produtos.lista do
		if S.Estoque.liberado(p.id) and S.Estoque.estoque(p.id) > 0 then
			table.insert(r, p.id)
		end
	end
	return r
end
function D.texto(ev)
	return `Promoção! Mantenha {Produtos.porId[ev.alvo].nome} na prateleira`
end
function D.pode()
	return S.Estado.get("Promo") == "" and #candidatas() > 0
end
function D.pos(ev)
	return Layout.prateleiras[ev.alvo].abordagem + Vector3.new(0, 4, 0)
end
function D.avisar(ev)
	local c = candidatas()
	ev.alvo = c[S.Caos.rng:NextInteger(1, #c)]
	S.Caos.aviso("Atenção, clientes...", `{Produtos.porId[ev.alvo].nome} pela METADE do dobro!`, "info", 3)
end
function D.comecar(ev)
	S.Estado.set("Promo", ev.alvo)
	S.Clientes.correria(ev.alvo, 26)
	S.Caos.aviso("PROMOÇÃO RELÂMPAGO!", `Todo mundo quer {Produtos.porId[ev.alvo].nome}`, "caos", 4, "alarme")
	return true
end
function D.passo() end
function D.terminar(ev, como)
	S.Estado.set("Promo", "")
	if como == "ok" and S.Caos.premiar(ev, 18, "promocao") then
		S.Caos.aviso("Promoção encerrada", "A loja sobreviveu. Quase toda.", "bom", 3)
	end
end
return D
