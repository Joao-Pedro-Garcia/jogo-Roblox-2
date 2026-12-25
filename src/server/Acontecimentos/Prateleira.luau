-- Uma prateleira começa a tremer: ou alguém segura a tempo, ou vem tudo abaixo.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Produtos = require(RS.Shared.Produtos)
local S = require(script.Parent.Parent.Contexto)
local R = Config.RECOMPENSA

local D = { id = "prateleira", nome = "PRATELEIRA BAMBA", icone = "💪", peso = 14, tensao = 1, antes = 0.5, prazo = 12, resta = 25, cada = 0.2 }
local function candidatas()
	local r = {}
	for id, l in Layout.prateleiras do
		local m = S.Estoque.prateleira(id)
		if l.tipo == "gondola" and m and S.Estoque.estoque(id) >= 5 and not m:GetAttribute("Tremendo") then
			table.insert(r, id)
		end
	end
	return r
end
function D.texto(ev)
	return `Segure a prateleira: {Produtos.porId[ev.alvo].nome}!`
end
function D.pode()
	return #candidatas() > 0
end
function D.pos(ev)
	return Layout.prateleiras[ev.alvo].abordagem + Vector3.new(0, 4, 0)
end
function D.avisar() end
function D.comecar(ev)
	local c = candidatas()
	if #c == 0 then
		return false
	end
	ev.alvo = c[S.Caos.rng:NextInteger(1, #c)]
	if not S.Estoque.tremer(ev.alvo, 10) then
		return false
	end
	S.Caos.aviso("A PRATELEIRA VAI CAIR!", `{Produtos.porId[ev.alvo].nome}: corre segurar!`, "caos", 4, "alarme")
	return true
end
function D.passo(ev)
	local m = S.Estoque.prateleira(ev.alvo)
	if m:GetAttribute("Desabada") then
		return "falha"
	end
	return if m:GetAttribute("Tremendo") then nil else "ok"
end
function D.terminar() end -- Estoque paga quem segurou e cuida do estrago
return D
