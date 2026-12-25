-- Catálogo de produtos. `nivel` = nível do mercado que libera o setor.
local C = Color3.fromRGB
export type Produto = {
	id: string, nome: string, preco: number, nivel: number, setor: string,
	cor: Color3, cor2: Color3, forma: string, gelado: boolean?, porCaixa: number,
}
local lista: { Produto } = {
	{ id = "arroz", nome = "Arroz Tio Doido", preco = 12, nivel = 1, setor = "Mercearia", cor = C(245, 240, 225), cor2 = C(214, 40, 40), forma = "saco", porCaixa = 6 },
	{ id = "feijao", nome = "Feijão Pulo", preco = 9, nivel = 1, setor = "Mercearia", cor = C(110, 62, 40), cor2 = C(255, 200, 60), forma = "saco", porCaixa = 6 },
	{ id = "biscoito", nome = "Biscoito Crocodilo", preco = 6, nivel = 1, setor = "Lanches", cor = C(60, 170, 80), cor2 = C(255, 225, 90), forma = "pacote", porCaixa = 6 },
	{ id = "papel", nome = "Papel Nuvem 48 Rolos", preco = 18, nivel = 1, setor = "Limpeza", cor = C(150, 205, 245), cor2 = C(255, 255, 255), forma = "fardo", porCaixa = 6 },
	{ id = "banana", nome = "Banana Nervosa", preco = 5, nivel = 1, setor = "Hortifruti", cor = C(255, 214, 40), cor2 = C(110, 80, 30), forma = "banana", porCaixa = 6 },
	{ id = "leite", nome = "Leite da Mimosa", preco = 7, nivel = 1, setor = "Geladeira", cor = C(250, 250, 250), cor2 = C(50, 120, 220), forma = "caixinha", gelado = true, porCaixa = 6 },
	{ id = "refri", nome = "Refri Trovão", preco = 10, nivel = 1, setor = "Geladeira", cor = C(225, 50, 120), cor2 = C(60, 230, 220), forma = "garrafa", gelado = true, porCaixa = 6 },
	{ id = "pao", nome = "Pão Quentinho", preco = 8, nivel = 2, setor = "Padaria", cor = C(222, 160, 84), cor2 = C(160, 100, 45), forma = "pao", porCaixa = 6 },
	{ id = "cafe", nome = "Café Acorda Zé", preco = 16, nivel = 3, setor = "Mercearia", cor = C(70, 40, 28), cor2 = C(255, 130, 30), forma = "lata", porCaixa = 6 },
	{ id = "sabao", nome = "Sabão Escorrega", preco = 14, nivel = 3, setor = "Limpeza", cor = C(130, 90, 220), cor2 = C(120, 240, 170), forma = "caixinha", porCaixa = 6 },
	{ id = "carne", nome = "Bife do Brutus", preco = 28, nivel = 4, setor = "Açougue", cor = C(214, 70, 75), cor2 = C(255, 235, 225), forma = "bandeja", gelado = true, porCaixa = 6 },
	{ id = "sorvete", nome = "Sorvete Vulcão", preco = 22, nivel = 5, setor = "Congelados", cor = C(255, 150, 190), cor2 = C(110, 60, 40), forma = "pote", gelado = true, porCaixa = 6 },
}
local M = { lista = lista, porId = {} :: { [string]: Produto } }
for _, p in lista do
	M.porId[p.id] = p
end
-- "massa" é a caixa de pão cru: só vira produto depois do forno.
M.porId.massa = { id = "massa", nome = "Massa Crua", preco = 0, nivel = 2, setor = "Padaria", cor = C(245, 225, 185), cor2 = C(200, 170, 120), forma = "pao", porCaixa = 6 }
function M.liberados(nivel: number): { Produto }
	local r = {}
	for _, p in lista do
		if p.nivel <= nivel then
			table.insert(r, p)
		end
	end
	return r
end
-- produto que chega na entrega / fica no palete para abastecer `id`
function M.insumo(id: string): string
	return if id == "pao" then "massa" else id
end
return M
