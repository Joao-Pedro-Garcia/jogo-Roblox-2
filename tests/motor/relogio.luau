--!nocheck
-- Relógio virtual e agendador de corrotinas com a semântica da biblioteca `task`.
-- Nada aqui usa tempo real: minutos simulados custam só o trabalho feito neles.
local Relogio = {}
Relogio.__index = Relogio
Relogio.EPOCA = 1790000000 -- os.time() e GetServerTimeNow() no instante zero (set/2026)

-- Erros vindos do lado nativo do Lune chegam como userdata "error": viram texto limpo, como no Roblox.
function Relogio.texto(e: any): any
	if type(e) == "userdata" and typeof(e) == "error" then
		local s = tostring(e)
		local corte = string.find(s, "\nstack traceback:", 1, true)
		s = if corte then string.sub(s, 1, corte - 1) else s
		return (string.gsub(s, "^runtime error: ", ""))
	end
	return e
end
local texto = Relogio.texto

function Relogio.novo(dt: number?)
	return setmetatable({
		agora = 0, dt = dt or 1 / 60, quadro = 0, seq = 0,
		tempos = {}, ordens = {}, itens = {}, -- heap de temporizadores
		adiados = {}, primeiro = 1,
		mundos = {}, -- cada um com quadro(dt)
		vivas = setmetatable({}, { __mode = "k" }), -- corrotina -> { dono, origem }
		aoErro = nil, -- function(dono, mensagem, traceback)
	}, Relogio)
end

local function antes(r, a, b)
	local ta, tb = r.tempos[a], r.tempos[b]
	return ta < tb or (ta == tb and r.ordens[a] < r.ordens[b])
end
local function trocar(r, a, b)
	r.tempos[a], r.tempos[b] = r.tempos[b], r.tempos[a]
	r.ordens[a], r.ordens[b] = r.ordens[b], r.ordens[a]
	r.itens[a], r.itens[b] = r.itens[b], r.itens[a]
end
-- Agenda `item` ({co, args...}) para o primeiro quadro em que agora >= quando.
function Relogio:agendar(quando: number, item)
	self.seq += 1
	local i = #self.tempos + 1
	self.tempos[i], self.ordens[i], self.itens[i] = math.max(quando, self.agora), self.seq, item
	while i > 1 do
		local pai = i // 2
		if not antes(self, i, pai) then
			break
		end
		trocar(self, i, pai)
		i = pai
	end
end
local function retirar(r)
	local n = #r.tempos
	local item = r.itens[1]
	trocar(r, 1, n)
	r.tempos[n], r.ordens[n], r.itens[n] = nil, nil, nil
	n -= 1
	local i = 1
	while true do
		local e, d, m = i * 2, i * 2 + 1, i
		if e <= n and antes(r, e, m) then
			m = e
		end
		if d <= n and antes(r, d, m) then
			m = d
		end
		if m == i then
			break
		end
		trocar(r, i, m)
		i = m
	end
	return item
end

function Relogio:relatar(dono, e, tb: string?)
	if self.aoErro then
		self.aoErro(dono, tostring(texto(e)), tb or "")
	end
end
-- Cria a corrotina de um script/tratador. Erro nela é capturado com o traceback do ponto da falha.
function Relogio:thread(dono, f)
	local r = self
	local co = coroutine.create(function(...)
		xpcall(f, function(e)
			r:relatar(dono, e, debug.traceback("", 2))
		end, ...)
	end)
	local fonte, linha = debug.info(f, "sl")
	r.vivas[co] = { dono = dono, origem = `{fonte}:{linha}` }
	return co
end
function Relogio:retomar(dono, co, ...)
	if coroutine.status(co) ~= "suspended" or dono.desligado then
		return -- cancelada, já retomada por outro caminho, ou servidor/cliente encerrado
	end
	local ok, e = coroutine.resume(co, ...)
	if not ok then -- só corrotinas criadas pelo próprio jogo com coroutine.create chegam aqui
		self:relatar(dono, e, debug.traceback(co))
	end
