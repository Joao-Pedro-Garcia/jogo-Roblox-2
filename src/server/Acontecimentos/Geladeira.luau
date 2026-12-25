-- Geladeira pifada: perde estoque e faz poça até levar umas pancadas técnicas.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Produtos = require(RS.Shared.Produtos)
local S = require(script.Parent.Parent.Contexto)
local R = Config.RECOMPENSA

local D = { id = "geladeira", nome = "GELADEIRA PIFADA", icone = "🧊", peso = 11, tensao = 1, antes = 0.5, prazo = 50, resta = 35, cada = 0.4, texto = "Dê pancadas na geladeira até ela obedecer" }
local function candidatas()
	local r = {}
	for id, p in Produtos.porId do
		local m = p.gelado and S.Estoque.prateleira(id)
		if m and S.Estoque.liberado(id) and not m:GetAttribute("Defeito") and not m:GetAttribute("Desabada") then
			table.insert(r, id)
		end
	end
	return r
end
function D.pode()
	return #candidatas() > 0
end
function D.pos(ev)
	return Layout.prateleiras[ev.alvo].abordagem + Vector3.new(0, 5, 0)
end
function D.avisar() end
function D.comecar(ev)
	local c = candidatas()
	if #c == 0 then
		return false
	end
	ev.alvo = c[S.Caos.rng:NextInteger(1, #c)]
	if not S.Estoque.defeito(ev.alvo) then
		return false
	end
	S.Caos.aviso("A geladeira pifou!", "Está vazando água e reclamações", "caos", 3.5)
	return true
end
function D.passo(ev)
	return if S.Estoque.prateleira(ev.alvo):GetAttribute("Defeito") then nil else "ok"
end
function D.terminar(_, como)
	if como == "ok" then
		S.Caos.aviso("Consertada na base do tapa", nil, "bom", 2.5)
	end
end
return D
