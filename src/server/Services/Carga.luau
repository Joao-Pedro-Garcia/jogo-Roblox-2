-- O que cada jogador tem nas mãos (autoridade do servidor; o cliente só desenha).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CargaS = require(RS.Shared.Carga)
local S = require(script.Parent.Parent.Contexto)
local M = {}
local maos: { [Player]: CargaS.Carga } = {}
function M.get(p: Player): CargaS.Carga?
	return maos[p]
end
function M.set(p: Player, c: CargaS.Carga?)
	maos[p] = c :: any
	p:SetAttribute("Carga", CargaS.texto(c))
end
-- Solta o que estiver na mão no mundo. dir/força opcionais (arremesso). Retorna true se soltou algo.
function M.soltar(p: Player, dir: Vector3?, forca: number?): boolean
	local c = maos[p]
	local char = p.Character
	local raiz = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not c then
		return false
	end
	M.set(p, nil)
	if not raiz then
		return true
	end
	local f = math.clamp(forca or 0, 0, 1)
	local d = dir or raiz.CFrame.LookVector
	local cf = raiz.CFrame * CFrame.new(0, 0.6, -2.6)
	local vel = if f > 0 then d * (18 + f * 44) + Vector3.new(0, 10 + 14 * f, 0) else Vector3.zero
	if c.tipo == "caixa" then
		S.Estoque.soltarCaixa(c.produto, c.qtd, cf, vel, if f > 0.15 then p else nil)
	elseif c.tipo == "item" then
		S.Estoque.soltarItem(c.produto, cf, vel)
	elseif c.tipo == "galinha" then
		S.Caos.soltarGalinha(cf.Position)
	end
	return true
end
function M.iniciar()
	Players.PlayerRemoving:Connect(function(p)
		M.soltar(p)
		maos[p] = nil
	end)
	local function vigiar(p: Player)
		p:SetAttribute("Carga", "")
		p.CharacterRemoving:Connect(function()
			M.soltar(p)
		end)
	end
	Players.PlayerAdded:Connect(vigiar)
	for _, p in Players:GetPlayers() do
		vigiar(p)
	end
end
function M.aoTerminarTurno()
	for _, p in Players:GetPlayers() do
		M.set(p, nil)
	end
end
return M
