--!nocheck
-- Ambiente de execução dos scripts do jogo. Uma VM por lado da rede: cada uma tem o próprio cache de
-- require, _G, relógio de os.clock e geradores aleatórios, todos virtuais e determinísticos.
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local Classes = require("./classes")
local Dom = require("./dom")
local Relogio = require("./relogio")
local noDe, tipoDe, falha, objeto = Dom.noDe, Dom.tipoDe, Dom.falha, Dom.objeto
local Enum = roblox.Enum
local VM = {}
VM.__index = VM

---------------------------------------------------------------- aleatório: xoshiro128**
local band, bxor, lshift, rshift, lrotate = bit32.band, bit32.bxor, bit32.lshift, bit32.rshift, bit32.lrotate
local function gerador(semente: number)
	local x = band(math.floor(semente), 0xffffffff)
	local s = {}
	for i = 1, 4 do -- espalha a semente (xorshift com constantes ímpares)
		x = bxor(x, lshift(x, 13))
		x = bxor(x, rshift(x, 17))
		x = bxor(x, lshift(x, 5))
		x = (x + 0x9e3779b9) % 4294967296
		s[i] = x
	end
	return function(): number -- [0, 1)
		local r = (lrotate((s[2] * 5) % 4294967296, 7) * 9) % 4294967296
		local t = lshift(s[2], 9)
		s[3] = bxor(s[3], s[1])
		s[4] = bxor(s[4], s[2])
		s[2] = bxor(s[2], s[3])
		s[1] = bxor(s[1], s[4])
		s[3] = bxor(s[3], t)
		s[4] = lrotate(s[4], 11)
		return r / 4294967296
	end, s
end
VM.gerador = gerador
local function inteiro(v, n)
	if type(v) ~= "number" or v ~= v or math.abs(v) == math.huge then
		falha(`invalid argument #{n} to 'NextInteger' (number expected, got {tipoDe(v)})`)
	end
	return if v >= 0 then math.floor(v) else math.ceil(v)
end
local function novoRandom(semente)
	local prox, estado = gerador(semente)
	local M = {}
	function M.NextNumber(_, a, b)
		return if a == nil then prox() else a + prox() * (b - a)
	end
	function M.NextInteger(_, a, b)
		a, b = inteiro(a, 1), inteiro(b, 2)
		if a > b then
			falha("invalid argument #2 to 'NextInteger' (interval is empty)")
		end
		return a + math.floor(prox() * (b - a + 1))
	end
	function M.NextUnitVector()
		local z, t = prox() * 2 - 1, prox() * 2 * math.pi
		local r = math.sqrt(1 - z * z)
		return roblox.Vector3.new(r * math.cos(t), r * math.sin(t), z)
	end
	function M.Shuffle(_, t)
		for i = #t, 2, -1 do
			local j = 1 + math.floor(prox() * i)
			t[i], t[j] = t[j], t[i]
		end
	end
	function M.Clone()
		local r, e = novoRandom(0)
		table.move(estado, 1, 4, 1, e)
		return r
	end
	return objeto("Random", function(_, k)
		return M[k] or falha(`{k} is not a valid member of Random`)
	end), estado
end

---------------------------------------------------------------- tipos que o Lune não traz
local function registro(tipo: string, campos, metodos)
	return (objeto(tipo, function(_, k)
		local v = campos[k]
		if v == nil then
			v = metodos and metodos[k]
		end
		if v == nil then
			falha(`{k} is not a valid member of {tipo}`)
		end
		return v
	end))
end
local function enumDe(v, enum: string, padrao, n: number, quem: string)
	if v == nil then
		return padrao
	elseif tipoDe(v) ~= "EnumItem" or v.EnumType ~= Enum[enum] then
		falha(`invalid argument #{n} to '{quem}' (Enum.{enum} expected, got {tostring(v)})`)
	end
	return v
end
local function numero(v, padrao, n: number, quem: string)
	if v == nil then
		return padrao
	elseif type(v) ~= "number" then
		falha(`invalid argument #{n} to '{quem}' (number expected, got {tipoDe(v)})`)
	end
	return v
