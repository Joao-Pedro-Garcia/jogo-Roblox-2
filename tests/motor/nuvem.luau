--!nocheck
-- DataStoreService simulado. A `Nuvem` é compartilhada por vários servidores (mundos), então dá para
-- testar trava de sessão com dois servidores vivos. Valores viajam por JSON, como no serviço real:
-- o que não é JSON (NaN, função, tabela mista) falha, e nada fica compartilhado por referência.
local serde = require("@lune/serde")
local Classes = require("./classes")
local Dom = require("./dom")
local Servicos = require("./servicos")
local eu, falha, objeto = Dom.eu, Dom.falha, Dom.objeto
local Nuvem = {}
Nuvem.__index = Nuvem

function Nuvem.nova()
	return setmetatable({
		lojas = {}, -- [nome] = { [chave] = { json, versao } }
		latencia = 0.15,
		-- falha(op, loja, chave) -> texto do erro ou nil; indisponivel: GetDataStore dá erro (Studio sem API)
		falha = nil, indisponivel = false,
		pedidos = {}, -- histórico { op, loja, chave, t, ok }
	}, Nuvem)
end
function Nuvem:loja(nome: string)
	self.lojas[nome] = self.lojas[nome] or {}
	return self.lojas[nome]
end
local function decodificar(r)
	return r and serde.decode("json", r.json).v
end
-- Leitura/escrita direta para os testes (sem latência nem falha).
function Nuvem:ler(nome: string, chave: string): any
	return decodificar(self:loja(nome)[chave])
end
function Nuvem:gravar(nome: string, chave: string, valor: any)
	local e = Servicos.jsonavel(valor, "valor")
	if e then
		error(`104: Cannot store {e}`, 0)
	end
	local r = self:loja(nome)[chave]
	self:loja(nome)[chave] = { json = serde.encode("json", { v = valor }), versao = (r and r.versao or 0) + 1 }
end

local function chaveValida(chave)
	if type(chave) ~= "string" then
		falha(`DataStore: key must be a string, got {Dom.tipoDe(chave)}`)
	elseif chave == "" or #chave > 50 then
		falha(`DataStore: key name must be 1 to 50 characters ({#chave})`)
	end
end
-- Executa `f` depois da latência; `f` decide o resultado olhando o estado da nuvem naquele instante.
local function pedir(no, op: string, chave, f)
	local d = no.loja
	chaveValida(chave)
	local dom, n = no.dom, d.nuvem
	local atraso = if type(n.latencia) == "function" then n.latencia(op, d.nome, chave) else n.latencia
	dom.relogio:wait(dom, atraso)
	local e = n.falha and n.falha(op, d.nome, chave)
	table.insert(n.pedidos, { op = op, loja = d.nome, chave = chave, t = dom.relogio.agora, ok = not e, servidor = dom.nome })
	if e then
		falha(e)
	end
	return f(d.nuvem, d.nome)
end
local function infoChave(r)
	return r and (objeto("DataStoreKeyInfo", function(_, k)
		if k == "Version" then
			return tostring(r.versao)
		elseif k == "GetUserIds" or k == "GetMetadata" then
			return function()
				return {}
			end
		end
		falha(`{k} is not a valid member of DataStoreKeyInfo`)
	end))
