-- Monta Workspace.Mercado inteiro. Executado por tools/assar.luau, nunca em jogo.
local Setores = require(script.Parent.Setores)
local Estrutura = require(script.Parent.Estrutura)
return function(): Model
	local mapa = Instance.new("Model")
	mapa.Name = "Mercado"
	local enfeites = Instance.new("Folder")
	enfeites.Name = "Enfeites"
	enfeites.Parent = mapa
	Estrutura(mapa, enfeites)
	Setores(mapa, enfeites)
	for _, d in mapa:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	return mapa
end
