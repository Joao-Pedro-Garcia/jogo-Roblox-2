--!nocheck
-- Árvore de instâncias em Luau puro, validada pelo banco de reflexão (classes.luau).
-- Não usa a Instance do Lune em tempo de execução porque ela não emite sinais e dá erro ao ser lida
-- depois de Destroy(); o Roblox permite ler instância destruída. O Lune entra para ler o .rbxl e
-- para os tipos de dados (Vector3, CFrame, Enum...).
--
-- Nó: { c=classe, n=Name, p=pai, f=filhos, v=propriedades gravadas, a=atributos, t=tags, s=sinais,
--       sp=sinais de propriedade, sa=sinais de atributo, d=serviço que o contém, morto, px=proxy, dom }
local roblox = require("@lune/roblox")
local Classes = require("./classes")
local Dom = {}
Dom.__index = Dom
-- Uso de API que o simulador não conhece: relatado no fim da suíte mesmo se o jogo engolir com pcall.
Dom.naoSimulados = {} :: { [string]: string }
Dom.obsoletos = {} :: { [string]: string }

local infoClasse, converter = Classes.info, Classes.converter
local typeofN = typeof

local function noDe(v)
	if type(v) == "userdata" then
		local mt = getmetatable(v)
		if type(mt) == "table" then
			return mt.no
		end
	end
	return nil
end
local function tipoDe(v)
	if type(v) == "userdata" then
		local mt = getmetatable(v)
		return type(mt) == "table" and mt.tipo or typeofN(v)
	end
	return type(v)
end
Dom.noDe, Dom.tipoDe = noDe, tipoDe

-- Primeira linha da pilha que não é do simulador: é ela que interessa a quem lê o erro.
local function posicao(): string
	for n = 2, 60 do
		local s, l = debug.info(n, "sl")
		if not s then
			break
		elseif s ~= "[C]" and not string.find(s, "/motor/", 1, true) then
			return `{s}:{l}`
		end
	end
	return "?"
end
local function falha(msg: string)
	error(`{posicao()}: {msg}`, 0)
end
Dom.posicao, Dom.falha = posicao, falha

-- Userdata genérico com tipo próprio (RBXScriptSignal, Random, RaycastParams...).
local function objeto(tipo: string, indexar, escrever, texto)
	local px = newproxy(true)
	local mt = getmetatable(px)
	mt.tipo = tipo
	mt.__index = indexar
	mt.__newindex = escrever or function(_, k)
		falha(`{k} cannot be assigned to`)
	end
	mt.__tostring = function()
		return texto or tipo
	end
	return px, mt
end
Dom.objeto = objeto

---------------------------------------------------------------- sinais
local Sinal = {}
Sinal.__index = Sinal
Dom.Sinal = Sinal
local conexoes = setmetatable({}, { __mode = "k" }) -- conexão viva -> true (vazamento)

local function novoSinal(dom, nome, no)
	return setmetatable({ dom = dom, nome = nome, no = no, lista = {} }, Sinal)
end
Dom.novoSinal = novoSinal
local function cortar(con, explicito)
	if con.fim then
		return
	end
	con.fim = true
	con.cortada = explicito or false -- só o Disconnect explícito descarta chamada já adiada
	conexoes[con] = nil
	local i = table.find(con.sinal.lista, con)
	if i then
		table.remove(con.sinal.lista, i)
	end
end
function Sinal:conectar(f, uma)
	local fonte, linha = debug.info(f, "sl")
	local con = { f = f, sinal = self, uma = uma, fim = false, cortada = false, origem = `{fonte}:{linha}`, dom = self.dom }
	if self.no and self.no.morto then
		con.fim = true
		return con
	end
	table.insert(self.lista, con)
	conexoes[con] = true
	return con
end
function Sinal:disparar(...)
	local l = self.lista
	local n = #l
	if n == 0 then
		return
	end
	local dom = self.dom
	local r = dom.relogio
	if dom.adiado then
		for _, con in table.clone(l) do
			if con.uma then
				cortar(con)
			end
			table.insert(r.adiados, { con = con, dono = dom, n = select("#", ...), ... })
		end
		return
	end
	local copia = if n == 1 then l else table.clone(l)
	for i = n, 1, -1 do -- modo imediato: a última conexão roda primeiro
		local con = copia[i]
		if con and not con.fim then
			if con.uma then
				cortar(con)
			end
			r:spawn(dom, con.f, ...)
		end
	end
