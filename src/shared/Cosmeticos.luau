-- Loja pessoal: tudo comprado com moedas ganhas jogando. Nada pago, nada que dê vantagem desleal.
local C = Color3.fromRGB
local M = {}
M.categorias = { "uniforme", "chapeu", "carrinho", "ferramenta" }
M.nomesCategoria = { uniforme = "Uniformes", chapeu = "Chapéus", carrinho = "Carrinhos", ferramenta = "Ferramentas" }
M.itens = {
	{ id = "u_padrao", cat = "uniforme", nome = "Avental Clássico", preco = 0, cor = C(228, 38, 44), cor2 = C(255, 210, 31) },
	{ id = "u_noturno", cat = "uniforme", nome = "Turno da Noite", preco = 180, cor = C(38, 48, 98), cor2 = C(150, 225, 255) },
	{ id = "u_feira", cat = "uniforme", nome = "Rei da Feira", preco = 320, cor = C(52, 152, 72), cor2 = C(255, 170, 40) },
	{ id = "u_acougue", cat = "uniforme", nome = "Açougueiro Gentil", preco = 520, cor = C(248, 244, 238), cor2 = C(205, 50, 60) },
	{ id = "u_gerente", cat = "uniforme", nome = "Gerente de Araque", preco = 1200, cor = C(48, 44, 54), cor2 = C(240, 190, 70) },
	{ id = "u_disco", cat = "uniforme", nome = "Embalos de Sábado", preco = 2600, cor = C(235, 60, 190), cor2 = C(80, 245, 225) },
	{ id = "h_nenhum", cat = "chapeu", nome = "Sem Chapéu", preco = 0 },
	{ id = "h_bone", cat = "chapeu", nome = "Boné da Firma", preco = 80, cor = C(228, 38, 44) },
	{ id = "h_caixa", cat = "chapeu", nome = "Caixa na Cabeça", preco = 200, cor = C(196, 146, 92) },
	{ id = "h_banana", cat = "chapeu", nome = "Bananas na Cabeça", preco = 380, cor = C(255, 214, 40) },
	{ id = "h_padeiro", cat = "chapeu", nome = "Chapéu de Padeiro", preco = 450, cor = C(252, 252, 252) },
	{ id = "h_galinha", cat = "chapeu", nome = "Galinha de Estimação", preco = 900, cor = C(255, 250, 240) },
	{ id = "h_melancia", cat = "chapeu", nome = "Capacete de Melancia", preco = 1500, cor = C(48, 140, 62) },
	{ id = "h_coroa", cat = "chapeu", nome = "Coroa do Mês", preco = 4000, cor = C(255, 200, 40) },
	{ id = "c_padrao", cat = "carrinho", nome = "Carrinho Rangente", preco = 0, cor = C(190, 196, 204), cor2 = C(228, 38, 44) },
	{ id = "c_taxi", cat = "carrinho", nome = "Táxi de Compras", preco = 300, cor = C(255, 205, 30), cor2 = C(30, 30, 34) },
	{ id = "c_bolha", cat = "carrinho", nome = "Chiclete", preco = 600, cor = C(255, 130, 190), cor2 = C(150, 235, 255) },
	{ id = "c_foguete", cat = "carrinho", nome = "Foguetinho", preco = 1400, cor = C(240, 244, 250), cor2 = C(255, 110, 30), rastro = true },
	{ id = "c_ouro", cat = "carrinho", nome = "Carrinho de Ouro", preco = 5000, cor = C(255, 196, 40), cor2 = C(255, 240, 170), rastro = true },
	{ id = "f_padrao", cat = "ferramenta", nome = "Esfregão Velho", preco = 0, cor = C(150, 110, 70), forca = 1 },
	{ id = "f_micro", cat = "ferramenta", nome = "Esfregão de Microfibra", preco = 400, cor = C(60, 180, 230), forca = 1.5 },
	{ id = "f_turbo", cat = "ferramenta", nome = "Esfregão a Jato", preco = 1600, cor = C(255, 90, 40), forca = 2 },
}
M.porId = {}
for _, i in M.itens do
	M.porId[i.id] = i
end
M.padrao = { uniforme = "u_padrao", chapeu = "h_nenhum", carrinho = "c_padrao", ferramenta = "f_padrao" }
return M
