--!nocheck
-- Persistência: perfil, trava de sessão, falhas do DataStore, saída durante a carga, encerramento.
-- Roda só o núcleo do servidor (Lugar.nucleo) no simulador. Uso: lune run tests/persistencia
local Lugar = require("./motor/lugar")
local Mundo = require("./motor/mundo")
local Prova = require("./motor/prova")
local teste, igual, certo, limpo = Prova.teste, Prova.igual, Prova.certo, Prova.limpo
local LOJA, ID = "MercadoMaluco_v1", 501
local CHAVE = "jogador_" .. ID
local AUSENTE = "serviço ausente"

local function servidor(opc)
	opc = opc or {}
	opc.molde = Lugar.nucleo()
	opc.dt = 1 / 30
	return Mundo.novo(opc)
end
local function entrar(m, id)
	return m:entrar({ nome = "Ana" .. (id or ID), id = id or ID })
end
local function perfil(m, j)
	return m:S().Perfil.get(j.px)
end
local function carregado(m, j, seg)
	return certo(m:avancar(seg or 10, function()
		return perfil(m, j)
	end), "perfil não carregou")
end
local function dar(m, j, n)
	m:noServidor(function(S)
		S.Economia.ganhar(j.px, n, "teste", nil, true)
	end)
end
local function nuvemDe(m, id)
	return m.nuvem:ler(LOJA, "jogador_" .. (id or ID))
end
local function guardar(nuvem, dados, trava)
	nuvem:gravar(LOJA, CHAVE, { dados = dados, trava = trava })
end
local function cadaModo(nome, f)
	for _, adiado in { false, true } do
		for _, ordem in { "jogador", "personagem" } do
			teste(`{nome} [{if adiado then "adiado" else "imediato"}, {ordem} sai antes]`, function()
				f({ adiado = adiado, ordemSaida = ordem })
			end)
		end
	end
end

