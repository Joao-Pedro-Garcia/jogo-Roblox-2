-- As luzes caem. Alguém precisa ir à sala do gerente religar o disjuntor (o gerador encurta o sufoco).
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Produtos = require(RS.Shared.Produtos)
local S = require(script.Parent.Parent.Contexto)
local R = Config.RECOMPENSA

local D = { id = "apagao", nome = "APAGÃO", icone = "⚡", peso = 10, tensao = 2, antes = 2.5, resta = 45, texto = "Religue o disjuntor na sala do gerente" }
local function energia(sim: boolean)
	S.Estado.set("Apagao", not sim)
	local q = S.Caos.mapa("Disjuntor")
	if q then
		q:SetAttribute("Desligado", not sim)
	end
end
function D.prazo()
	return 42 - 9 * S.Estado.melhoria("gerador")
end
function D.pode()
	return S.Caos.mapa("Disjuntor") ~= nil and not S.Estado.get("Apagao")
end
function D.pos()
	return Layout.disjuntor
end
function D.avisar()
	S.Caos.efeito("faisca", Layout.disjuntor)
	S.Caos.aviso("As luzes piscaram...", "Isso nunca é bom sinal", "info", 2.2)
end
function D.comecar()
	energia(false)
	S.Caos.efeito("apagao", nil, { ligado = true })
	S.Caos.aviso("APAGÃO!", "O disjuntor fica na sala do gerente", "caos", 4)
end
function D.passo(ev)
	return if ev.feito then "ok" else nil
end
function D.terminar(ev, como)
	if not S.Estado.get("Apagao") then
		return
	end
	energia(true)
	S.Caos.efeito("apagao", nil, { ligado = false })
	if como == "ok" then
		local quem = S.Caos.premiar(ev, R.disjuntor, "disjuntor", Layout.disjuntor, "consertos")
		S.Caos.aviso("Fez-se a luz!", `{quem or "Alguém"} religou a energia`, "bom", 3)
	elseif como == "falha" then
		S.Economia.reputacao(-4)
		S.Caos.aviso("A luz voltou sozinha", "Os clientes não acharam graça", "ruim", 3)
	end
end
D.interacoes = { Disjuntor = function(ev, p)
	if ev and ev.fase == "ativo" then
		S.Caos.ajudou("apagao", p)
		ev.feito = true
	end
end }
return D
