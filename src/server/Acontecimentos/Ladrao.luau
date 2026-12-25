-- Ninja do Desconto: pega o que pode e foge. Clientes conduz o ladrão e paga quem o agarra.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Produtos = require(RS.Shared.Produtos)
local S = require(script.Parent.Parent.Contexto)
local R = Config.RECOMPENSA

local D = { id = "ladrao", nome = "NINJA DO DESCONTO", icone = "🥷", peso = 13, tensao = 1, antes = 0.5, prazo = 70, resta = 50, cada = 0.3, texto = "Agarre o ninja antes que ele fuja!", stats = { ladroes = true } }
function D.pode()
	return S.Caos.tem("Clientes", "ladrao")
end
function D.avisar() end
function D.comecar(ev)
	ev.ninja = S.Clientes.ladrao()
	if not ev.ninja then
		return false
	end
	S.Caos.aviso("Figura suspeita na entrada", "De preto. Num mercado. De dia.", "info", 3)
	return true
end
function D.pos(ev)
	local p = S.Clientes.posicaoDe(ev.ninja)
	return p and p + Vector3.new(0, 6, 0)
end
function D.passo(ev)
	if next(ev.ajudantes) then
		return "ok"
	end
	return if ev.ninja.Parent then nil else "falha"
end
function D.terminar() end
return D
