--!nocheck
-- Roda o jogo no simulador com um cliente completo e grava a árvore de telas em JSON, em vários momentos.
-- Uso: LUGAR=place.rbxl lune run tools/ui_previa/capturar pasta largura altura [toque]   Depois: node tools/ui_previa/fotografar.js
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Lugar = require("../../tests/motor/lugar")
local Mundo = require("../../tests/motor/mundo")
local Bot = require("../../tests/motor/bots")
local Dom = Mundo.Dom
local saida, W, H, toque = process.args[1], tonumber(process.args[2]), tonumber(process.args[3]), process.args[4] == "toque"
local PROPS = {
	"Name", "Visible", "Enabled", "Size", "Position", "AnchorPoint", "Rotation", "ZIndex", "LayoutOrder", "BackgroundColor3", "BackgroundTransparency", "AutomaticSize", "ClipsDescendants",
	"Text", "TextSize", "TextColor3", "TextTransparency", "TextXAlignment", "TextYAlignment", "TextWrapped", "TextTruncate", "Font", "TextScaled", "CornerRadius", "Thickness", "Color", "Transparency",
	"ApplyStrokeMode", "StrokeSizingMode", "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom", "Padding", "FillDirection", "HorizontalAlignment", "VerticalAlignment", "CellSize", "CellPadding",
	"Scale", "MaxSize", "DisplayOrder", "IgnoreGuiInset", "Image", "CanvasPosition",
}
local function valor(v)
	local t = typeof(v)
	if t == "UDim2" then
		return { v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset }
	elseif t == "UDim" then
		return { v.Scale, v.Offset }
	elseif t == "Vector2" then
		return { v.X, v.Y }
	elseif t == "Color3" then
		return { math.floor(v.R * 255 + 0.5), math.floor(v.G * 255 + 0.5), math.floor(v.B * 255 + 0.5) }
	elseif t == "EnumItem" then
		return v.Name
	elseif t == "string" or t == "boolean" or (t == "number" and v == v and math.abs(v) < 1e9) then
		return v
	end
	return nil
end
local function arvore(no)
	local r = { c = no.c.nome, f = {} }
	for _, p in PROPS do
		local ok, v = pcall(Dom.ler, no, p)
		if ok and v ~= nil and not (typeof(v) == "EnumItem" and no.v[p] == nil) then -- padrão de enum fica por conta do HTML
			r[p] = valor(v)
		end
	end
	if no.c.nome == "ViewportFrame" then
		for _, f in no.f do
			if f.c.nome == "Model" then
				r.modelo = Dom.ler(f, "Name")
			end
		end
		return r
	end
	for _, f in no.f do
		if f.c.eh.GuiBase2d or f.c.eh.UIBase then
			table.insert(r.f, arvore(f))
		end
	end
	return r
end
local m = Mundo.novo({ molde = Lugar.molde(), dt = 1 / 30, semente = 7 })
local j = m:entrar({ nome = "Joana", id = 201, cliente = true, toque = toque, tela = roblox.Vector2.new(W, H) })
local function foto(nome)
	local gui = Dom.filhoPorNome(j.cliente.jogador, "PlayerGui")
	local telas = {}
	for _, f in gui.f do
		if f.c.nome == "ScreenGui" then
			table.insert(telas, arvore(f))
		end
	end
	fs.writeFile(`{saida}/{nome}_{W}.json`, serde.encode("json", { w = W, h = H, telas = telas }))
	print(nome, #m.erros, #m.avisos)
end
m:avancar(3)
foto("voto")
local S = m:S()
local function fase(f)
	m:avancar(60, function()
		return S.Estado.get("Fase") == f
	end)
end
fase("Turno")
m:avancar(1.2)
foto("abertura")
for i = 2, 3 do
	Bot.novo(m, m:entrar({ nome = "Bot" .. i, id = 200 + i }), { semente = i, papel = ({ "caixa", "repositor", "apoio" })[i] })
end
m:avancar(24)
m:noServidor(function(s)
	s.Pedidos.criar(false)
	s.Rodada.stat(j.px, "pocasLimpas", 1)
	for _ = 1, 6 do
		s.Economia.ganhar(j.px, 9, "repor")
	end
	s.Caos.disparar("ladrao")
end)
m:avancar(2.6)
foto("turno")
local C = j:C()
local UI = {}
for _, n in { "Caixa", "Loja", "Turno" } do
	UI[n] = j.cliente.vm:requerer(Dom.filhoPorNome(Dom.filhoPorNome(Dom.filhoPorNome(Dom.filhoPorNome(j.cliente.jogador, "PlayerScripts"), "Client"), "UI"), n).px)
end
m:noServidor(function(s)
	local d = s.Perfil.get(j.px)
	d.moedas = 850
	s.Perfil.mudou(j.px)
	s.Estado.set("Cofre", 420)
end)
m:avancar(0.5)
for _, a in { "chapeu", "melhorias", "conquistas" } do
	UI.Loja.abrir(a)
	m:avancar(0.4)
	foto("loja_" .. a)
	UI.Loja.fechar()
end
UI.Caixa.definir({ caixa = 1, fase = "codigo", itens = { "arroz", "leite", "banana", "refri" }, indice = 2, opcoes = { "sabao", "leite", "papel" }, total = 12, combo = 4, cliente = "Vovó", fila = 3 })
m:avancar(0.4)
foto("caixa_codigo")
UI.Caixa.definir({ caixa = 1, fase = "bipar", itens = { "arroz", "leite", "banana", "refri" }, indice = 3, total = 19, combo = 5, cliente = "Vovó", fila = 3 })
m:avancar(0.4)
foto("caixa_bip")
UI.Caixa.definir(nil)
UI.Turno.resumo({ receita = 1184, estrelas = 2, metas = { 520, 880, 1350 }, reputacao = 82, modo = "normal", recordeEquipe = true,
	jogadores = { { id = 201, nome = "Joana", moedas = 512, recorde = true, stats = {} }, { id = 9, nome = "Beto", moedas = 420, stats = {} }, { id = 8, nome = "Caio Maravilha", moedas = 233, stats = {} } },
	premios = { { nome = "Cestinha do Turno", icone = "🏀", jogador = "Joana", valor = 4 }, { nome = "Melhor Amigo do Chão", icone = "🤕", jogador = "Beto", valor = 7 }, { nome = "Encantador de Galinhas", icone = "🐔", jogador = "Caio Maravilha", valor = 3 } },
})
m:avancar(3)
foto("resultado")
for _, e in m.erros do
	print("ERRO", e.msg or serde.encode("json", e))
end
for _, a in m.avisos do
	print("AVISO", a.lado, a.texto)
end
process.exit(0)
