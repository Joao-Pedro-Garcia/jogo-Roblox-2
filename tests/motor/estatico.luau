--!nocheck
-- Varredura estática de src/: pega o que uma execução não alcança. Sintaxe, itens de Enum, classes, serviços,
-- API antiga, asset id inventado e os nomes fixos do contrato (remotes, efeitos, estatísticas, Config).
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Classes = require("./classes")
local Lugar = require("./lugar")
local Prova = require("./prova")
local arquivos = {} :: { [string]: string }
local function varrer(dir: string)
	for _, n in fs.readDir(dir) do
		local p = dir .. "/" .. n
		if fs.isDir(p) then
			varrer(p)
		elseif string.sub(n, -5) == ".luau" then
			arquivos[p] = fs.readFile(p)
		end
	end
end
varrer("src")
-- Código sem comentários (mantém as quebras de linha, para a numeração).
local function semComentario(s: string): string
	s = string.gsub(s, "%-%-%[(=*)%[.-%]%1%]", function()
		return ""
	end)
	return (string.gsub(s, "%-%-[^\n]*", ""))
end
local limpos = {}
for p, s in arquivos do
	limpos[p] = semComentario(s)
end
local function linha(s: string, pos: number): number
	local _, n = string.gsub(string.sub(s, 1, pos), "\n", "")
	return n + 1
end
-- Aplica `padrao` a todos os arquivos e junta as reclamações de f(captura1, captura2).
local function procurar(padrao: string, f, so: string?): { string }
	local r = {}
	for p, s in limpos do
		if not so or string.find(p, so, 1, true) then
			local ini = 1
			while true do
				local a, b, c1, c2 = string.find(s, padrao, ini)
				if not a then
					break
				end
				local e = f(c1, c2)
				if e then
					table.insert(r, `{p}:{linha(s, a)}: {e}`)
				end
				ini = b + 1
			end
		end
	end
	table.sort(r)
	return r