end
local TweenInfo = {
	new = function(t, estilo, dir, rep, volta, atraso)
		return registro("TweenInfo", {
			Time = numero(t, 1, 1, "TweenInfo.new"), EasingStyle = enumDe(estilo, "EasingStyle", Enum.EasingStyle.Quad, 2, "TweenInfo.new"),
			EasingDirection = enumDe(dir, "EasingDirection", Enum.EasingDirection.Out, 3, "TweenInfo.new"),
			RepeatCount = numero(rep, 0, 4, "TweenInfo.new"), Reverses = volta or false, DelayTime = numero(atraso, 0, 6, "TweenInfo.new"),
		})
	end,
}
local function parametros(tipo: string, padroes)
	return {
		new = function()
			local d = table.clone(padroes)
			d.FilterDescendantsInstances = {}
			local function lista(v)
				if tipoDe(v) == "Instance" then
					return { v }
				elseif type(v) ~= "table" then
					falha(`{tipo}.FilterDescendantsInstances: array of Instances expected, got {tipoDe(v)}`)
				end
				for i, x in v do
					if tipoDe(x) ~= "Instance" then
						falha(`{tipo}.FilterDescendantsInstances[{i}]: Instance expected, got {tipoDe(x)}`)
					end
				end
				return table.clone(v)
			end
			local px, mt = objeto(tipo, function(_, k)
				if k == "AddToFilter" then
					return function(_, v)
						for _, x in lista(v) do
							table.insert(d.FilterDescendantsInstances, x)
						end
					end
				end
				if padroes[k] == nil and k ~= "FilterDescendantsInstances" then
					falha(`{k} is not a valid member of {tipo}`)
				end
				return if k == "FilterDescendantsInstances" then table.clone(d[k]) else d[k]
			end, function(_, k, v)
				if k == "FilterDescendantsInstances" then
					d[k] = lista(v)
					return
				elseif padroes[k] == nil then
					falha(`{k} is not a valid member of {tipo}`)
				elseif k == "FilterType" then
					v = enumDe(v, "RaycastFilterType", nil, 1, tipo)
				elseif type(v) ~= type(padroes[k]) then
					falha(`{tipo}.{k}: {type(padroes[k])} expected, got {tipoDe(v)}`)
				end
				d[k] = v
			end)
			mt.dados = d
			return px
		end,
	}
end
local RaycastParams = parametros("RaycastParams", { FilterType = Enum.RaycastFilterType.Exclude, IgnoreWater = false, CollisionGroup = "Default", RespectCanCollide = false, BruteForceAllSlow = false })
local OverlapParams = parametros("OverlapParams", { FilterType = Enum.RaycastFilterType.Exclude, MaxParts = 0, CollisionGroup = "Default", RespectCanCollide = false, BruteForceAllSlow = false, Tolerance = 0 })
local function dataHora(ms)
	local s = ms // 1000
	return registro("DateTime", { UnixTimestamp = s, UnixTimestampMillis = ms }, {
		ToIsoDate = function()
			return os.date("!%Y-%m-%dT%H:%M:%SZ", s)
		end,
		ToUniversalTime = function()
			local d = os.date("!*t", s)
			return { Year = d.year, Month = d.month, Day = d.day, Hour = d.hour, Minute = d.min, Second = d.sec, Millisecond = ms % 1000 }
		end,
	})
end