cadaModo("salva na saída e recarrega em outro servidor", function(opc)
	local a = servidor(opc)
	local j = entrar(a)
	carregado(a, j)
	igual(perfil(a, j).moedas, 100, "prêmio diário")
	igual(j.px.leaderstats.Moedas.Value, 0, "leaderstats ainda não publicado")
	dar(a, j, 1234)
	a:avancar(1)
	igual(j.px.leaderstats.Moedas.Value, 1334)
	igual(j:ultimo("Perfil").moedas, 1334)
	a:noServidor(function(S)
		S.Rodada.statDireto(j.px, "turnos", 1)
	end)
	a:sair(j)
	a:avancar(3)
	local v = nuvemDe(a)
	igual(v.trava, nil, "trava devolvida")
	igual(v.dados.moedas, 1334 + 50, "moedas + conquista Primeiro Dia")
	certo(v.dados.conquistas.novato)
	limpo(a, { AUSENTE })
	local b = servidor({ nuvem = a.nuvem, relogio = a.relogio, jobId = "B", adiado = opc.adiado })
	local k = entrar(b)
	carregado(b, k)
	igual(perfil(b, k).moedas, 1384, "sem segundo prêmio diário no mesmo dia")
	igual(perfil(b, k).stats.turnos, 1)
	limpo(b, { AUSENTE })
end)
teste("compra, uso e título sobrevivem à troca de servidor", function()
	local a = servidor()
	local j = entrar(a)
	carregado(a, j)
	dar(a, j, 400)
	j:enviar("Loja", "comprar", "h_bone")
	a:avancar(0.5)
	j:enviar("Loja", "comprar", "u_noturno")
	a:avancar(0.5)
	j:enviar("Loja", "equipar", "u_padrao")
	a:avancar(0.5)
	igual(perfil(a, j).moedas, 500 - 80 - 180)
	a:sair(j)
	a:avancar(2)
	local b = servidor({ nuvem = a.nuvem, relogio = a.relogio, jobId = "B" })
	local k = entrar(b)
	carregado(b, k)
	b:avancar(1)
	local p = perfil(b, k)
	certo(p.possui.h_bone and p.possui.u_noturno and not p.possui.h_coroa)
	igual(p.equipado.chapeu, "h_bone")
	igual(p.equipado.uniforme, "u_padrao")
	igual(k.px:GetAttribute("Chapeu"), "h_bone")
	igual(k.px:GetAttribute("Uniforme"), "u_padrao")
end)
teste("dados corrompidos viram perfil válido sem perder o que presta", function()
	local casos = {
		"texto solto", 42, {},
		{ moedas = "muitas", possui = 7, equipado = "nada", stats = "x", conquistas = false, mercado = "y", titulo = 9, recorde = "z", ultimoDia = "hoje" },
		{ moedas = 77, possui = { h_bone = true }, equipado = { uniforme = "u_inexistente", chapeu = "h_coroa", carrinho = "h_bone", ferramenta = 3 }, mercado = { nivel = "dez", xp = {}, melhorias = 5 } },
		{ moedas = 77, mercado = { nivel = 99, xp = 1e9, melhorias = { prateleira = 40, inventada = 2 } } },
		{ moedas = 77, mercado = { nivel = -3, xp = -10, melhorias = {} } },
	}
	for i, dados in casos do
		local m = servidor()
		guardar(m.nuvem, dados)
		local j = entrar(m)
		carregado(m, j)
		m:avancar(1)
		local p = perfil(m, j)
		local base = if type(dados) == "table" and dados.moedas == 77 then 77 else 0
		igual(p.moedas, base + 100, `caso {i}: moedas`)
		igual(p.equipado.uniforme, "u_padrao", `caso {i}`)
		igual(p.equipado.chapeu, "h_nenhum", `caso {i}: não possui a coroa`)
		igual(p.equipado.carrinho, "c_padrao", `caso {i}: categoria trocada`)
		igual(p.equipado.ferramenta, "f_padrao", `caso {i}`)
		certo(p.possui.u_padrao and p.possui.f_padrao, `caso {i}: itens básicos`)
		local nivel = m:S().Estado.get("Nivel")
		certo(nivel >= 1 and nivel <= 10, `caso {i}: nível {nivel}`)
		certo(m:S().Estado.melhoria("prateleira") <= 3, `caso {i}: melhoria acima do teto`)
		dar(m, j, 10)
		m:sair(j)
		m:avancar(2)
		igual(nuvemDe(m).dados.moedas, base + 110, `caso {i}: salvou`)
		limpo(m, { AUSENTE })
	end
end)
teste("trava: segundo servidor espera o primeiro soltar e lê o valor novo", function()
	local a = servidor({ jobId = "A" })
	local j = entrar(a)
	carregado(a, j)
	dar(a, j, 500)
	local b = servidor({ nuvem = a.nuvem, relogio = a.relogio, jobId = "B" })
	local k = entrar(b)
	b:avancar(6)
	igual(perfil(b, k), nil, "B não pode carregar enquanto A segura")
	dar(a, j, 1)
	a:sair(j)
	carregado(b, k, 10)
	igual(perfil(b, k).moedas, 601)
	igual(nuvemDe(b).trava.sessao, "B")
	limpo(a, { AUSENTE })
	limpo(b, { AUSENTE })
end)
teste("trava: servidor morto não prende o jogador para sempre", function()
	local a = servidor({ jobId = "A" })
	local j = entrar(a)
	carregado(a, j)
	dar(a, j, 500)
	a:avancar(70) -- autosave
	a:matar()
	local b = servidor({ nuvem = a.nuvem, relogio = a.relogio, jobId = "B" })
	local k = entrar(b)
	carregado(b, k, 40)
	igual(perfil(b, k).moedas, 600, "o autosave de A vale")
	certo(b:avancar(1) == nil)
	b:sair(k)
	b:avancar(2)
	igual(nuvemDe(b).trava, nil)
end)
teste("trava roubada: servidor antigo ainda vivo não sobrescreve o novo", function()
	local a = servidor({ jobId = "A" })
	local j = entrar(a)
	carregado(a, j)
	local b = servidor({ nuvem = a.nuvem, relogio = a.relogio, jobId = "B" })
	local k = entrar(b)
	carregado(b, k, 40)
	dar(b, k, 1000)
	b:avancar(65)
	dar(a, j, 7)
	a:avancar(65)
	a:sair(j)
	a:avancar(3)
	igual(nuvemDe(b).dados.moedas, 1100, "A apagou o progresso de B")
	igual(nuvemDe(b).trava.sessao, "B")
	b:sair(k)
	b:avancar(3)
	igual(nuvemDe(b).dados.moedas, 1100)
end)
teste("DataStore fora do ar: perfil temporário nunca é salvo, mesmo se o serviço voltar", function()
	local m = servidor()
	guardar(m.nuvem, { moedas = 9000, possui = { h_coroa = true } })
	m.nuvem.falha = function()
		return "502: API Services rejected request with error. HTTP 502"
	end
	local j = entrar(m)
	carregado(m, j, 60)
	certo(perfil(m, j).moedas <= 100, "perfil novo")
	m:avancar(1)
	certo(j:ultimo("Perfil").temporario, "cliente sabe que é temporário")
	igual(j:ultimo("Aviso").texto, "Progresso temporário")
	m.nuvem.falha = nil
	dar(m, j, 5)
	m:avancar(130)
	m:sair(j)
	m:avancar(20)
	igual(nuvemDe(m).dados.moedas, 9000, "save bom foi sobrescrito")
	certo(nuvemDe(m).dados.possui.h_coroa)
	limpo(m, { AUSENTE })
end)
teste("DataStore inacessível (Studio sem API): joga sem salvar e sem erro", function()
	local m = servidor({ studio = true, nuvem = (function()
		local n = Mundo.Nuvem.nova()
		n.indisponivel = true
		return n
	end)() })
	local j = entrar(m)
	carregado(m, j)
	dar(m, j, 5)
	m:sair(j)
	m:avancar(5)
	igual(#m.nuvem.pedidos, 0)
	limpo(m, { AUSENTE, "DataStore indisponível" })
end)
teste("soluço ao salvar: tenta de novo até conseguir", function()
	local m = servidor()
	local j = entrar(m)
	carregado(m, j)
	dar(m, j, 50)
	local n = 0
	m.nuvem.falha = function()
		n += 1
		return if n <= 3 then "500: InternalError" else nil
	end
	m:sair(j)
	m:avancar(20)
	igual(nuvemDe(m).dados.moedas, 150)
	igual(nuvemDe(m).trava, nil)
	limpo(m, { AUSENTE, "falha ao salvar" })
end)
cadaModo("sair durante a carga devolve a trava e não apaga o save", function(opc)
	opc.nuvem = Mundo.Nuvem.nova()
	opc.nuvem.latencia = 2
	guardar(opc.nuvem, { moedas = 777 })
	local m = servidor(opc)
	local j = entrar(m)
	m:avancar(1)
	m:sair(j)
	m:avancar(10)
	igual(nuvemDe(m).dados.moedas, 777)
	igual(nuvemDe(m).trava, nil, "trava presa")
	igual(perfil(m, j), nil, "perfil de quem já saiu ficou na memória")
	limpo(m, { AUSENTE })
end)
teste("sair enquanto espera a trava de outro servidor não rouba nada", function()
	local a = servidor({ jobId = "A" })
	local j = entrar(a)
	carregado(a, j)
	local b = servidor({ nuvem = a.nuvem, relogio = a.relogio, jobId = "B" })
	local k = entrar(b)
	b:avancar(5)
	b:sair(k)
	b:avancar(40)
	igual(nuvemDe(a).trava.sessao, "A")
	limpo(b, { AUSENTE })
end)
teste("autosave grava sem ninguém sair e renova a trava", function()
	local m = servidor()
	local j = entrar(m)
	carregado(m, j)
	local antes = nuvemDe(m).trava.hora
	dar(m, j, 321)
	m:avancar(75)
	igual(nuvemDe(m).dados.moedas, 421)
	certo(nuvemDe(m).trava.hora >= antes + 50, "trava não renovada")
end)
for _, caso in { { "jogadores ainda dentro", false, 0.2 }, { "jogadores expulsos antes", true, 0.2 }, { "nuvem lenta", false, 4 }, { "com falhas passageiras", false, 0.2, 2 } } do
	teste(`BindToClose salva todo mundo: {caso[1]}`, function()
		local m = servidor()
		local js = {}
		for i = 1, 8 do
			js[i] = entrar(m, 600 + i)
		end
		m:avancar(10)
		for i, j in js do
			dar(m, j, i * 10)
		end
		m.nuvem.latencia = caso[3]
		local n = {}
		m.nuvem.falha = function(_, _, chave)
			n[chave] = (n[chave] or 0) + 1
			return if caso[4] and n[chave] <= caso[4] then "500: InternalError" else nil
		end
		certo(m:fechar(caso[2]), "BindToClose passou de 30 s")
		for i in js do
			igual(nuvemDe(m, 600 + i).dados.moedas, 100 + i * 10, `jogador {i}`)
			igual(nuvemDe(m, 600 + i).trava, nil, `trava do jogador {i}`)
		end
		limpo(m, { AUSENTE, "falha ao salvar" })
	end)
end
teste("sair e voltar logo no MESMO servidor não perde progresso", function()
	local m = servidor()
	local j = entrar(m)
	carregado(m, j)
	dar(m, j, 900)
	local n = 0
	m.nuvem.falha = function(op)
		n += 1
		return if n == 1 then "500: InternalError" else nil -- a gravação da saída falha uma vez e tenta de novo
	end
	m:sair(j)
	m:avancar(0.5)
	local k = entrar(m)
	carregado(m, k, 30)
	igual(perfil(m, k).moedas, 1000, "voltou com o save velho")
	m:avancar(20)
	m:sair(k)
	m:avancar(10)
	igual(nuvemDe(m).dados.moedas, 1000)
end)
teste("autosave atrasado não prende a trava de quem já saiu", function()
	local m = servidor()
	local j = entrar(m)
	carregado(m, j)
	local n = 0
	m.nuvem.falha = function()
		n += 1
		return if n == 1 then "500: InternalError" else nil -- só a 1ª tentativa do autosave falha
	end
	m:avancar(80, function()
		return n >= 1
	end)
	m:sair(j) -- salva e solta a trava enquanto o autosave ainda vai tentar de novo
	m:avancar(20)
	igual(nuvemDe(m).trava, nil, "o autosave repetido voltou a travar o save")
end)
teste("mercado coletivo: melhor nível vale para todos e volta para o save", function()
	local m = servidor()
	m.nuvem:gravar(LOJA, "jogador_701", { dados = { mercado = { nivel = 4, xp = 100, melhorias = { piso = 2 } } } })
	m.nuvem:gravar(LOJA, "jogador_702", { dados = { mercado = { nivel = 2, xp = 900, melhorias = { gerador = 1 } } } })
	local a, b = entrar(m, 701), entrar(m, 702)
	carregado(m, a)
	carregado(m, b)
	local E = m:S().Estado
	igual(E.get("Nivel"), 4)
	igual(E.get("XP"), 100)
	igual(E.melhoria("piso"), 2)
	igual(E.melhoria("gerador"), 1)
	m:noServidor(function(S)
		S.Perfil.xpMercado(4400 + 10)
	end)
	igual(E.get("Nivel"), 5, "subiu de nível")
	igual(E.get("XP"), 10)
	m:sair(a)
	m:sair(b)
	m:avancar(3)
	for _, id in { 701, 702 } do
		local d = nuvemDe(m, id).dados.mercado
		igual(d.nivel, 5)
		igual(d.xp, 10)
		igual(d.melhorias.piso, 2)
		igual(d.melhorias.gerador, 1)
	end
	limpo(m, { AUSENTE })
end)
teste("recordes: só sobem, ordenados, e falha não derruba nada", function()
	local m = servidor()
	local R = "MercadoMaluco_Recordes_v1"
	m.nuvem:gravar(R, "u801", 500)
	m:noServidor(function(S)
		S.Recordes.registrar(300, { { id = 801, moedas = 200, recorde = true }, { id = 802, moedas = 350, recorde = true }, { id = 803, moedas = 999, recorde = false } })
	end)
	m:avancar(5)
	igual(m.nuvem:ler(R, "u801"), 500, "recorde nunca diminui")
	igual(m.nuvem:ler(R, "u802"), 350)
	igual(m.nuvem:ler(R, "u803"), nil)
	local top = m:S().Recordes.top
	igual(top[1].valor, 500)
	igual(top[2].valor, 350)
	m.nuvem.falha = function()
		return "502"
	end
	m:noServidor(function(S)
		certo(not S.Recordes.registrar(100, {}), "não bateu o recorde da sessão")
	end)
	m:avancar(5)
	limpo(m, { AUSENTE })
end)
teste("orçamento de pedidos: 8 jogadores por 10 min cabem no limite do DataStore", function()
	local m = servidor()
	for i = 1, 8 do
		entrar(m, 900 + i)
	end
	m:avancar(600)
	local n = 0
	for _, p in m.nuvem.pedidos do
		n += 1
	end
	certo(n / 10 <= 60 + 8 * 10, `{n / 10} pedidos/min`)
	limpo(m, { AUSENTE })
end)
Prova.fim("persistência")