end
local function nenhum(lista: { string }, titulo: string)
	if #lista > 0 then
		error(`{titulo}:\n      ` .. table.concat(lista, "\n      ", 1, math.min(#lista, 25)), 0)
	end
end
local function conjunto(s: string): { [string]: boolean }
	local r = {}
	for w in string.gmatch(s, "[%w_]+") do
		r[w] = true
	end
	return r
end

Prova.teste("sintaxe de todos os arquivos", function()
	local r = {}
	for p, s in arquivos do
		local ok, e = pcall(luau.compile, s)
		if not ok then
			table.insert(r, `{p}: {string.match(tostring(e), "[^\n]+")}`)
		end
	end
	nenhum(r, "não compila")
end)
Prova.teste("todo Enum.X.Y existe", function()
	nenhum(procurar("Enum%.([%a_][%w_]*)%.([%a_][%w_]*)", function(e, item)
		local d = Classes.db:GetEnum(e)
		if not d then
			return `Enum.{e} não existe`
		elseif d.Items[item] == nil and not conjunto("GetEnumItems FromName FromValue")[item] then
			return `Enum.{e}.{item} não existe`
		end
		return nil
	end), "enum inválido")
end)
Prova.teste("classes criadas, procuradas e serviços existem", function()
	local r = procurar('Instance%.new%(%s*"([^"]*)"', function(c)
		local i = Classes.info(c)
		return if not i then `classe {c} não existe` elseif not i.criavel or i.servico then `classe {c} não pode ser criada` else nil
	end)
	for _, f in { "IsA", "FindFirstChildOfClass", "FindFirstChildWhichIsA", "FindFirstAncestorOfClass", "FindFirstAncestorWhichIsA" } do
		table.move(procurar(f .. '%(%s*"([^"]*)"', function(c)
			return if Classes.info(c) then nil else `classe {c} não existe ({f})`
		end), 1, 1000, #r + 1, r)
	end
	table.move(procurar('GetService%(%s*"([^"]*)"', function(c)
		local i = Classes.info(c)
		return if i and i.servico then nil else `serviço {c} não existe`
	end), 1, 1000, #r + 1, r)
	nenhum(r, "classe ou serviço inválido")
end)
Prova.teste("sem API antiga nem asset id inventado", function()
	local r = {}
	for _, f in { "wait", "spawn", "delay" } do
		table.move(procurar("[^%w_%.:]" .. f .. "%s*%(", function()
			return `{f}() antigo (use task.{f})`
		end), 1, 1000, #r + 1, r)
	end
	table.move(procurar("rbxassetid://(%d+)", function(id)
		return `asset id {id}`
	end), 1, 1000, #r + 1, r)
	table.move(procurar("roblox%.com/asset", function()
		return "url de asset"
	end), 1, 1000, #r + 1, r)
	nenhum(r, "proibido no projeto")
end)
Prova.teste("remotes, efeitos e estatísticas usam os nomes do contrato", function()
	local rede = limpos["src/shared/Rede.luau"]
	local nomes = {}
	for n in string.gmatch(string.match(rede, "M%.entrada = {(.-)\n}"), "\n%s*([%w_]+) =") do
		nomes[n] = "entrada"
	end
	for n in string.gmatch(string.match(rede, "M%.saida = {(.-)\n}"), '"([%w_]+)"') do
		nomes[n] = "saida"
	end
	local r = procurar('remoto%(%s*"([^"]*)"', function(n)
		return if nomes[n] then nil else `remote {n} não existe em Rede`
	end)
	table.move(procurar('ouvir%(%s*"([^"]*)"', function(n)
		return if nomes[n] == "entrada" then nil else `Interacao.ouvir("{n}") não é remote de entrada`
	end, "src/server"), 1, 1000, #r + 1, r)
	local doc = fs.readFile("docs/ARQUITETURA.md")
	local stats = conjunto((string.match(doc, "## Estatísticas[^\n]*\n([^\n]+)")))
	stats.turnos, stats.estrelas = true, true
	for _, padrao in { 'Rodada%.stat%([^,]+,%s*"([^"]*)"', 'statDireto%([^,]+,%s*"([^"]*)"' } do
		table.move(procurar(padrao, function(n)
			return if stats[n] then nil else `estatística {n} fora do contrato`
		end), 1, 1000, #r + 1, r)
	end
	-- efeito emitido no servidor precisa ter quem o desenhe no cliente
	local tratados = limpos["src/client/Controllers/Efeitos.luau"] or ""
	for _, padrao in { '[%s%.]efeito%(%s*"([^"]*)"', 'remoto%("Efeito"%):FireAllClients%(%s*"([^"]*)"', 'remoto%("Efeito"%):FireClient%([^,]+,%s*"([^"]*)"' } do
		table.move(procurar(padrao, function(n)
			for _, p in { `[%.]{n}%f[^%w_]`, `"{n}"`, `%f[%w_]{n}%s*=` } do
				for q, s in limpos do
					if string.find(q, "src/client", 1, true) and string.find(s, p) then
						return nil
					end
				end
			end
			return `efeito "{n}" não é tratado por nenhum controlador do cliente`
		end, "src/server"), 1, 1000, #r + 1, r)
	end
	if tratados == "" then
		Prova.nota("pulado: tratadores de efeito (Controllers/Efeitos ainda não existe)")
	end
	nenhum(r, "nome fora do contrato")
end)
Prova.teste("chaves de Config usadas no código existem", function()
	local C = Lugar.dados("Config")
	local r = procurar("Config%.([%u][%w_]*)", function(k)
		return if C[k] ~= nil then nil else `Config.{k} não existe`
	end)
	for _, t in { "RECOMPENSA", "PENALIDADE_REPUTACAO", "MODOS", "FASES" } do
		table.move(procurar(`Config%.{t}%.([%a][%w_]*)`, function(k)
			return if C[t][k] ~= nil then nil else `Config.{t}.{k} não existe`
		end), 1, 1000, #r + 1, r)
	end
	nenhum(r, "Config inexistente")
end)
Prova.fim("estática")