---------------------------------------------------------------- VM
local bytecode: { [string]: string } = {}
-- opc: { dom, semente, relogioBase, aoImprimir }
function VM.nova(relogio, dom, opc)
	local vm = setmetatable({ relogio = relogio, dom = dom, modulos = {}, impressos = {} }, VM)
	local r = relogio
	local base = opc.relogioBase or 0
	local entropia = gerador(opc.semente or 1)
	local prox = gerador((opc.semente or 1) + 77)
	local function agora()
		return r.agora
	end
	local function juntar(...)
		local t = table.pack(...)
		for i = 1, t.n do
			t[i] = tostring(Relogio.texto(t[i]))
		end
		return table.concat(t, " ")
	end
	local mat = table.clone(math)
	mat.random = function(a, b)
		if a == nil then
			return prox()
		end
		if b == nil then
			a, b = 1, a
		end
		a, b = math.floor(a), math.floor(b)
		if a > b then
			falha("invalid argument #2 to 'random' (interval is empty)")
		end
		return a + math.floor(prox() * (b - a + 1))
	end
	mat.randomseed = function(s)
		prox = gerador(s)
	end
	local function limpo(ok, ...)
		if ok then
			return true, ...
		end
		return false, Relogio.texto((...))
	end
	local co = table.clone(coroutine)
	co.resume = function(th, ...)
		return limpo(coroutine.resume(th, ...))
	end
	co.wrap = function(f)
		local th = coroutine.create(f)
		local function passar(ok, ...)
			if not ok then
				error(Relogio.texto((...)), 0)
			end
			return ...
		end
		return function(...)
			return passar(coroutine.resume(th, ...))
		end
	end
	local function alvoDeTask(f, nome)
		if type(f) ~= "function" and type(f) ~= "thread" then
			falha(`invalid argument #1 to '{nome}' (function or thread expected, got {tipoDe(f)})`)
		end
		return f
	end
	local function velha(nome, troca)
		return function()
			falha(`[SIMULADOR] {nome}() é API antiga, proibida no projeto; use {troca}`)
		end
	end
	vm.env = {
		assert = assert, error = error, getmetatable = function(v)
			return if tipoDe(v) == "Instance" then "The metatable is locked" else getmetatable(v)
		end,
		ipairs = ipairs, pairs = pairs, next = next, newproxy = newproxy, rawequal = rawequal, rawget = rawget, rawlen = rawlen,
		rawset = rawset, select = select, setmetatable = setmetatable, tonumber = tonumber, tostring = tostring, type = type,
		unpack = table.unpack, typeof = tipoDe, string = string, table = table, utf8 = utf8, bit32 = bit32, buffer = buffer,
		coroutine = co, math = mat, debug = debug, _VERSION = "Luau", _G = {}, shared = {},
		pcall = function(f, ...)
			return limpo(pcall(f, ...))
		end,
		xpcall = function(f, h, ...)
			return xpcall(f, function(e)
				return h(Relogio.texto(e))
			end, ...)
		end,
		print = function(...)
			table.insert(vm.impressos, juntar(...))
		end,
		warn = function(...)
			dom:avisar(juntar(...))
		end,
		tick = function()
			return Relogio.EPOCA + base + r.agora
		end,
		time = agora, elapsedTime = agora,
		os = {
			clock = function()
				return base + r.agora
			end,
			time = function(t)
				return if t then os.time(t) else Relogio.EPOCA + math.floor(r.agora)
			end,
			date = function(f, t)
				return os.date(f, t or Relogio.EPOCA + math.floor(r.agora))
			end,
			difftime = os.difftime,
		},
		wait = velha("wait", "task.wait"), spawn = velha("spawn", "task.spawn"), delay = velha("delay", "task.delay"),
		task = {
			spawn = function(f, ...)
				return r:spawn(dom, alvoDeTask(f, "spawn"), ...)
			end,
			defer = function(f, ...)
				return r:defer(dom, alvoDeTask(f, "defer"), ...)
			end,
			delay = function(t, f, ...)
				return r:delay(dom, numero(t, 0, 1, "delay"), alvoDeTask(f, "delay"), ...)
			end,
			wait = function(t)
				return r:wait(dom, numero(t, 0, 1, "wait"))
			end,
			cancel = function(th)
				if type(th) ~= "thread" then
					falha(`invalid argument #1 to 'cancel' (thread expected, got {tipoDe(th)})`)
				end
				r:cancel(th)
			end,
			synchronize = function() end, desynchronize = function() end,
		},
		game = dom.jogo.px, workspace = dom.ws.px, Enum = Enum, TweenInfo = TweenInfo, RaycastParams = RaycastParams, OverlapParams = OverlapParams,
		Random = {
			new = function(s)
				if s ~= nil and type(s) ~= "number" then
					falha(`invalid argument #1 to 'new' (number expected, got {tipoDe(s)})`)
				end
				return (novoRandom(s or entropia() * 4294967296))
			end,
		},
		DateTime = {
			now = function()
				return dataHora(math.floor((Relogio.EPOCA + r.agora) * 1000))
			end,
			fromUnixTimestamp = function(s)
				return dataHora(s * 1000)
			end,
			fromUnixTimestampMillis = dataHora,
		},
		Instance = {
			new = function(classe, pai)
				Dom.exigirTexto(classe, 1, "new")
				local c = Classes.info(classe)
				if not c or not c.criavel or c.servico then
					falha(`Unable to create an Instance of type "{classe}"`)
				end
				local no = dom:criar(classe)
				no.origem = Dom.posicao()
				if pai ~= nil then
					no.px.Parent = pai
				end
				return no.px
			end,
			fromExisting = function(px)
				local no = noDe(px)
				local x = dom:criar(no.c.nome, no.n)
				x.v, x.a, x.t = table.clone(no.v), no.a and table.clone(no.a), no.t and table.clone(no.t)
				return x.px
			end,
		},
	}
	for _, t in { "Axes", "BrickColor", "CFrame", "Color3", "ColorSequence", "ColorSequenceKeypoint", "Content", "Faces", "Font", "NumberRange", "NumberSequence", "NumberSequenceKeypoint", "PhysicalProperties", "Ray", "Rect", "Region3", "UDim", "UDim2", "Vector2", "Vector2int16", "Vector3", "Vector3int16" } do
		vm.env[t] = roblox[t]
	end
	vm.env.require = function(alvo)
		return vm:requerer(alvo)
	end
	dom.vm = vm
	return vm
