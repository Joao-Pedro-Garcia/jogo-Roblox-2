-- Poças: criar, esfregar e recolher. Quem escorrega é decidido no cliente (jogador) ou em Clientes (freguês).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Cosmeticos = require(RS.Shared.Cosmeticos)
local Modelos = require(RS.Shared.Modelos)
local Rede = require(RS.Shared.Rede)
local S = require(script.Parent.Parent.Contexto)
local M = {}
local pocas: { Model } = {} -- da mais antiga para a mais nova
local raioCheio: { [Model]: number } = {}
local ultima: { [Player]: number } = {}
local PASSADA = 0.34 -- fração da sujeira que sai a cada esfregada com o esfregão velho
local CADENCIA = 0.3 -- segundos mínimos entre esfregadas

local function apagar(i: number)
	local m = table.remove(pocas, i) :: Model
	raioCheio[m] = nil
	m:Destroy()
end
function M.pocas(): { Model }
	return pocas
end
function M.criarPoca(pos: Vector3, cor: Color3?, raio: number?): Model?
	if not S.Estado.emTurno() then
		return nil
	end
	local r = math.clamp((raio or 2) * (1 - 0.12 * S.Estado.melhoria("piso")), 0.8, 4)
	local chao = Vector3.new(pos.X, 0.02, pos.Z)
	for _, m in pocas do -- em cima de outra poça só faria piscar
		if (m:GetPivot().Position - chao).Magnitude < 1.5 then
			return nil
		end
	end
	if #pocas >= Config.MAX_POCAS then
		apagar(1)
	end
	local m = Modelos.poca(r, cor or Color3.fromRGB(120, 200, 255))
	m:PivotTo(CFrame.new(chao) * CFrame.Angles(0, math.random() * 6, 0))
	m:SetAttribute("Tipo", "Poca")
	m:SetAttribute("Raio", r)
	m:SetAttribute("Sujeira", 1)
	m:AddTag("Interativo")
	m.Parent = workspace.Soltos
	raioCheio[m] = r
	table.insert(pocas, m)
	return m
end
local function esfregar(p: Player, m: Model)
	local i, agora = table.find(pocas, m), os.clock()
	if not i or agora - (ultima[p] or 0) < CADENCIA then
		return
	end
	ultima[p] = agora
	local ferramenta = Cosmeticos.porId[p:GetAttribute("Ferramenta") or ""]
	local resta = m:GetAttribute("Sujeira") - PASSADA * (ferramenta and ferramenta.forca or 1)
	local pos = m:GetPivot().Position
	if resta > 0.05 then
		m:SetAttribute("Sujeira", resta)
		m:SetAttribute("Raio", raioCheio[m] * (0.45 + 0.55 * resta))
		m:ScaleTo(0.45 + 0.55 * resta)
		return
	end
	apagar(i)
	Rede.remoto("Efeito"):FireAllClients("agua", pos, {})
	S.Economia.ganhar(p, Config.RECOMPENSA.limpar, "limpar", pos + Vector3.yAxis)
	S.Rodada.stat(p, "pocasLimpas", 1)
end
function M.aoTerminarTurno()
	while #pocas > 0 do
		apagar(#pocas)
	end
end
function M.iniciar()
	S.Interacao.registrar("Poca", esfregar)
	S.Interacao.registrar("Esfregoes", function(p, _, acao)
		S.Carga.set(p, if acao == "pegar" then { tipo = "esfregao" } else nil)
	end)
	Players.PlayerRemoving:Connect(function(p)
		ultima[p] = nil
	end)
end
return M
