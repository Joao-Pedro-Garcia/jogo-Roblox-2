-- Regras de interação usadas pelos DOIS lados: o cliente mostra o balão, o servidor valida.
-- resolver(tipo, attrs, carga, fase) → primaria?, secundaria?
-- cada ação: { id, texto, segurar? (segundos), icone? }  Alvos = instâncias com a tag "Interativo" e atributo Tipo.
local Produtos = require(script.Parent.Produtos)
local Config = require(script.Parent.Config)
local Carga = require(script.Parent.Carga)
export type Acao = { id: string, texto: string, segurar: number? }
local M = {}
local function nome(id: string?): string
	local p = id and Produtos.porId[id]
	return p and p.nome or "?"
end
M.nome = nome
local R: { [string]: (a: { [string]: any }, c: Carga.Carga?) -> (Acao?, Acao?) } = {}
function R.Prateleira(a, c)
	if a.Bloqueada then
		return nil
	end
	if a.Tremendo then
		return { id = "segurar", texto = "SEGURAR A PRATELEIRA!", segurar = 1.6 }
	end
	if a.Desabada then
		return { id = "arrumar", texto = "Arrumar prateleira", segurar = 1.4 }
	end
	if a.Defeito then
		return { id = "pancada", texto = "Dar uma pancada técnica" }
	end
	if c and c.tipo == "caixa" and c.produto == a.Produto then
		if a.Estoque < a.Capacidade then
			return { id = "repor", texto = "Repor " .. nome(a.Produto), segurar = 0.35 }
		end
	elseif c and c.tipo == "item" and c.produto == a.Produto then
		return { id = "devolver", texto = "Devolver" }
	elseif not c and (a.Estoque or 0) > 0 then
		return { id = "pegarItem", texto = "Pegar " .. nome(a.Produto) }
	end
	return nil
end
function R.Palete(a, c)
	if a.Bloqueada then
		return nil
	end
	if not c and (a.Estoque or 0) > 0 then
		return { id = "pegarCaixa", texto = "Pegar caixa: " .. nome(a.Produto) }
	elseif c and c.tipo == "caixa" and c.produto == a.Produto and c.qtd == Produtos.porId[a.Produto].porCaixa and a.Estoque < Config.CAP_PALETE then
		return { id = "guardar", texto = "Guardar no estoque" }
	end
	return nil
end
function R.Caixa(a, c)
	return if not c then { id = "pegar", texto = "Pegar caixa: " .. nome(a.Produto) } else nil
end
function R.ItemSolto(a, c)
	return { id = "recolher", texto = "Recolher " .. nome(a.Produto) }
end
function R.Poca(a, c)
	return if c and c.tipo == "esfregao" then { id = "esfregar", texto = "Esfregar" } else nil
end
function R.Esfregoes(a, c)
	if not c then
		return { id = "pegar", texto = "Pegar esfregão" }
	elseif c.tipo == "esfregao" then
		return { id = "guardar", texto = "Guardar esfregão" }
	end
	return nil
end
function R.Forno(a, c)
	if a.Bloqueada then
		return nil
	end
	if a.Estado == "vazio" and c and c.tipo == "caixa" and c.produto == "massa" then
		return { id = "assar", texto = "Botar para assar" }
	elseif a.Estado == "pronto" and not c then
		return { id = "tirar", texto = "Tirar o pão!" }
	elseif a.Estado == "queimado" then
		return { id = "apagar", texto = "Apagar o incêndio (de leve)", segurar = 1.5 }
	end
	return nil
end
function R.Registradora(a, c)
	if a.Automatico then
		return if a.Travado then { id = "destravar", texto = "Convencer a máquina" } else nil
	end
	return if not c and (a.Operador or 0) == 0 then { id = "operar", texto = "Operar o caixa" } else nil
end
function R.Pedidos(a, c)
	if c and c.tipo == "item" and type(a.Falta) == "string" and string.find("," .. a.Falta .. ",", "," .. c.produto .. ",", 1, true) then
		return { id = "entregar", texto = "Entregar " .. nome(c.produto) }
	end
	return nil
end
function R.Telefone(a, c)
	return if a.Tocando then { id = "atender", texto = "Atender o telefone" } else nil
end
function R.Cliente(a, c)
	if a.Estado == "fugindo" then
		return { id = "agarrar", texto = "PEGA LADRÃO!" }
	elseif a.Pedindo and a.Pedindo ~= "" then
		if c and c.tipo == "item" and c.produto == a.Pedindo then
			return { id = "entregar", texto = "Entregar " .. nome(a.Pedindo) }
		end
	elseif a.Estado == "perdido" then
		return { id = "ajudar", texto = "Mostrar o caminho" }
	end
	return nil
end
function R.Galinha(a, c)
	return if not c then { id = "pegar", texto = "Pegar a galinha" } else nil
end
function R.Galinheiro(a, c)
	return if c and c.tipo == "galinha" then { id = "guardar", texto = "Devolver ao galinheiro" } else nil
end
function R.Carrinho(a, c)
	if (a.Dono or 0) ~= 0 then
		return nil
	end
	if a.Desgovernado then
		return { id = "domar", texto = "DOMAR O CARRINHO!" }
	end
	if c and c.tipo == "caixa" then
		return if (a.Carregadas or 0) < Config.CAP_CARRINHO then { id = "carregar", texto = "Colocar no carrinho" } else nil
	elseif not c then
		return { id = "empurrar", texto = "Empurrar carrinho" }, if (a.Carregadas or 0) > 0 then { id = "descarregar", texto = "Pegar caixa do carrinho" } else nil
	end
	return nil
end
function R.Disjuntor(a, c)
	return if a.Desligado then { id = "ligar", texto = "Religar a energia", segurar = 1.2 } else nil
end
function R.Armario(a, c)
	return { id = "abrir", texto = "Armário (uniformes)" }
end
local SEMPRE = { Armario = true, Carrinho = true } -- funcionam fora do turno
function M.resolver(tipo: string, attrs: { [string]: any }, carga: Carga.Carga?, fase: string): (Acao?, Acao?)
	local f = R[tipo]
	if not f or (fase ~= "Turno" and not SEMPRE[tipo]) then
		return nil
	end
	return f(attrs, carga)
end
return M