end
local montando = false -- luau.load copia o ambiente chave a chave já com a metatabela
local ESTRITO = {
	__index = function(_, k)
		falha(`[SIMULADOR] variável global inexistente: {tostring(k)}`)
	end,
	__newindex = function(t, k, v)
		if not montando then
			falha(`[SIMULADOR] atribuição a variável global: {tostring(k)} (faltou local?)`)
		end
		rawset(t, k, v)
	end,
}
-- Arquivo-fonte de um script, para que os erros apontem para src/.
function VM.arquivo(no): string
	local c = Dom.caminho(no)
	for _, m in { { "ReplicatedStorage.Shared", "src/shared" }, { "ServerScriptService.Server", "src/server" }, { "StarterPlayer.StarterPlayerScripts.Client", "src/client" }, { "PlayerScripts.Client", "src/client" } } do
		local i, f = string.find(c, m[1], 1, true)
		if i then
			local sufixo = if no.c.nome == "Script" then ".server.luau" elseif no.c.nome == "LocalScript" then ".client.luau" else ".luau"
			return m[2] .. string.gsub(string.sub(c, f + 1), "%.", "/") .. sufixo
		end
	end
	return c
end
function VM:carregar(no)
	local fonte = no.fonte or ""
	local arq = VM.arquivo(no)
	local codigo = bytecode[fonte]
	if not codigo then
		local ok, e = pcall(luau.compile, fonte, { optimizationLevel = 1, debugLevel = 1 })
		if not ok then
			error(`{arq}: {Relogio.texto(e)}`, 0)
		end
		codigo = e
		bytecode[fonte] = codigo
	end
	local env = table.clone(self.env)
	env.script = no.px
	montando = true
	local f = luau.load(codigo, { debugName = "=" .. arq, environment = setmetatable(env, ESTRITO), injectGlobals = false })
	montando = false
	return f
end
function VM:requerer(alvo)
	local no = noDe(alvo)
	if not no or no.c.nome ~= "ModuleScript" then
		falha("Attempted to call require with invalid argument(s).")
	elseif no.dom ~= self.dom then
		falha("[SIMULADOR] require de módulo do outro lado da rede")
	end
	local m = self.modulos[no]
	if m and m.carregando then
		if m.co == coroutine.running() then
			falha(`Requested module was required recursively: {VM.arquivo(no)}`)
		end
		while m.carregando do
			self.relogio:wait(self.dom, 0)
		end
	end
	if not m then
		m = { carregando = true, co = coroutine.running() }
		self.modulos[no] = m
		local r
		local ok = xpcall(function()
			r = table.pack(self:carregar(no)())
			if r.n ~= 1 then
				error(`{VM.arquivo(no)}: Module code did not return exactly one value`, 0)
			end
		end, function(e)
			self.relogio:relatar(self.dom, e, debug.traceback("", 2))
		end)
		m.carregando = false
		m.ok, m.valor = ok, ok and r[1]
	end
	if not m.ok then
		error(`{Dom.posicao()}: Requested module experienced an error while loading ({VM.arquivo(no)})`, 0)
	end
	return m.valor
end
-- Roda um Script/LocalScript em thread própria.
function VM:rodar(no)
	return self.relogio:spawn(self.dom, function()
		self:carregar(no)()
	end)
end
return VM
