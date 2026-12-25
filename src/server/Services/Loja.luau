-- Compras pessoais (moedas) e melhorias coletivas (cofre). Preço e posse sempre conferidos aqui.
local RS = game:GetService("ReplicatedStorage")
local Rede = require(RS.Shared.Rede)
local Config = require(RS.Shared.Config)
local Cosmeticos = require(RS.Shared.Cosmeticos)
local Conquistas = require(RS.Shared.Conquistas)
local S = require(script.Parent.Parent.Contexto)
local M = {}
local function aviso(p: Player, t)
	Rede.remoto("Aviso"):FireClient(p, t)
end
function M.iniciar()
	S.Interacao.registrar("Armario", function(p)
		Rede.remoto("Efeito"):FireClient(p, "abrirLoja", nil, {})
	end)
	S.Interacao.ouvir("Loja", function(p, acao, id)
		if type(acao) ~= "string" or type(id) ~= "string" then
			return
		end
		local d = S.Perfil.get(p)
		if acao == "comprar" or acao == "equipar" then
			local item = Cosmeticos.porId[id]
			if not item then
				return
			end
			if acao == "comprar" and not d.possui[id] then
				if not S.Economia.gastar(p, item.preco) then
					aviso(p, { texto = "Moedas insuficientes", sub = `Faltam {item.preco - d.moedas}`, cor = "ruim", dur = 2.5, som = "erro" })
					return
				end
				d.possui[id] = true
				Rede.remoto("Efeito"):FireClient(p, "compra", nil, { id = id })
			end
			if d.possui[id] then
				d.equipado[item.cat] = id
				S.Perfil.mudou(p)
			end
		elseif acao == "titulo" then
			for _, c in Conquistas do
				if c.id == id and d.conquistas[id] then
					d.titulo = c.titulo
					S.Perfil.mudou(p)
				end
			end
		elseif acao == "melhoria" then
			for _, m in Config.MELHORIAS do
				if m.id == id then
					local n = S.Estado.melhoria(id)
					local preco = m.precos[n + 1]
					if not preco or S.Estado.get("Nivel") < m.nivel then
						return
					end
					if S.Estado.get("Cofre") < preco then
						aviso(p, { texto = "O cofre não aguenta", sub = `Faltam {preco - S.Estado.get("Cofre")} no cofre da equipe`, cor = "ruim", dur = 2.5, som = "erro" })
						return
					end
					S.Estado.soma("Cofre", -preco)
					S.Estado.set("M_" .. id, n + 1)
					S.Perfil.gravarMercado()
					Rede.remoto("Aviso"):FireAllClients({ texto = `{m.nome} nível {n + 1}!`, sub = `{p.DisplayName} investiu no mercado`, cor = "bom", dur = 4, som = "nivel" })
				end
			end
		end
	end)
end
return M