end
local function proxyConexao(con)
	return (objeto("RBXScriptConnection", function(_, k)
		if k == "Connected" then
			return not con.fim
		elseif k == "Disconnect" then
			return function()
				cortar(con, true)
			end
		end
		falha(`{k} is not a valid member of RBXScriptConnection`)
	end, nil, "Connection"))
end
local METODOS_SINAL = {}
local function sinalDoProxy(px)
	local mt = type(px) == "userdata" and getmetatable(px)
	if type(mt) ~= "table" or not mt.sinal then
		falha("Expected ':' not '.' calling member function of RBXScriptSignal")
	end
	return mt.sinal
end
local function exigirFuncao(f)
	if type(f) ~= "function" then
		falha("Attempt to connect failed: Passed value is not a function")
	end
	return f
end
function METODOS_SINAL.Connect(px, f)
	return proxyConexao(sinalDoProxy(px):conectar(exigirFuncao(f)))
end
METODOS_SINAL.ConnectParallel = METODOS_SINAL.Connect
function METODOS_SINAL.Once(px, f)
	return proxyConexao(sinalDoProxy(px):conectar(exigirFuncao(f), true))
end
function METODOS_SINAL.Wait(px)
	local s = sinalDoProxy(px)
	local co = coroutine.running()
	s:conectar(function(...)
		s.dom.relogio:retomar(s.dom, co, ...)
	end, true)
	return coroutine.yield()
end
local function indexarSinal(px, k)
	return METODOS_SINAL[k] or falha(`{k} is not a valid member of RBXScriptSignal`)
end
function Sinal:proxy()
	if not self.px then
		local px, mt = objeto("RBXScriptSignal", indexarSinal, nil, "Signal " .. self.nome)
		mt.sinal = self
		self.px = px
	end
	return self.px
end
function Dom.temConexao(no): boolean
	for _, grupo in { no.s or {}, no.sp or {}, no.sa or {} } do
		for _, s in grupo do
			if #s.lista > 0 then
				return true
			end
		end
	end
	return false
end
-- Conexões vivas de um DataModel agrupadas por origem.
function Dom:contarConexoes(): { [string]: number }
	local r = {}
	for con in conexoes do
		if con.dom == self then
			r[con.origem] = (r[con.origem] or 0) + 1
		end
	end
	return r
end

local function sinalDe(no, nome)
	local s = no.s
	if not s then
		s = {}
		no.s = s
	end
	local x = s[nome]
	if not x then
		x = novoSinal(no.dom, nome, no)
		s[nome] = x
		if (nome == "Touched" or nome == "TouchEnded") and no.dom.fis then
			no.dom.fis.ouvintes[no] = true
		end
	end
	return x
end
Dom.sinalDe = sinalDe
local function disparar(no, nome, ...)
	local s = no.s and no.s[nome]
	if s then
		s:disparar(...)
	end
end
Dom.disparar = disparar

---------------------------------------------------------------- propriedades
local function caminho(no): string
	if not no.p or no.p.c.nome == "DataModel" then
		return no.n
	end
	return caminho(no.p) .. "." .. no.n
end
Dom.caminho = caminho

-- NaN em propriedade ou atributo é sempre bug (contamina física e replicação): vira erro na hora.
local function temNaN(v): boolean
	if type(v) == "number" then
		return v ~= v
	elseif type(v) == "userdata" then
		local t = typeofN(v)
		if t == "Vector3" then
			return v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z
		elseif t == "CFrame" then
			local x, y, z, a, b, c = v:GetComponents()
			return x ~= x or y ~= y or z ~= z or a ~= a or b ~= b or c ~= c
		elseif t == "Vector2" then
			return v.X ~= v.X or v.Y ~= v.Y
		end
	end
	return false
end
Dom.temNaN = temNaN

-- Avisa quem ouve a propriedade e replica.
local function mudou(no, k, valor)
	local s = no.s and no.s.Changed
	if s then
		if no.c.eh.ValueBase then
			if k == "Value" then
				s:disparar(valor)
			end
		else
			s:disparar(k)
		end
	end
	local sp = no.sp and no.sp[k]
	if sp then
		sp:disparar()
	end
