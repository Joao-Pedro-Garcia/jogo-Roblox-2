-- Os carrinhos soltos ganham vida própria e saem derrubando tudo até alguém domá-los.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Produtos = require(RS.Shared.Produtos)
local S = require(script.Parent.Parent.Contexto)
local R = Config.RECOMPENSA

local D = { id = "carrinhos", nome = "CARRINHOS REBELDES", icone = "🛒", peso = 12, tensao = 2, antes = 2, prazo = 34, resta = 40, cada = 0.4, stats = { carrinhosDomados = true } }
function D.texto(ev)
	return `Dome os carrinhos ({ev.sobra or 0} soltos)`
end
function D.pode()
	return S.Caos.tem("Carrinhos", "desgovernar")
end
function D.avisar()
	S.Caos.aviso("Os carrinhos estão tremendo...", "Quem deixou eles lerem sobre liberdade?", "info", 2)
end
function D.comecar(ev)
	ev.total = S.Carrinhos.desgovernar(math.clamp(1 + S.Caos.info().jogadores, 2, 4))
	ev.sobra = ev.total
	if ev.total == 0 then
		return false
	end
	S.Caos.aviso("CARRINHOS REBELDES!", "Agarre um antes que ele agarre você", "caos", 4, "alarme")
	return true
end
function D.passo(ev)
	ev.sobra = #S.Carrinhos.desgovernados()
	ev.prog = 1 - ev.sobra / ev.total
	return if ev.sobra == 0 then "ok" else nil
end
function D.pos()
	local m = S.Carrinhos.desgovernados()[1]
	return m and m:GetPivot().Position + Vector3.new(0, 3, 0)
end
function D.terminar(ev, como)
	S.Carrinhos.acalmar()
	if como == "ok" then
		local quem = S.Caos.premiar(ev, 15, "carrinhos")
		S.Caos.aviso("Rebelião contida!", if quem then `Rodeio encerrado por {quem}` else nil, "bom", 3)
	elseif como == "falha" then
		S.Caos.aviso("Os carrinhos cansaram", "Voltaram ao trabalho sem pedir desculpas", "info", 3)
	end
end
return D
