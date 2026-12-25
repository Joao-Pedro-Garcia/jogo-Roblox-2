-- Executa módulos do jogo (src/shared e src/world) dentro do Lune, com os globais do Roblox que eles usam.
-- Uso: local carregar = require("../src/world/Ambiente"); local Layout = carregar("src/shared/Layout")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

-- Raiz do projeto: a pasta atual ou, se rodar de fora, a que contém este arquivo.
local RAIZ = if fs.isFile("default.project.json")
	then ""
	else (string.match(debug.info(1, "s"), "^(.*)src/world/Ambiente") or process.cwd)
if not fs.isFile(RAIZ .. "default.project.json") then
	error("Rode a partir da raiz do projeto (não achei default.project.json)")
end

-- Pivô de Model não existe no Lune: o suficiente para posicionar modelos inteiros.
roblox.implementMethod("Model", "GetPivot", function(m)
	local p = m.PrimaryPart
	return if p then p.CFrame * p.PivotOffset else m.WorldPivot
end)
roblox.implementMethod("Model", "PivotTo", function(m, cf)
	local delta = cf * m:GetPivot():Inverse()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = delta * d.CFrame
		end
	end
	if not m.PrimaryPart then
		m.WorldPivot = cf
	end
end)

-- Fora do Roblox não há malhas importadas: FindFirstChild devolve nil e Modelos usa as peças.
local servico = {
	FindFirstChild = function()
		return nil
	end,
}
local globais: { [string]: any } = {
	task = task,
	game = {
		GetService = function()
			return servico
		end,
	},
}
for nome, valor in roblox do
	if type(valor) ~= "function" then
		globais[nome] = valor
	end
end

local prontos: { [string]: any } = {}
local carregar

-- Imita `script.Parent.Nome` com caminhos de arquivo.
local function caminho(partes: { string })
	return setmetatable({ partes = partes }, {
		__index = function(_, k)
			local novo = table.clone(partes)
			if k == "Parent" then
				table.remove(novo)
			else
				table.insert(novo, k)
			end
			return caminho(novo)
		end,
	})
end

function carregar(arquivo: string): any
	if prontos[arquivo] == nil then
		local fonte = fs.readFile(`{RAIZ}{arquivo}.luau`)
		local env = table.clone(globais)
		env.script = caminho(string.split(arquivo, "/"))
		env.require = function(alvo)
			return carregar(table.concat(alvo.partes, "/"))
		end
		local r = luau.load(fonte, { debugName = arquivo, environment = env })()
		if r == nil then
			error(`{arquivo} não retornou nada`)
		end
		prontos[arquivo] = r
	end
	return prontos[arquivo]
end

return { carregar = carregar, raiz = RAIZ }