end
Dom.mudou = mudou
-- Grava valor já convertido. `mudo` = não replica (mudança local da física).
local function definir(no, k, valor, mudo)
	if no.v[k] == valor then
		return false
	end
	if valor == nil and no.v[k] == nil then
		return false
	end
	if no.v[k] == nil and no.c.padroes[k] == valor and valor ~= nil then
		return false
	end
	no.v[k] = valor
	local dom = no.dom
	if dom.replicar and no.d and not mudo then
		dom.replicar("prop", no, k, valor)
	end
	mudou(no, k, valor)
	return true
end
Dom.definir = definir
local function ler(no, k)
	local l = no.c.ler[k]
	if l then
		return l(no)
	end
	local v = no.v[k]
	if v ~= nil then
		return v
	end
	return no.c.padroes[k]
end
Dom.ler = ler

local function filhoPorNome(no, nome)
	for _, f in no.f do
		if f.n == nome then
			return f
		end
	end
	return nil
end
Dom.filhoPorNome = filhoPorNome

local function membroInvalido(no, k)
	local c = no.c
	if c.reais[k] then
		local id = `{c.nome}.{k}`
		Dom.naoSimulados[id] = posicao()
		falha(`[SIMULADOR] {id} existe no Roblox mas não é simulado`)
	end
	local p = c.props[k]
	if p then
		falha(`The current thread cannot access '{c.nome}.{k}' (lacking capability)`)
	end
	falha(`{k} is not a valid member of {c.nome} "{caminho(no)}"`)
end

local function indexar(px, k)
	local no = getmetatable(px).no
	local c = no.c
	local l = c.ler[k]
	if l then
		return l(no, px)
	end
	local v = no.v[k]
	if v ~= nil then
		return v
	end
	v = c.padroes[k]
	if v ~= nil then
		return v
	end
	v = c.metodos[k]
	if v then
		return v
	end
	if c.eventos[k] then
		return sinalDe(no, k):proxy()
	end
	local p = c.props[k]
	if p and p.le then
		return nil -- Ref ou Content sem valor
	end
	if type(k) == "string" then
		local f = filhoPorNome(no, k)
		if f then
			return f.px
		end
	end
	membroInvalido(no, k)
end
local function escrever(px, k, valor)
	local no = getmetatable(px).no
	local c = no.c
	local e = c.escrever[k]
	if e then
		e(no, valor, px)
		return
	end
	if c.funcoes[k] then
		no.v[k] = valor
		return
	end
	local p = c.props[k]
	if not p then
		if c.eventos[k] or c.metodos[k] then
			falha(`{k} is not a property of {c.nome} and cannot be assigned to`)
		end
		membroInvalido(no, k)
	elseif not p.escreve then
		if p.le then
			falha(`Unable to assign property {k}. Property is read only`)
		end
		membroInvalido(no, k)
	end
	if p.obsoleta then
		Dom.obsoletos[`{c.nome}.{k}`] = posicao()
	end
	local ok, r = converter(p, valor, tipoDe)
	if not ok then
		falha(`Unable to assign property {k}. {r}`)
	end
	if temNaN(r) then
		falha(`[SIMULADOR] NaN gravado em {c.nome}.{k} de {caminho(no)}`)
	elseif p.tipo == "Ref" and r and noDe(r).dom ~= no.dom then
		falha(`[SIMULADOR] {k} recebeu instância do outro lado da rede`)
	end
	definir(no, k, r)
end
local function textoDe(px)
	return getmetatable(px).no.n
end

---------------------------------------------------------------- criação e hierarquia
function Dom:criar(classe: string, nome: string?)
	local c = infoClasse(classe)
	if not c then
		error(`classe desconhecida: {classe}`)
	end
	local px = newproxy(true)
	local mt = getmetatable(px)
	self.proximo += 1
	local no = { c = c, n = nome or classe, v = {}, f = {}, dom = self, id = self.proximo, px = px }
	mt.no, mt.tipo, mt.__index, mt.__newindex, mt.__tostring = no, "Instance", indexar, escrever, textoDe
	self.vivos[no] = true
	return no
end

local function cadaDescendente(no, f)
	for _, x in no.f do
		f(x)
		cadaDescendente(x, f)
	end
end
Dom.cadaDescendente = cadaDescendente
local function algumOuve(no, nome): boolean
	while no do
		if no.s and no.s[nome] and #no.s[nome].lista > 0 then
			return true
		end
		no = no.p
	end
	return false
