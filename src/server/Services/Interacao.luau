-- Porteiro dos remotes: limite de taxa, checagem de tipos, distância e regra. Serviços só registram o que fazer.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Rede = require(RS.Shared.Rede)
local Regras = require(RS.Shared.Regras)
local Config = require(RS.Shared.Config)
local S = require(script.Parent.Parent.Contexto)
local M = {}
local tratadores: { [string]: (Player, Instance, string) -> () } = {}
local baldes: { [Player]: { [string]: { n: number, t: number } } } = {}
local segurando: { [Player]: number } = {} -- quando terminou a última ação
M.rejeitados = 0

local function permitido(p: Player, nome: string): boolean
	local lim = Rede.entrada[nome]
	local b = baldes[p]
	if not b then
		if p.Parent ~= Players then
			return false
		end
		b = {}
		baldes[p] = b
	end
	local agora = os.clock()
	local x = b[nome] or { n = lim[1], t = agora }
	x.n = math.min(lim[1], x.n + (agora - x.t) * lim[2])
	x.t = agora
	b[nome] = x
	if x.n < 1 then
		M.rejeitados += 1
		return false
	end
	x.n -= 1
	return true
end
-- Conecta um remote de entrada com limite de taxa e proteção de erro.
function M.ouvir(nome: string, f: (Player, ...any) -> ())
	Rede.remoto(nome).OnServerEvent:Connect(function(p, ...)
		if permitido(p, nome) and S.Perfil.get(p) then
			local ok, e = pcall(f, p, ...)
			if not ok then
				warn(`[Mercado] {nome}: {e}`)
			end
		end
	end)
end
-- Registra o tratador de um Tipo de alvo: f(jogador, alvo, acaoId)
function M.registrar(tipo: string, f)
	tratadores[tipo] = f
end
function M.posicao(alvo: Instance): Vector3?
	if alvo:GetAttribute("Tipo") == "Cliente" then
		return S.Clientes.posicaoDe(alvo)
	elseif alvo:IsA("BasePart") then
		return alvo.Position
	elseif alvo:IsA("Model") then
		return alvo:GetPivot().Position
	end
	return nil
end
function M.raiz(p: Player): BasePart?
	local c = p.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not h or h.Health <= 0 then
		return nil
	end
	return c:FindFirstChild("HumanoidRootPart") :: BasePart?
end
-- Distância horizontal do jogador ao volume do alvo (alvos compridos, como prateleiras, usam a caixa).
function M.distancia(p: Player, alvo: Instance): number
	local r = M.raiz(p)
	if not r then
		return math.huge
	end
	if alvo:IsA("Model") and alvo:GetAttribute("Tipo") ~= "Cliente" then
		local cf, tam = alvo:GetBoundingBox()
		local l = cf:PointToObjectSpace(r.Position)
		local m = tam / 2
		local perto = Vector3.new(math.clamp(l.X, -m.X, m.X), math.clamp(l.Y, -m.Y, m.Y), math.clamp(l.Z, -m.Z, m.Z))
		return (l - perto).Magnitude
	end
	local pos = M.posicao(alvo)
	return if pos then (pos - r.Position).Magnitude else math.huge
end
function M.iniciar()
	M.ouvir("Interagir", function(p, alvo, acaoId)
		if typeof(alvo) ~= "Instance" or type(acaoId) ~= "string" or not CollectionService:HasTag(alvo, "Interativo") then
			return
		end
		local tipo = alvo:GetAttribute("Tipo")
		local f = tratadores[tipo]
		if not f or not alvo:IsDescendantOf(workspace) or M.distancia(p, alvo) > Config.ALCANCE then
			return
		end
		if p:GetAttribute("Empurrando") and tipo ~= "Carrinho" then
			return
		end
		local a, b = Regras.resolver(tipo, alvo:GetAttributes(), S.Carga.get(p), S.Estado.get("Fase"))
		local acao = if a and a.id == acaoId then a elseif b and b.id == acaoId then b else nil
		if not acao then
			return
		end
		-- Ação "segurar": o servidor exige que tenha passado o tempo mínimo desde a ação anterior.
		local agora = os.clock()
		if acao.segurar and agora - (segurando[p] or 0) < acao.segurar * 0.8 then
			return
		end
		segurando[p] = agora
		f(p, alvo, acaoId)
	end)
	M.ouvir("Soltar", function(p, dir, forca)
		if typeof(dir) ~= "Vector3" or type(forca) ~= "number" or forca ~= forca or not S.Estado.emTurno() then
			return
		end
		if dir.Magnitude ~= dir.Magnitude or dir.Magnitude < 0.01 or dir.Magnitude > 1e4 then
			return
		end
		if M.raiz(p) then
			S.Carga.soltar(p, dir.Unit, forca)
		end
	end)
	M.ouvir("Tombo", function(p)
		if S.Estado.emTurno() then
			S.Carga.soltar(p)
			S.Rodada.stat(p, "tombos", 1)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		task.defer(function()
			baldes[p] = nil
			segurando[p] = nil
		end)
	end)
end
return M