end
local LOJA = {
	GetAsync = function(px, chave)
		return pedir(eu(px, "GetAsync"), "Get", chave, function(n, nome)
			local r = n:loja(nome)[chave]
			return decodificar(r), infoChave(r)
		end)
	end,
	SetAsync = function(px, chave, valor)
		return pedir(eu(px, "SetAsync"), "Set", chave, function(n, nome)
			n:gravar(nome, chave, valor)
			return tostring(n:loja(nome)[chave].versao)
		end)
	end,
	UpdateAsync = function(px, chave, f)
		local no = eu(px, "UpdateAsync")
		if type(f) ~= "function" then
			falha("UpdateAsync: transformFunction expected")
		end
		return pedir(no, "Update", chave, function(n, nome)
			local r = n:loja(nome)[chave]
			-- a transformação não pode ceder (yield), como no serviço real
			local co = coroutine.create(f)
			local ok, novo = coroutine.resume(co, decodificar(r), infoChave(r))
			if not ok then
				falha(tostring(novo))
			elseif coroutine.status(co) ~= "dead" then
				falha("UpdateAsync: Callbacks cannot yield")
			end
			if novo == nil then
				return nil
			end
			n:gravar(nome, chave, novo)
			r = n:loja(nome)[chave]
			return decodificar(r), infoChave(r)
		end)
	end,
	IncrementAsync = function(px, chave, d)
		return pedir(eu(px, "IncrementAsync"), "Set", chave, function(n, nome)
			local v = (decodificar(n:loja(nome)[chave]) or 0) + (d or 1)
			n:gravar(nome, chave, v)
			return v
		end)
	end,
	RemoveAsync = function(px, chave)
		return pedir(eu(px, "RemoveAsync"), "Set", chave, function(n, nome)
			local v = decodificar(n:loja(nome)[chave])
			n:loja(nome)[chave] = nil
			return v
		end)
	end,
}
Classes.metodos.GlobalDataStore = LOJA
Classes.metodos.OrderedDataStore = {
	GetSortedAsync = function(px, crescente, tamanho, minimo, maximo)
		local no = eu(px, "GetSortedAsync")
		if type(crescente) ~= "boolean" or type(tamanho) ~= "number" or tamanho < 1 or tamanho > 100 then
			falha("GetSortedAsync(ascending: boolean, pagesize: 1..100)")
		end
		return pedir(no, "GetSorted", "-", function(n, nome)
			local l = {}
			for k, r in n:loja(nome) do
				local v = decodificar(r)
				if (not minimo or v >= minimo) and (not maximo or v <= maximo) then
					table.insert(l, { key = k, value = v })
				end
			end
			table.sort(l, function(a, b)
				return if a.value == b.value then a.key < b.key elseif crescente then a.value < b.value else a.value > b.value
			end)
			local i = 1
			local M = {
				GetCurrentPage = function()
					return table.move(l, i, math.min(#l, i + tamanho - 1), 1, {})
				end,
				AdvanceToNextPageAsync = function()
					no.dom.relogio:wait(no.dom, 0.1)
					i += tamanho
				end,
			}
			return (objeto("Instance", function(_, k)
				if k == "IsFinished" then
					return i + tamanho > #l
				end
				return M[k] or falha(`{k} is not a valid member of DataStorePages`)
			end, nil, "DataStorePages"))
		end)
	end,
}
local function inteiroPositivo(f)
	return function(px, chave, valor, ...)
		if type(valor) == "number" and (valor % 1 ~= 0 or valor < 0) then
			falha("OrderedDataStore: value must be a non-negative integer")
		end
		return f(px, chave, valor, ...)
	end
end
Classes.metodos.OrderedDataStore.SetAsync = inteiroPositivo(LOJA.SetAsync)
Classes.metodos.OrderedDataStore.UpdateAsync = function(px, chave, f)
	return LOJA.UpdateAsync(px, chave, function(...)
		local v = f(...)
		if v ~= nil and (type(v) ~= "number" or v % 1 ~= 0 or v < 0) then
			error(`OrderedDataStore: value must be a non-negative integer, got {tostring(v)}`, 0)
		end
		return v
	end)
end
local function abrir(classe: string)
	return function(px, nome, escopo)
		local no = eu(px, "GetDataStore")
		local n = no.dom.nuvem
		if n.indisponivel then
			falha("You must publish this place to the web to access DataStore.")
		end
		Dom.exigirTexto(nome, 1, "GetDataStore")
		if nome == "" or #nome > 50 then
			falha("DataStore name must be 1 to 50 characters")
		end
		local x = no.dom:criar(classe, nome)
		x.loja = { nuvem = n, nome = nome .. (if escopo and escopo ~= "global" then "/" .. escopo else "") }
		return x.px
	end
end
Classes.metodos.DataStoreService = {
	GetDataStore = abrir("DataStore"),
	GetGlobalDataStore = function(px)
		return Classes.metodos.DataStoreService.GetDataStore(px, "__global")
	end,
	GetOrderedDataStore = abrir("OrderedDataStore"),
	GetRequestBudgetForRequestType = function()
		return 60
	end,
}
return Nuvem