end
-- Marca a subárvore como dentro/fora de um serviço e avisa CollectionService e física.
local function trocarServico(no, servico)
	local velho = no.d
	no.d = servico
	local dom = no.dom
	if (velho == nil) ~= (servico == nil) and no.t then
		for tag in no.t do
			dom:tagMudou(no, tag, servico ~= nil)
		end
	end
	if dom.aoTrocarServico then
		dom.aoTrocarServico(no, velho, servico)
	end
	for _, f in table.clone(no.f) do
		if f.p == no then
			trocarServico(f, servico)
		end
	end
end
local function servicoDe(no)
	if not no then
		return nil
	end
	if no.p and no.p.c.nome == "DataModel" then
		return no
	end
	return no.d
end
local function acordarEsperas(no, filho)
	local e = no.esperas
	if not e then
		return
	end
	for i = #e, 1, -1 do
		local x = e[i]
		if not x.fim and x.nome == filho.n then
			x.fim = true
			table.remove(e, i)
			no.dom.relogio:defer(no.dom, x.co, filho.px)
		end
	end
end
local function mudarPai(no, novo)
	local velho = no.p
	if velho == novo then
		return
	end
	local dom = no.dom
	if velho then
		if algumOuve(velho, "DescendantRemoving") then
			local lista = { no }
			cadaDescendente(no, function(x)
				table.insert(lista, x)
			end)
			local a = velho
			while a do
				for _, x in lista do
					disparar(a, "DescendantRemoving", x.px)
				end
				a = a.p
			end
			if no.p ~= velho then
				return -- um tratador já mudou o pai de novo
			end
		end
		table.remove(velho.f, table.find(velho.f, no) :: number)
	end
	no.p = novo
	if novo then
		table.insert(novo.f, no)
	end
	local s = servicoDe(novo)
	local sVelho = no.d
	if s ~= sVelho then
		trocarServico(no, s)
	elseif dom.aoMoverDentro then
		dom.aoMoverDentro(no)
	end
	if dom.replicar and (sVelho or s) then
		dom.replicar("pai", no, velho, novo, sVelho)
	end
	if velho then
		disparar(velho, "ChildRemoved", no.px)
	end
	if no.p ~= novo then
		return
	end
	if novo then
		disparar(novo, "ChildAdded", no.px)
		acordarEsperas(novo, no)
		if algumOuve(novo, "DescendantAdded") then
			local lista = { no }
			cadaDescendente(no, function(x)
				table.insert(lista, x)
			end)
			local a = novo
			while a do
				for _, x in lista do
					disparar(a, "DescendantAdded", x.px)
				end
				a = a.p
			end
		end
	end
	mudou(no, "Parent")
	disparar(no, "AncestryChanged", no.px, novo and novo.px or nil)
	cadaDescendente(no, function(x)
		disparar(x, "AncestryChanged", no.px, novo and novo.px or nil)
	end)
end
Dom.mudarPai = mudarPai
local function ehDescendente(no, de): boolean
	local a = no.p
	while a do
		if a == de then
			return true
		end
		a = a.p
	end
	return false
end
Dom.ehDescendente = ehDescendente
local function atribuirPai(no, valor)
	local novo = nil
	if valor ~= nil then
		novo = noDe(valor)
		if not novo then
			falha(`Unable to assign property Parent. Instance expected, got {tipoDe(valor)}`)
		end
	end
	if no.morto then
		if novo then
			falha(`The Parent property of {no.n} is locked, current parent: NULL, new parent {novo.n}`)
		end
		return
	end
	if no.p and no.p.c.nome == "DataModel" then
		falha(`The Parent property of {no.n} is locked, current parent: {no.p.n}, new parent {novo and novo.n or "NULL"}`)
	end
	if novo then
		if novo == no then
			falha(`Attempt to set {caminho(no)} as its own parent`)
		elseif ehDescendente(novo, no) then
			falha(`Attempt to set parent of {caminho(no)} to {caminho(novo)} would result in circular reference`)
		elseif novo.dom ~= no.dom then
			falha("[SIMULADOR] instância de um lado da rede usada no outro")
		elseif novo.morto then
			-- O Roblox permite; na prática é quase sempre vazamento.
			no.dom:avisar(`[SIMULADOR] {no.n} colocada dentro de instância destruída ({novo.n})`)
		end
	end
	mudarPai(no, novo)
