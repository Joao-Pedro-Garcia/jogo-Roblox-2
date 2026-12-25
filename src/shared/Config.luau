-- Todos os números de balanceamento ficam aqui.
local C = {}
C.VERSAO = "1.0.0"
C.MAX_JOGADORES = 8
C.FASES = { Intervalo = "Intervalo", Turno = "Turno", Resultado = "Resultado" }
C.TEMPO_INTERVALO = 25
C.TEMPO_RESULTADO = 14
C.MODOS = {
	normal = { nome = "Turno Normal", desc = "O dia a dia. Dizem que é tranquilo.", tempo = 240, clientes = 1, caos = 1, premio = 1, nivel = 1 },
	lotado = { nome = "Dia de Pagamento", desc = "Todo mundo veio. Ao mesmo tempo.", tempo = 210, clientes = 1.6, caos = 1.25, premio = 1.35, nivel = 1 },
	relogio = { nome = "Contra o Relógio", desc = "Começa com 75s. Cada serviço dá mais tempo.", tempo = 75, clientes = 1.2, caos = 1, premio = 1.25, nivel = 2, tempoExtra = 3.5, tempoMax = 300 },
	apocalipse = { nome = "Sexta Maluca", desc = "Um acontecimento atrás do outro. Boa sorte.", tempo = 180, clientes = 1.2, caos = 2.4, premio = 1.6, nivel = 3 },
}
-- "Maluquice do dia": um modificador sorteado por turno.
C.MODIFICADORES = {
	{ id = "nenhum", nome = "Dia comum", desc = "Suspeito...", peso = 3 },
	{ id = "encerado", nome = "Chão Encerado", desc = "Carrinhos deslizam muito mais.", peso = 2 },
	{ id = "gigantes", nome = "Clientes Gigantes", desc = "Não pergunte o que eles comem.", peso = 2 },
	{ id = "mini", nome = "Clientes de Bolso", desc = "Cuidado onde pisa.", peso = 2 },
	{ id = "arremesso", nome = "Liga do Arremesso", desc = "Cestas valem o triplo!", peso = 2 },
	{ id = "galinhas", nome = "Dia da Granja", desc = "Mais galinhas. Bem mais galinhas.", peso = 1 },
}
C.CAP_PRATELEIRA = 24
C.CAP_PALETE = 8 -- caixas
C.PALETE_INICIAL = 3
C.PRATELEIRA_INICIAL = 10
C.ESTOQUE_BAIXO = 6
C.INTERVALO_ENTREGA = 55
C.CAIXAS_POR_ENTREGA = 5 -- +1 por jogador extra
C.MAX_CAIXAS_SOLTAS = 36
C.MAX_ITENS_SOLTOS = 45
C.MAX_POCAS = 10
C.CAP_CARRINHO = 4
C.TEMPO_FORNO = 9
C.TEMPO_QUEIMA = 22
C.CLIENTES_BASE = 7
C.CLIENTES_POR_JOGADOR = 2
C.CLIENTES_MAX = 20
C.ALCANCE = 11 -- distância máxima de interação validada pelo servidor
C.ALCANCE_CLIENTE = 8.5
C.VELOCIDADE = 18
C.VELOCIDADE_TURBO = 30
C.TURBO_DURACAO = 1.6
C.TURBO_RECARGA = 4
C.ARREMESSO_MAX = 62
C.META_BASE = 260 -- receita do turno para 1 estrela, nível 1, 1 jogador
C.RECOMPENSA = {
	repor = 10, arremesso = 14, guardar = 5, recolher = 2, limpar = 9, atender = 8, itemBipado = 1, trocoCerto = 6,
	combo = 1, ajudar = 10, pedidoItem = 7, pedidoCompleto = 35, pedidoAbsurdo = 90, assar = 8, apagar = 6,
	galinha = 18, ladrao = 40, melancia = 60, carrinho = 12, conserto = 20, disjuntor = 30, segurar = 25, destravar = 5,
	meta = 40, estrela = 30, diario = 100,
}
C.PENALIDADE_REPUTACAO = { clienteBravo = 6, roubo = 8, queimado = 3 }
-- XP do mercado para cada nível (índice = nível atual → próximo)
C.XP_NIVEL = { 500, 1300, 2600, 4500, 7500, 12000, 18000, 26000, 36000 }
C.NIVEL_MAX = 10
C.MELHORIAS = {
	{ id = "prateleira", nome = "Prateleira XG", desc = "+6 unidades em cada prateleira", icone = "📦", precos = { 250, 700, 1600 }, nivel = 1 },
	{ id = "esteira", nome = "Esteira Nervosa", desc = "Autoatendimento 20% mais rápido e menos ranzinza", icone = "🛒", precos = { 300, 800, 1800 }, nivel = 1 },
	{ id = "piso", nome = "Piso Antiderrapante", desc = "Poças menores e tombos mais curtos", icone = "🧽", precos = { 200, 600, 1400 }, nivel = 1 },
	{ id = "gerador", nome = "Gerador do Seu Zé", desc = "O apagão religa sozinho mais cedo", icone = "⚡", precos = { 350, 900, 2000 }, nivel = 2 },
	{ id = "forno", nome = "Forno Vulcânico", desc = "Pão pronto mais rápido e demora mais a queimar", icone = "🥖", precos = { 300, 800, 1700 }, nivel = 2 },
	{ id = "marketing", nome = "Carro de Som", desc = "+5% na receita de cada venda", icone = "📣", precos = { 500, 1300, 3000 }, nivel = 3 },
}
return C
