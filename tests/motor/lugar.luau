--!nocheck
-- Carrega o .rbxl gerado pelo Rojo como molde reutilizável (lido do disco uma vez por processo).
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Dom = require("./dom")
local M = { caminho = process.env.LUGAR or "build/tmp/teste.rbxl", temMapa = true }
local molde
local function filho(m, nome)
	for _, f in m.f do
		if f.nome == nome then
			return f
		end
	end
	return nil
end
-- Módulo de dados puro de src/shared, executado fora de qualquer VM.
function M.dados(nome: string)
	return luau.load(luau.compile(fs.readFile(`src/shared/{nome}.luau`)), { debugName = nome, environment = { Vector3 = roblox.Vector3, Color3 = roblox.Color3, math = math, table = table, ipairs = ipairs }, injectGlobals = false })()
end
function M.molde()
	if not molde then
		molde = Dom.lerLugar(fs.readFile(M.caminho))
		local ws = filho(molde, "Workspace")
		local mapa = ws and filho(ws, "Mercado")
		if not mapa or #mapa.f == 0 then
			M.temMapa = false
			if mapa then
				table.remove(ws.f, table.find(ws.f, mapa))
			end
			table.insert(ws.f, require("./mapa")(M.dados("Layout"), M.dados("Produtos")))
		end
	end
	return molde
end
-- Copia o molde trocando só um caminho de filhos: { "ServerScriptService", "Server", "Services" }.
local function comFilhos(m, caminho, i, filtro)
	local x = table.clone(m)
	x.f = {}
	for _, f in m.f do
		if i > #caminho then
			if filtro(f) then
				table.insert(x.f, f)
			end
		elseif f.nome == caminho[i] then
			table.insert(x.f, comFilhos(f, caminho, i + 1, filtro))
		else
			table.insert(x.f, f)
		end
	end
	return x
end
-- Só o núcleo do servidor, sem mapa: isola persistência e dinheiro do resto do jogo.
local NUCLEO = { Estado = true, Perfil = true, Economia = true, Carga = true, Interacao = true, Rodada = true, Loja = true, Recordes = true }
function M.nucleo()
	local m = comFilhos(M.molde(), { "ServerScriptService", "Server", "Services" }, 1, function(f)
		return NUCLEO[f.nome]
	end)
	return comFilhos(m, { "Workspace" }, 1, function(f)
		return f.nome ~= "Mercado"
	end)
end
-- O place como sai do arquivo, sem rodar nada do servidor.
function M.semServidor()
	return comFilhos(M.molde(), { "ServerScriptService" }, 1, function()
		return false
	end)
end
M.filho = filho
return M