end
local function destruir(no)
	if no.morto or no.destruindo then
		return
	end
	no.destruindo = true
	disparar(no, "Destroying")
	mudarPai(no, nil)
	no.morto = true
	for _, f in table.clone(no.f) do
		destruir(f)
	end
	for _, grupo in { no.s or {}, no.sp or {}, no.sa or {} } do
		for _, s in grupo do
			for _, con in table.clone(s.lista) do
				cortar(con)
			end
		end
	end
	no.dom.vivos[no] = nil
end
Dom.destruir = destruir

local function clonarNo(no, mapa)
	if no.v.Archivable == false then
		return nil
	end
	local x = no.dom:criar(no.c.nome, no.n)
	x.v, x.fonte = table.clone(no.v), no.fonte
	x.a = no.a and table.clone(no.a)
	x.t = no.t and table.clone(no.t)
	mapa[no] = x
	for _, f in no.f do
		local y = clonarNo(f, mapa)
		if y then
			y.p = x
			table.insert(x.f, y)
		end
	end
	return x
end
-- Cópia da subárvore; referências internas (Part0, PrimaryPart...) apontam para a cópia.
function Dom.clonar(no)
	local mapa = {}
	local x = clonarNo(no, mapa)
	for _, y in mapa do
		for k, v in y.v do
			local alvo = noDe(v)
			if alvo and mapa[alvo] then
				y.v[k] = mapa[alvo].px
			end
		end
		if no.dom.aoClonar then
			no.dom.aoClonar(y)
		end
	end
	return x
end

---------------------------------------------------------------- tags
function Dom:tagMudou(no, tag, entrou)
	local g = self.marcas[tag]
	if not g then
		g = { nos = {}, entrou = novoSinal(self, "InstanceAdded:" .. tag), saiu = novoSinal(self, "InstanceRemoved:" .. tag) }
		self.marcas[tag] = g
	end
	if entrou and not g.nos[no] then
		g.nos[no] = true
		g.entrou:disparar(no.px)
	elseif not entrou and g.nos[no] then
		g.nos[no] = nil
		g.saiu:disparar(no.px)
	end
end
function Dom:marcados(tag)
	local r = {}
	for no in self.marcas[tag] and self.marcas[tag].nos or {} do
		table.insert(r, no)
	end
	table.sort(r, function(a, b)
		return a.id < b.id
	end)
	return r
end
function Dom.marcar(no, tag, ligada)
	no.t = no.t or {}
	if (no.t[tag] or false) == ligada then
		return
	end
	no.t[tag] = ligada or nil
	if no.d then
		no.dom:tagMudou(no, tag, ligada)
		if no.dom.replicar then
			no.dom.replicar("tag", no, tag, ligada)
		end
	end
end

---------------------------------------------------------------- atributos
local TIPOS_ATRIBUTO = {}
for t in string.gmatch("string boolean number UDim UDim2 BrickColor Color3 Vector2 Vector3 CFrame NumberSequence ColorSequence NumberRange Rect Font EnumItem", "%S+") do
	TIPOS_ATRIBUTO[t] = true
end
function Dom.definirAtributo(no, nome, valor)
	local a = no.a
	if (a and a[nome]) == valor then
		return
	end
	if not a then
		a = {}
		no.a = a
	end
	a[nome] = valor
	local dom = no.dom
	if dom.replicar and no.d then
		dom.replicar("attr", no, nome, valor)
	end
	disparar(no, "AttributeChanged", nome)
	local s = no.sa and no.sa[nome]
	if s then
		s:disparar()
	end
end

---------------------------------------------------------------- Object e Instance
Classes.ler.Object = {
	ClassName = function(no)
		return no.c.nome
	end,
}
Classes.ler.Instance = {
	Name = function(no)
		return no.n
	end,
	Parent = function(no)
		return no.p and no.p.px or nil
	end,
}
Classes.escrever.Instance = {
	Parent = atribuirPai,
	Name = function(no, valor)
		if type(valor) == "number" then
			valor = tostring(valor)
		elseif type(valor) ~= "string" then
			falha(`Unable to assign property Name. string expected, got {tipoDe(valor)}`)
		end
		if no.n ~= valor then
			no.n = valor
			if no.dom.replicar and no.d then
				no.dom.replicar("nome", no, valor)
			end
			mudou(no, "Name")
			if no.p then
				acordarEsperas(no.p, no)
			end
		end
	end,
}
local function eu(px, metodo: string)
	return noDe(px) or falha(`Expected ':' not '.' calling member function {metodo}`)
