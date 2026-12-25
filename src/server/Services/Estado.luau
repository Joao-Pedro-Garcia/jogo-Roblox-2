-- Estado público da partida, replicado como atributos de ReplicatedStorage.Estado.
local RS = game:GetService("ReplicatedStorage")
local M = {}
local pasta = Instance.new("Configuration")
pasta.Name = "Estado"
M.inst = pasta
local INICIAL = {
	Fase = "Intervalo", FimEm = 0, Modo = "normal", Modificador = "nenhum", ModNome = "", ModDesc = "",
	Receita = 0, Meta1 = 0, Meta2 = 0, Meta3 = 0, Reputacao = 100, Caos = 0, Nivel = 1, XP = 0, XPProx = 500,
	Cofre = 0, Turno = 0, Apagao = false, Promo = "", Evento = "", Clientes = 0,
}
for k, v in INICIAL do
	pasta:SetAttribute(k, v)
end
function M.get(k: string): any
	return pasta:GetAttribute(k)
end
function M.set(k: string, v: any)
	if pasta:GetAttribute(k) ~= v then
		pasta:SetAttribute(k, v)
	end
end
function M.soma(k: string, d: number, min: number?, max: number?): number
	local v = math.clamp((pasta:GetAttribute(k) or 0) + d, min or -math.huge, max or math.huge)
	M.set(k, v)
	return v
end
function M.emTurno(): boolean
	return pasta:GetAttribute("Fase") == "Turno"
end
function M.melhoria(id: string): number
	return pasta:GetAttribute("M_" .. id) or 0
end
function M.iniciar()
	pasta.Parent = RS
end
return M
