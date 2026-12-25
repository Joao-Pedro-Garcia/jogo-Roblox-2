--!nocheck
-- Mini-estrutura de testes: roda tudo, imprime só o que falhou e uma linha de resumo; código de saída correto.
local process = require("@lune/process")
local Dom = require("./dom")
local Relogio = require("./relogio")
local Prova = {}
local falhas, passaram, notas = {}, 0, {}
local inicio = os.clock()
local filtro = process.env.FILTRO -- roda só testes cujo nome contém o texto
local ignorar = string.split(process.env.IGNORAR or "", "|") -- trechos de aviso tolerados (desenvolvimento)

local function curto(v): string
	return if type(v) == "string" then string.format("%q", v) else tostring(v)
end
function Prova.certo(cond, msg: string?)
	if not cond then
		error(msg or "condição falsa", 2)
	end
	return cond
end
function Prova.igual(a, b, msg: string?)
	if a ~= b then
		error(`{msg or "valores diferentes"}: veio {curto(a)}, esperava {curto(b)}`, 2)
	end
end
function Prova.perto(a: number, b: number, tol: number, msg: string?)
	if not (math.abs(a - b) <= tol) then
		error(`{msg or "valor fora da tolerância"}: veio {a}, esperava {b} ± {tol}`, 2)
	end
end
-- f precisa falhar com uma mensagem que contenha `trecho`.
function Prova.falha(f, trecho: string?)
	local ok, e = pcall(f)
	e = tostring(Relogio.texto(e))
	if ok then
		error(`era para dar erro{if trecho then " com " .. curto(trecho) else ""}`, 2)
	elseif trecho and not string.find(string.lower(e), string.lower(trecho), 1, true) then
		error(`erro diferente do esperado: {e}`, 2)
	end
end
-- Nenhum erro de script nem warn fora da lista de trechos permitidos.
function Prova.limpo(m, permitidos: { string }?)
	local function permitido(t: string): boolean
		for _, lista in { permitidos or {}, ignorar } do
			for _, p in lista do
				if p ~= "" and string.find(t, p, 1, true) then
					return true
				end
			end
		end
		return false
	end
	local vistos, linhas = {}, {}
	local function por(tipo, x, tb)
		local k = `{tipo} [{x.lado}] {x.texto}`
		vistos[k] = (vistos[k] or 0) + 1
		if vistos[k] == 1 then
			local pilha = {}
			for l in string.gmatch(tb or "", "[^\n]+") do
				if not string.find(l, "/motor/", 1, true) then
					table.insert(pilha, "        " .. l)
				end
			end
			table.insert(linhas, { k = k, t = x.t, tb = table.concat(pilha, "\n") })
		end
	end
	for _, e in m.erros do
		if not permitido(e.texto) then
			por("ERRO", e, e.tb)
		end
	end
	for _, a in m.avisos do
		if not permitido(a.texto) then
			por("AVISO", a)
		end
	end
	if #linhas > 0 then
		local r = {}
		for i, l in linhas do
			if i > 12 then
				table.insert(r, `... e mais {#linhas - 12} tipos`)
				break
			end
			table.insert(r, `t={string.format("%.1f", l.t)}s {l.k}{if vistos[l.k] > 1 then ` (x{vistos[l.k]})` else ""}{if l.tb ~= "" then "\n" .. l.tb else ""}`)
		end
		error("o jogo reclamou:\n      " .. table.concat(r, "\n      "), 2)
	end
end
function Prova.nota(texto: string)
	table.insert(notas, texto)
end
function Prova.teste(nome: string, f)
	if filtro and not string.find(nome, filtro, 1, true) then
		return
	end
	local t0 = os.clock()
	local ok, e = xpcall(f, function(e)
		return `{tostring(Relogio.texto(e))}\n{debug.traceback("", 2)}`
	end)
	if ok then
		passaram += 1
	else
		local linhas = {}
		for l in string.gmatch(e, "[^\n]+") do
			if #linhas == 0 or not string.find(l, "/motor/", 1, true) then
				table.insert(linhas, l)
			end
		end
		table.insert(falhas, `  FALHOU {nome}\n    {table.concat(linhas, "\n    ")}`)
	end
	if process.env.DETALHE then
		print(string.format("  %s %s (%.1fs)", if ok then "ok" else "XX", nome, os.clock() - t0))
	end
end
function Prova.fim(suite: string)
	for _, f in falhas do
		print(f)
	end
	for _, n in notas do
		print("  " .. n)
	end
	for rotulo, lista in { ["API real não simulada"] = Dom.naoSimulados, ["propriedade obsoleta gravada"] = Dom.obsoletos } do
		for k, onde in lista do
			print(`  nota: {rotulo}: {k} em {onde}`)
		end
	end
	print(string.format("%s %s: %d ok, %d falha(s) em %.1fs", if #falhas == 0 then "PASSOU" else "FALHOU", suite, passaram, #falhas, os.clock() - inicio))
	process.exit(if #falhas == 0 then 0 else 1)
end
return Prova
