-- Enfeites dos carrinhos: rastro no turbo e nas skins especiais, faíscas e tremedeira nos desgovernados.
-- As teclas são do Interagir; as mãos na alça, do Maos.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Cosmeticos = require(RS.Shared.Cosmeticos)
local C = require(script.Parent.Parent.Contexto)
local M = {}
type Enfeite = { rastro: Trail, faisca: number }
local enfeites: { [Model]: Enfeite } = {}

local function vestir(m: Instance)
	if not m:IsA("Model") or m:GetAttribute("Tipo") ~= "Carrinho" or enfeites[m] or not m:IsDescendantOf(workspace) then
		return
	end
	local base = m:WaitForChild("Base", 5) :: BasePart?
	if not base or enfeites[m] then
		return
	end
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(-1.1, -0.6, 2), Vector3.new(1.1, -0.6, 2)
	a.Parent, b.Parent = base, base
	local skin = Cosmeticos.porId[m:GetAttribute("Skin") or "c_padrao"] or Cosmeticos.porId.c_padrao
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1 = a, b
	t.Color = ColorSequence.new(skin.cor2 or skin.cor, Color3.new(1, 1, 1))
	t.Transparency = NumberSequence.new(0.25, 1)
	t.Lifetime = 0.45
	t.LightEmission = 0.4
	t.Enabled = false
	t.Parent = base
	enfeites[m] = { rastro = t, faisca = 0 }
end
function M.iniciar()
	local function entrou(i: Instance)
		task.defer(vestir, i)
	end
	CollectionService:GetInstanceAddedSignal("Interativo"):Connect(entrou)
	CollectionService:GetInstanceRemovedSignal("Interativo"):Connect(function(i)
		enfeites[i] = nil
	end)
	for _, i in CollectionService:GetTagged("Interativo") do
		entrou(i)
	end
	task.spawn(function()
		while true do
			task.wait(0.1)
			local agora = workspace:GetServerTimeNow()
			for m, e in enfeites do
				local id = m:GetAttribute("Dono") or 0
				local dono = if id ~= 0 then Players:GetPlayerByUserId(id) else nil
				local skin = Cosmeticos.porId[m:GetAttribute("Skin") or ""]
				local turbo = dono ~= nil and (dono:GetAttribute("TurboAte") or 0) > agora
				e.rastro.Enabled = turbo or (dono ~= nil and skin ~= nil and skin.rastro == true)
				e.rastro.Lifetime = if turbo then 0.6 else 0.3
				if m:GetAttribute("Desgovernado") and os.clock() > e.faisca and m.PrimaryPart and C.Efeitos then
					e.faisca = os.clock() + 0.9 + math.random() * 0.6
					C.Efeitos.tocar("faisca", m.PrimaryPart.Position + Vector3.new(0, 1, 0), {})
				end
			end
		end
	end)
end
return M
