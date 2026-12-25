-- Recordes globais (OrderedDataStore) e quadro no mercado. Falhas de rede só deixam o quadro vazio.
local DataStoreService = game:GetService("DataStoreService")
local S = require(script.Parent.Parent.Contexto)
local M = { equipeSessao = 0, top = {} }
local individual: OrderedDataStore?
local ultimoEnvio: { [number]: number } = {}
local function atualizar()
	if not individual then
		return
	end
	local ok, paginas = pcall(function()
		return (individual :: any):GetSortedAsync(false, 8)
	end)
	if ok then
		local t = {}
		for _, e in paginas:GetCurrentPage() do
			local ok2, nome = pcall(function()
				return game:GetService("Players"):GetNameFromUserIdAsync(tonumber(string.match(e.key, "%d+")) :: number)
			end)
			table.insert(t, { nome = if ok2 then nome else "???", valor = e.value })
		end
		M.top = t
	end
	M.escrever()
end
function M.escrever()
	local mapa = workspace:FindFirstChild("Mercado")
	local quadro = mapa and mapa:FindFirstChild("QuadroRecordes", true)
	local texto = quadro and quadro:FindFirstChild("Lista", true)
	if texto and texto:IsA("TextLabel") then
		local linhas = { `EQUIPE HOJE: R$ {M.equipeSessao}` }
		for i, e in M.top do
			table.insert(linhas, `{i}. {e.nome}  {e.valor}`)
		end
		if #M.top == 0 then
			table.insert(linhas, "Ninguém aqui ainda.\nSeja o primeiro.")
		end
		texto.Text = table.concat(linhas, "\n")
	end
end
-- Retorna true se a equipe bateu o recorde desta sessão.
function M.registrar(receita: number, jogadores): boolean
	local bateu = receita > M.equipeSessao and receita > 0
	M.equipeSessao = math.max(M.equipeSessao, receita)
	task.spawn(function()
		if individual then
			for _, j in jogadores do
				if j.recorde and j.moedas > (ultimoEnvio[j.id] or 0) then
					ultimoEnvio[j.id] = j.moedas
					pcall(function()
						(individual :: any):UpdateAsync("u" .. j.id, function(v)
							return math.max(v or 0, j.moedas)
						end)
					end)
				end
			end
		end
		atualizar()
	end)
	return bateu
end
function M.iniciar()
	local ok, r = pcall(function()
		return DataStoreService:GetOrderedDataStore("MercadoMaluco_Recordes_v1")
	end)
	individual = if ok then r else nil
	M.escrever()
	task.spawn(atualizar)
end
return M
