local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local Rede = require(Shared.Rede)
local S = require(script.Parent.Contexto)

Rede.criar()
-- Ordem: base primeiro. Um serviço com erro é relatado e não derruba os outros.
local ORDEM = { "Estado", "Perfil", "Economia", "Carga", "Interacao", "Rodada", "Estoque", "Entregas", "Pedidos", "Limpeza", "Clientes", "Caixas", "Carrinhos", "Caos", "Tarefas", "Loja", "Recordes" }
local prontos = {}
for _, nome in ORDEM do
	local mod = script.Parent.Services:FindFirstChild(nome)
	if mod then
		local ok, r = pcall(require, mod)
		if ok then
			S[nome] = r
			table.insert(prontos, nome)
		else
			warn(`[Mercado] {nome} não carregou: {r}`)
		end
	else
		warn(`[Mercado] serviço ausente: {nome}`)
	end
end
for _, nome in prontos do
	if S[nome].iniciar then
		local ok, e = pcall(S[nome].iniciar)
		if not ok then
			warn(`[Mercado] {nome}.iniciar falhou: {e}`)
		end
	end
end
S.Rodada.rodar()
