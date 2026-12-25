local RS = game:GetService("ReplicatedStorage")
RS:WaitForChild("Shared")
RS:WaitForChild("Remotes")
RS:WaitForChild("Estado")
local C = require(script.Parent.Contexto)
local ORDEM = { "Audio", "Efeitos", "Camera", "Movimento", "Interagir", "Maos", "Avatar", "Prateleiras", "Mundo", "Clientes", "Carrinhos", "Interface" }
local prontos = {}
for _, nome in ORDEM do
	local mod = script.Parent.Controllers:FindFirstChild(nome)
	if mod then
		local ok, r = pcall(require, mod)
		if ok then
			C[nome] = r
			table.insert(prontos, nome)
		else
			warn(`[Cliente] {nome} não carregou: {r}`)
		end
	else
		warn(`[Cliente] controlador ausente: {nome}`)
	end
end
for _, nome in prontos do
	if C[nome].iniciar then
		local ok, e = pcall(C[nome].iniciar)
		if not ok then
			warn(`[Cliente] {nome}.iniciar falhou: {e}`)
		end
	end
end
require(RS.Shared.Rede).remoto("Pronto"):FireServer()