end
Dom.eu = eu
local function exigirTexto(v, n: number, metodo: string)
	if type(v) ~= "string" then
		falha(if v == nil then `Argument {n} missing or nil` else `invalid argument #{n} to '{metodo}' (string expected, got {tipoDe(v)})`)
	end
	return v
end
Dom.exigirTexto = exigirTexto
local function ehClasse(no, classe)
	return no.c.eh[classe] == true
end
local function proxies(lista)
	local r = table.create(#lista)
	for i, no in lista do
		r[i] = no.px
	end
	return r
end
Dom.proxies = proxies
local function procurar(no, teste, rec)
	for _, f in no.f do
		if teste(f) then
			return f
		end
	end
	if rec then
		for _, f in no.f do
			local x = procurar(f, teste, true)
			if x then
				return x
			end
		end
	end
	return nil
end
local function subir(no, teste)
	local a = no.p
	while a do
		if teste(a) then
			return a.px
		end
		a = a.p
	end
	return nil
end
local I = {}
Classes.metodos.Object = {
	IsA = function(px, classe)
		return ehClasse(eu(px, "IsA"), exigirTexto(classe, 1, "IsA"))
	end,
	GetPropertyChangedSignal = function(px, prop)
		local no = eu(px, "GetPropertyChangedSignal")
		local p = no.c.props[exigirTexto(prop, 1, "GetPropertyChangedSignal")]
		if not p or not p.le then
			falha(`{prop} is not a valid property name.`)
		end
		no.sp = no.sp or {}
		if not no.sp[prop] then
			no.sp[prop] = novoSinal(no.dom, "Changed:" .. prop, no)
		end
		return no.sp[prop]:proxy()
	end,
}
Classes.metodos.Instance = I
function I.FindFirstChild(px, nome, rec)
	local no = eu(px, "FindFirstChild")
	exigirTexto(nome, 1, "FindFirstChild")
	local x = if rec
		then procurar(no, function(f)
			return f.n == nome
		end, true)
		else filhoPorNome(no, nome)
	return x and x.px or nil
end
function I.FindFirstChildOfClass(px, classe)
	exigirTexto(classe, 1, "FindFirstChildOfClass")
	local x = procurar(eu(px, "FindFirstChildOfClass"), function(f)
		return f.c.nome == classe
	end)
	return x and x.px or nil
end
function I.FindFirstChildWhichIsA(px, classe, rec)
	exigirTexto(classe, 1, "FindFirstChildWhichIsA")
	if not infoClasse(classe) then
		falha(`[SIMULADOR] classe inexistente em FindFirstChildWhichIsA: {classe}`)
	end
	local x = procurar(eu(px, "FindFirstChildWhichIsA"), function(f)
		return ehClasse(f, classe)
	end, rec)
	return x and x.px or nil
end
function I.FindFirstAncestor(px, nome)
	return subir(eu(px, "FindFirstAncestor"), function(a)
		return a.n == nome
	end)
end
function I.FindFirstAncestorOfClass(px, classe)
	return subir(eu(px, "FindFirstAncestorOfClass"), function(a)
		return a.c.nome == classe
	end)
end
function I.FindFirstAncestorWhichIsA(px, classe)
	return subir(eu(px, "FindFirstAncestorWhichIsA"), function(a)
		return ehClasse(a, classe)
	end)
end
function I.WaitForChild(px, nome, limite)
	local no = eu(px, "WaitForChild")
	exigirTexto(nome, 1, "WaitForChild")
	local x = filhoPorNome(no, nome)
	if x then
		return x.px
	end
	local dom = no.dom
	local espera = { nome = nome, co = coroutine.running(), fim = false }
	no.esperas = no.esperas or {}
	table.insert(no.esperas, espera)
	local onde = posicao()
	dom.relogio:delay(dom, limite or 5, function()
		if espera.fim then
			return
		elseif limite then
			espera.fim = true
			table.remove(no.esperas, table.find(no.esperas, espera) :: number)
			dom.relogio:retomar(dom, espera.co, nil)
		else
			dom:avisar(`Infinite yield possible on '{caminho(no)}:WaitForChild("{nome}")' ({onde})`)
		end
	end)
	return coroutine.yield()
end
function I.GetChildren(px)
	return proxies(eu(px, "GetChildren").f)
end
function I.GetDescendants(px)
	local r = {}
	cadaDescendente(eu(px, "GetDescendants"), function(x)
		table.insert(r, x.px)
	end)
	return r
end
function I.GetFullName(px)
	return caminho(eu(px, "GetFullName"))
end
function I.IsDescendantOf(px, alvo)
	local a = noDe(alvo)
	return if a then ehDescendente(eu(px, "IsDescendantOf"), a) else eu(px, "IsDescendantOf").p == nil
end
function I.IsAncestorOf(px, alvo)
	return ehDescendente(noDe(alvo) or falha("Argument 1 missing or nil"), eu(px, "IsAncestorOf"))
end
function I.Clone(px)
	local x = Dom.clonar(eu(px, "Clone"))
	return x and x.px or nil
end
function I.Destroy(px)
	local no = eu(px, "Destroy")
	if no.p and no.p.c.nome == "DataModel" then
		falha(`The Parent property of {no.n} is locked, current parent: {no.p.n}, new parent NULL`)
	end
	destruir(no)
end
function I.ClearAllChildren(px)
	for _, f in table.clone(eu(px, "ClearAllChildren").f) do
		destruir(f)
	end
end
function I.GetAttribute(px, nome)
	local a = eu(px, "GetAttribute").a
	exigirTexto(nome, 1, "GetAttribute")
	return if a then a[nome] else nil
end
function I.GetAttributes(px)
	local a = eu(px, "GetAttributes").a
	return if a then table.clone(a) else {}
end
function I.SetAttribute(px, nome, valor)
	local no = eu(px, "SetAttribute")
	exigirTexto(nome, 1, "SetAttribute")
	if string.find(nome, "[^%w_%.%-/]") or #nome > 100 or nome == "" or string.sub(string.upper(nome), 1, 3) == "RBX" then
		falha(`Invalid attribute name '{nome}'`)
	end
	if valor ~= nil and not TIPOS_ATRIBUTO[tipoDe(valor)] then
		falha(`{tipoDe(valor)} is not a supported attribute type`)
	elseif temNaN(valor) then
		falha(`[SIMULADOR] NaN gravado no atributo {nome} de {caminho(no)}`)
	end
	Dom.definirAtributo(no, nome, valor)
end
function I.GetAttributeChangedSignal(px, nome)
	local no = eu(px, "GetAttributeChangedSignal")
	exigirTexto(nome, 1, "GetAttributeChangedSignal")
	no.sa = no.sa or {}
	if not no.sa[nome] then
		no.sa[nome] = novoSinal(no.dom, "Attribute:" .. nome, no)
	end
	return no.sa[nome]:proxy()
end
function I.AddTag(px, tag)
	Dom.marcar(eu(px, "AddTag"), exigirTexto(tag, 1, "AddTag"), true)
end
function I.RemoveTag(px, tag)
	Dom.marcar(eu(px, "RemoveTag"), exigirTexto(tag, 1, "RemoveTag"), false)
end
function I.HasTag(px, tag)
	local t = eu(px, "HasTag").t
	return t ~= nil and t[tag] == true
end
function I.GetTags(px)
	local r = {}
	for tag in eu(px, "GetTags").t or {} do
		table.insert(r, tag)
	end
	table.sort(r)
	return r
end
function I.GetDebugId(px)
	return tostring(eu(px, "GetDebugId").id)
end

---------------------------------------------------------------- DataModel
-- opc: { nome, servidor: boolean, adiado: boolean, avisar: function(texto) }
function Dom.novo(relogio, opc)
	local self = setmetatable({
		relogio = relogio, nome = opc.nome, servidor = opc.servidor, adiado = opc.adiado or false,
		aoAviso = opc.avisar, proximo = 0, marcas = {}, servicos = {}, vivos = setmetatable({}, { __mode = "k" }),
		replicar = nil, aoTrocarServico = nil, aoMoverDentro = nil, aoClonar = nil, aoCriarServico = nil,
	}, Dom)
	self.jogo = self:criar("DataModel", "Game")
	self.ws = self:servico("Workspace")
	return self
end
function Dom:avisar(texto: string)
	self.aoAviso(self, texto)
end
function Dom:servico(classe: string)
	local s = self.servicos[classe]
	if s then
		return s
	end
	local c = infoClasse(classe)
	if not c or not (c.servico or classe == "Workspace") then
		return nil
	end
	s = self:criar(classe, classe)
	s.d = s
	s.p = self.jogo
	table.insert(self.jogo.f, s)
	self.servicos[classe] = s
	if self.aoCriarServico then
		self.aoCriarServico(s)
	end
	return s
end
Classes.metodos.ServiceProvider = {
	GetService = function(px, classe)
		local s = eu(px, "GetService").dom:servico(exigirTexto(classe, 1, "GetService"))
		return s and s.px or falha(`'{classe}' is not a valid Service name`)
	end,
	FindService = function(px, classe)
		local s = eu(px, "FindService").dom:servico(classe)
		return s and s.px or nil
	end,
}

---------------------------------------------------------------- carregar do .rbxl
-- Um "molde" é a árvore do arquivo em tabelas: lê do Lune uma vez, instancia em quantos mundos quiser.
local lidas = {}
local function propriedadesSalvas(classe)
	local l = lidas[classe]
	if not l then
		l = {}
		local c = infoClasse(classe)
		local padrao = Classes.db:GetClass(classe).DefaultProperties
		for k, p in c.props do
			if p.escreve and not p.obsoleta and (padrao[k] ~= nil or p.tipo == "Ref") and k ~= "Parent" then
				table.insert(l, { k, p.tipo == "Ref", padrao[k] })
			end
		end
		lidas[classe] = l
	end
	return l
end
function Dom.moldar(inst, refs)
	local classe = inst.ClassName
	local m = { classe = classe, nome = inst.Name, v = {}, f = {} }
	refs.moldes[inst] = m
	for _, p in propriedadesSalvas(classe) do
		local ok, v = pcall(function()
			return inst[p[1]]
		end)
		if ok and v ~= nil and v ~= p[3] then
			if p[2] then
				table.insert(refs.pendentes, { m, p[1], v })
			else
				m.v[p[1]] = v
			end
		end
	end
	if infoClasse(classe).eh.LuaSourceContainer then
		m.fonte = inst.Source
	elseif infoClasse(classe).eh.Model then
		local ok, v = pcall(function()
			return inst.WorldPivotData
		end)
		if ok and typeofN(v) == "CFrame" then
			m.v.WorldPivot = v
		end
	end
	local a = inst:GetAttributes()
	if next(a) ~= nil then
		m.a = a
	end
	local t = inst:GetTags()
	if #t > 0 then
		m.t = {}
		for _, tag in t do
			m.t[tag] = true
		end
	end
	for _, f in inst:GetChildren() do
		table.insert(m.f, Dom.moldar(f, refs))
	end
	return m
end
function Dom.lerLugar(bytes: string)
	local refs = { moldes = {}, pendentes = {} }
	local raiz = Dom.moldar(roblox.deserializePlace(bytes), refs)
	for _, r in refs.pendentes do
		r[1].refs = r[1].refs or {}
		r[1].refs[r[2]] = refs.moldes[r[3]]
	end
	return raiz
end
-- Instancia um molde como filho de `pai`. Serviços do molde casam com os do DataModel.
function Dom:instanciar(molde, pai, mapa)
	mapa = mapa or {}
	local raiz = pai == nil
	local function criar(m, noPai)
		local no
		if noPai == self.jogo then
			no = self:servico(m.classe)
			if not no then
				return
			end
			for k, v in m.v do
				no.v[k] = v
			end
		else
			no = self:criar(m.classe, m.nome)
			no.v = table.clone(m.v)
		end
		no.a = m.a and table.clone(m.a)
		no.fonte = m.fonte
		mapa[m] = no
		for _, f in m.f do
			local x = criar(f, no)
			if x and not x.p then
				x.p = no
				table.insert(no.f, x)
			end
		end
		no.t = m.t and table.clone(m.t)
		return no
	end
	local topo = raiz and self.jogo or nil
	local r
	if raiz then
		for _, f in molde.f do
			criar(f, topo)
		end
	else
		r = criar(molde, pai)
	end
	for m, no in mapa do
		for k, alvo in m.refs or {} do
			no.v[k] = mapa[alvo] and mapa[alvo].px or nil
		end
	end
	if raiz then
		for _, s in table.clone(self.jogo.f) do
			for _, f in s.f do
				trocarServico(f, s)
			end
		end
	else
		mudarPai(r, pai)
	end
	return r, mapa
end
return Dom
