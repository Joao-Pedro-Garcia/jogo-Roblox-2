-- Única porta de entrada de dinheiro. Moedas são pessoais (salvas); Cofre e Receita são da equipe.
local RS = game:GetService("ReplicatedStorage")
local Rede = require(RS.Shared.Rede)
local Config = require(RS.Shared.Config)
local S = require(script.Parent.Parent.Contexto)
local M = {}
local combo: { [Player]: { n: number, t: number } } = {}
local JANELA = 7

function M.iniciar()
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		combo[p] = nil
	end)
end
-- Paga uma tarefa. Aplica combo pessoal (até x2) e prêmio do modo. Só durante o turno, salvo `fixo`.
function M.ganhar(p: Player, valor: number, motivo: string, pos: Vector3?, fixo: boolean?): number
	local perfil = S.Perfil.get(p)
	if not perfil or valor <= 0 or valor ~= valor then
		return 0
	end
	if not fixo then
		if not S.Estado.emTurno() then
			return 0
		end
		local c = combo[p]
		local agora = os.clock()
		if c and agora - c.t <= JANELA then
			c.n = math.min(c.n + 1, 20)
			c.t = agora
		else
			c = { n = 1, t = agora }
			combo[p] = c
		end
		p:SetAttribute("Combo", c.n)
		p:SetAttribute("ComboAte", workspace:GetServerTimeNow() + JANELA)
		valor *= (1 + (c.n - 1) * 0.05) * Config.MODOS[S.Estado.get("Modo")].premio
	end
	valor = math.max(1, math.floor(valor + 0.5))
	perfil.moedas += valor
	perfil.moedasTotais += valor
	if not fixo then
		p:SetAttribute("MoedasTurno", (p:GetAttribute("MoedasTurno") or 0) + valor)
		S.Rodada.servico(p)
	end
	S.Perfil.mudou(p)
	Rede.remoto("Ganho"):FireClient(p, valor, motivo, pos)
	return valor
end
function M.gastar(p: Player, valor: number): boolean
	local perfil = S.Perfil.get(p)
	if not perfil or valor < 0 or perfil.moedas < valor then
		return false
	end
	perfil.moedas -= valor
	S.Perfil.mudou(p)
	return true
end
-- Venda no caixa: receita do turno + cofre coletivo + XP do mercado.
function M.vender(valor: number)
	if not S.Estado.emTurno() or valor <= 0 then
		return
	end
	valor = math.floor(valor * (1 + 0.05 * S.Estado.melhoria("marketing")) + 0.5)
	S.Estado.soma("Receita", valor)
	S.Estado.soma("Cofre", math.floor(valor * 0.5))
	S.Perfil.xpMercado(valor)
end
function M.reputacao(d: number)
	if S.Estado.emTurno() then
		S.Estado.soma("Reputacao", d, 0, 100)
	end
end
return M