end
function Relogio:spawn(dono, f, ...)
	local co = if type(f) == "thread" then f else self:thread(dono, f)
	self:retomar(dono, co, ...)
	return co
end
function Relogio:defer(dono, f, ...)
	local co = if type(f) == "thread" then f else self:thread(dono, f)
	table.insert(self.adiados, { co = co, dono = dono, n = select("#", ...), ... })
	return co
end
function Relogio:delay(dono, t: number, f, ...)
	local co = if type(f) == "thread" then f else self:thread(dono, f)
	self:agendar(self.agora + t, { co = co, dono = dono, n = select("#", ...), ... })
	return co
end
function Relogio:wait(dono, t: number?): number
	local inicio = self.agora
	self:agendar(inicio + (t or 0), { co = coroutine.running(), dono = dono, n = 0 })
	coroutine.yield()
	return self.agora - inicio
end
function Relogio:cancel(co)
	local s = coroutine.status(co)
	if s == "suspended" then
		coroutine.close(co)
	elseif s ~= "dead" then
		error("cannot cancel thread", 3)
	end
end
-- Roda tudo que foi adiado (task.defer e, no modo adiado, os sinais) até esvaziar.
function Relogio:descarregar()
	local n = 0
	while self.primeiro <= #self.adiados do
		local item = self.adiados[self.primeiro]
		self.adiados[self.primeiro] = false
		self.primeiro += 1
		n += 1
		if n > 200000 then
			table.clear(self.adiados)
			self.primeiro = 1
			self:relatar(item.dono, "laço infinito de task.defer/sinais adiados", "")
			return
		end
		if item.con then
			if not item.con.cortada then
				self:spawn(item.dono, item.con.f, table.unpack(item, 1, item.n))
			end
		else
			self:retomar(item.dono, item.co, table.unpack(item, 1, item.n))
		end
	end
	if self.primeiro > 1 then
		table.clear(self.adiados)
		self.primeiro = 1
	end
end
function Relogio:passo()
	self.quadro += 1
	self.agora = self.quadro * self.dt
	for _, m in table.clone(self.mundos) do
		m:rodarQuadro(self.dt)
	end
	local limite = self.seq -- task.wait() agendado durante este quadro só volta no próximo
	while self.tempos[1] and self.tempos[1] <= self.agora + 1e-9 and self.ordens[1] <= limite do
		local item = retirar(self)
		self:retomar(item.dono, item.co, table.unpack(item, 1, item.n))
		self:descarregar()
	end
	self:descarregar()
	for _, m in table.clone(self.mundos) do
		m:fimDoQuadro()
	end
end
-- Avança `seg` segundos virtuais, ou para antes se `cond()` devolver algo verdadeiro.
function Relogio:avancar(seg: number, cond: (() -> any)?): any
	self:descarregar()
	local fim = self.agora + seg - 1e-9
	while self.agora < fim do
		self:passo()
		if cond then
			local v = cond()
			if v then
				return v
			end
		end
	end
	return nil
end
-- Quantas corrotinas ainda existem por origem (depois de forçar a coleta): base do teste de vazamento.
function Relogio:contarVivas(dono): { [string]: number }
	local r = {}
	for co, i in self.vivas do
		if i.dono == dono and coroutine.status(co) == "suspended" then
			r[i.origem] = (r[i.origem] or 0) + 1
		end
	end
	return r
end
-- O Luau não expõe collectgarbage("collect"): aloca lixo até um canário fraco sumir duas vezes.
function Relogio.coletar()
	for _ = 1, 2 do
		local canario = setmetatable({ {} }, { __mode = "v" })
		for _ = 1, 4000 do
			local _lixo = table.create(4000, 0)
			if canario[1] == nil then
				break
			end
		end
	end
end
return Relogio
