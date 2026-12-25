-- Ônibus de turistas: um grupo inteiro quer as mesmas coisas ao mesmo tempo.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Produtos = require(RS.Shared.Produtos)
local S = require(script.Parent.Parent.Contexto)
local R = Config.RECOMPENSA

local D = { id = "excursao", nome = "EXCURSÃO", icone = "🚌", peso = 9, tensao = 1, antes = 3, prazo = 38, resta = 70, noPrazo = "ok", nivel = 2, texto = "Atenda a excursão: abra os caixas!", stats = { clientesAtendidos = true } }
function D.pode()
	return S.Clientes.contar() <= 14
end
function D.pos()
	return Layout.caixas[1].operador + Vector3.new(0, 4, 0)
end
function D.avisar()
	S.Caos.efeito("buzina", Vector3.new(26, 5, 88))
	S.Caos.aviso("Que ônibus é aquele?", "Tem gente demais tirando foto da placa", "info", 3)
end
function D.comecar()
	S.Clientes.excursao(4 + math.min(4, S.Caos.info().jogadores))
	S.Caos.aviso("EXCURSÃO!", "O guia prometeu o melhor mercado da cidade", "caos", 4)
	return true
end
function D.passo() end
function D.terminar(ev, como)
	if como == "ok" then
		S.Caos.premiar(ev, 20, "excursao")
	end
end
return D
