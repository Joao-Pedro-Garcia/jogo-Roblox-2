-- Assa o mapa: roda src/world/Construtor.luau e grava assets/Mercado.rbxm.  Uso: lune run tools/assar.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Ambiente = require("../src/world/Ambiente")
local SAIDA = Ambiente.raiz .. "assets/Mercado.rbxm"

local t = os.clock()
local ok, mapa = xpcall(function()
	return Ambiente.carregar("src/world/Construtor")()
end, function(e)
	return `{e}\n{debug.traceback()}`
end)
if not ok then
	print(`ERRO ao construir o mapa:\n{mapa}`)
	process.exit(1)
end
if not fs.isDir(Ambiente.raiz .. "assets") then
	fs.writeDir(Ambiente.raiz .. "assets")
end
fs.writeFile(SAIDA, roblox.serializeModel({ mapa }))
local pecas = 0
for _, d in mapa:GetDescendants() do
	if d:IsA("BasePart") then
		pecas += 1
	end
end
print(string.format("assets/Mercado.rbxm: %d peças, %.0f KB, %.1f s", pecas, fs.metadata(SAIDA).size / 1024 or 0, os.clock() - t))
