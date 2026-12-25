-- Entrega dobrada: o caminhão descarrega o dobro, em rajada.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Produtos = require(RS.Shared.Produtos)
local S = require(script.Parent.Parent.Contexto)
local R = Config.RECOMPENSA

local D = { id = "entrega", nome = "ENTREGA DOBRADA", icone = "🚚", peso = 9, tensao = 1, antes = 1, prazo = 40, resta = 50, noPrazo = "ok", texto = "Guarde a montanha de caixas da doca", stats = { entregasGuardadas = true, caixasRepostas = true } }
function D.pode()
	return not S.Entregas.chegando() and S.Entregas.naZona() < 8
end
function D.pos()
	return Layout.zonaEntrega.centro + Vector3.new(0, 4, 0)
end
function D.avisar() end
function D.comecar()
	return S.Entregas.chegar(2, true)
end
function D.passo() end
function D.terminar(ev, como)
	if como == "ok" and S.Caos.premiar(ev, 15, "entrega") then
		S.Caos.aviso("Depósito em ordem", "Mais ou menos em ordem", "bom", 2.5)
	end
end
return D
