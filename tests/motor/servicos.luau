--!nocheck
-- Serviços e classes de uso comum: tudo que não é árvore (dom), geometria (fisica) nem rede (mundo).
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Classes = require("./classes")
local Dom = require("./dom")
local Fisica = require("./fisica")
local Relogio = require("./relogio")
local V2, V3, CF, UD, UD2, Rect, Enum = roblox.Vector2, roblox.Vector3, roblox.CFrame, roblox.UDim, roblox.UDim2, roblox.Rect, roblox.Enum
local noDe, tipoDe, falha, eu, disparar, ler, definir = Dom.noDe, Dom.tipoDe, Dom.falha, Dom.eu, Dom.disparar, Dom.ler, Dom.definir
local texto = Dom.exigirTexto
local Servicos = {}
local MET, LER, ESC = Classes.metodos, Classes.ler, Classes.escrever

local function nada() end
local function soCliente(no, api: string)
	if no.dom.servidor then
		falha(`{api} can only be called from the client`)
	end
	return no
end
local function esperar(no, seg: number)
	no.dom.relogio:wait(no.dom, seg)
end

---------------------------------------------------------------- RunService
MET.RunService = {
	IsServer = function(px)
		return eu(px, "IsServer").dom.servidor
	end,
	IsClient = function(px)
		return not eu(px, "IsClient").dom.servidor
	end,
	IsStudio = function(px)
		return eu(px, "IsStudio").dom.studio == true
	end,
	IsRunning = function()
		return true
	end,
	IsRunMode = function()
		return false
	end,
	IsEdit = function()
		return false
	end,
	BindToRenderStep = function(px, nome, prioridade, f)
		local dom = soCliente(eu(px, "BindToRenderStep"), "BindToRenderStep").dom
		if type(prioridade) ~= "number" or type(f) ~= "function" then
			falha("BindToRenderStep(name: string, priority: number, function)")
		end
		dom.render = dom.render or {}
		table.insert(dom.render, { nome = texto(nome, 1, "BindToRenderStep"), p = prioridade, f = f })
		table.sort(dom.render, function(a, b)
			return a.p < b.p
		end)
	end,
	UnbindFromRenderStep = function(px, nome)
		local l = eu(px, "UnbindFromRenderStep").dom.render or {}
		for i = #l, 1, -1 do
			if l[i].nome == nome then
				table.remove(l, i)
			end
		end
	end,
}
LER.RunService = {}
for _, nome in { "RenderStepped", "PreRender" } do
	LER.RunService[nome] = function(no)
		return Dom.sinalDe(soCliente(no, nome), nome):proxy()
	end
end

---------------------------------------------------------------- CollectionService
MET.CollectionService = {
	GetTagged = function(px, tag)
		return Dom.proxies(eu(px, "GetTagged").dom:marcados(texto(tag, 1, "GetTagged")))
	end,
	HasTag = function(px, inst, tag)
		eu(px, "HasTag")
		local no = noDe(inst) or falha("Argument 1 missing or nil")
		return no.t ~= nil and no.t[texto(tag, 2, "HasTag")] == true
	end,
	AddTag = function(px, inst, tag)
		eu(px, "AddTag")
		Dom.marcar(noDe(inst) or falha("Argument 1 missing or nil"), texto(tag, 2, "AddTag"), true)
	end,
	RemoveTag = function(px, inst, tag)
		eu(px, "RemoveTag")
		Dom.marcar(noDe(inst) or falha("Argument 1 missing or nil"), texto(tag, 2, "RemoveTag"), false)
	end,
	GetTags = function(_, inst)
		return MET.Instance.GetTags(inst)
	end,
	GetAllTags = function(px)
		local r = {}
		for tag in eu(px, "GetAllTags").dom.marcas do
			table.insert(r, tag)
		end
		return r
	end,
	GetInstanceAddedSignal = function(px, tag)
		local dom = eu(px, "GetInstanceAddedSignal").dom
		dom:tagMudou(nil, texto(tag, 1, "GetInstanceAddedSignal"), nil)
		return dom.marcas[tag].entrou:proxy()
	end,
	GetInstanceRemovedSignal = function(px, tag)
		local dom = eu(px, "GetInstanceRemovedSignal").dom
		dom:tagMudou(nil, texto(tag, 1, "GetInstanceRemovedSignal"), nil)
		return dom.marcas[tag].saiu:proxy()
	end,
}

---------------------------------------------------------------- TweenService
local pi, cos, sin, sqrt = math.pi, math.cos, math.sin, math.sqrt
local function quicar(t)
	if t < 1 / 2.75 then
		return 7.5625 * t * t
	elseif t < 2 / 2.75 then
		t -= 1.5 / 2.75
		return 7.5625 * t * t + 0.75
	elseif t < 2.5 / 2.75 then
		t -= 2.25 / 2.75
		return 7.5625 * t * t + 0.9375
	end
	t -= 2.625 / 2.75
	return 7.5625 * t * t + 0.984375
end
local CURVA = {
	Linear = function(t) return t end,
	Sine = function(t) return 1 - cos(t * pi / 2) end,
	Quad = function(t) return t * t end,
	Cubic = function(t) return t ^ 3 end,
	Quart = function(t) return t ^ 4 end,
	Quint = function(t) return t ^ 5 end,
	Exponential = function(t) return if t <= 0 then 0 else 2 ^ (10 * (t - 1)) end,
	Circular = function(t) return 1 - sqrt(1 - t * t) end,
	Back = function(t) return t * t * (2.70158 * t - 1.70158) end,
	Bounce = function(t) return 1 - quicar(1 - t) end,
	Elastic = function(t) return if t <= 0 or t >= 1 then t else -(2 ^ (10 * (t - 1))) * sin((t - 1.075) * 2 * pi / 0.3) end,
}
local function suavizar(t, estilo, dir)
	local f = CURVA[estilo.Name]
	if dir == Enum.EasingDirection.In then
		return f(t)
	elseif dir == Enum.EasingDirection.Out then
		return 1 - f(1 - t)
	end
	return if t < 0.5 then f(2 * t) / 2 else 1 - f(2 - 2 * t) / 2
end
local INTERPOLA = {
	number = function(a, b, t) return a + (b - a) * t end,
	boolean = function(a, b, t) return if t >= 1 then b else a end,
	EnumItem = function(a, b, t) return if t >= 1 then b else a end,
	UDim = function(a, b, t) return UD.new(a.Scale + (b.Scale - a.Scale) * t, a.Offset + (b.Offset - a.Offset) * t) end,
	Rect = function(a, b, t) return Rect.new(a.Min:Lerp(b.Min, t), a.Max:Lerp(b.Max, t)) end,
}
for _, t in { "Vector3", "Vector2", "CFrame", "UDim2", "Color3" } do
	INTERPOLA[t] = function(a, b, x) return a:Lerp(b, x) end
end
local ESTADO = Enum.PlaybackState
local function encerrarTween(no, estado)
	local tw = no.tw
	no.v.PlaybackState = estado
	local dom = no.dom
	dom.tweens[no] = nil
	for _, m in tw.metas do
		local dono = dom.tweenDe[tw.alvo]
		if dono and dono[m.prop] == no then
			dono[m.prop] = nil
		end
	end
	disparar(no, "Completed", estado)
end
MET.TweenService = {
	Create = function(px, alvo, info, metas)
		local dom = eu(px, "Create").dom
		local no = noDe(alvo)
		if not no then
			falha(`TweenService:Create: Instance expected, got {tipoDe(alvo)}`)
		elseif tipoDe(info) ~= "TweenInfo" then
			falha(`TweenService:Create: TweenInfo expected, got {tipoDe(info)}`)
		elseif type(metas) ~= "table" then
			falha("TweenService:Create: propertyTable expected")
		end
		local tw = { info = info, metas = {}, t = 0, alvo = no }
		for prop, v in metas do
			local p = no.c.props[prop]
			if not p or not p.escreve then
				falha(`TweenService:Create no property named '{prop}' for object '{no.n}'`)
			end
			local atual = alvo[prop]
			local t = tipoDe(atual)
			if not INTERPOLA[t] then
				falha(`TweenService:Create property '{prop}' cannot be tweened`)
			elseif t ~= tipoDe(v) then
				falha(`TweenService:Create property named '{prop}' cannot be tweened due to type mismatch (property is a '{t}', but given type is '{tipoDe(v)}')`)
			elseif Dom.temNaN(v) then
				falha(`[SIMULADOR] NaN no destino do tween de {prop}`)
			end
			table.insert(tw.metas, { prop = prop, para = v, f = INTERPOLA[t] })
		end
		table.sort(tw.metas, function(a, b)
			return a.prop < b.prop
		end)
		local x = dom:criar("Tween")
		x.tw = tw
		x.v.Instance, x.v.PlaybackState = alvo, ESTADO.Begin
		return x.px
	end,
	GetValue = function(_, alfa, estilo, dir)
		return suavizar(math.clamp(alfa, 0, 1), estilo, dir)
	end,
}
LER.Tween = {
	TweenInfo = function(no)
		return no.tw.info
	end,
}
MET.TweenBase = {
	Play = function(px)
		local no = eu(px, "Play")
		local dom, tw = no.dom, no.tw
		dom.tweens = dom.tweens or {}
		dom.tweenDe = dom.tweenDe or setmetatable({}, { __mode = "k" })
		if dom.tweens[no] then
			return
		end
		if no.v.PlaybackState ~= ESTADO.Paused then
			tw.t = 0
			for _, m in tw.metas do
				m.de = tw.alvo.px[m.prop]
			end
		end
		local dono = dom.tweenDe[tw.alvo] or {}
		dom.tweenDe[tw.alvo] = dono
		for _, m in tw.metas do -- tween novo na mesma propriedade cancela o anterior
			if dono[m.prop] and dono[m.prop] ~= no then
				encerrarTween(dono[m.prop], ESTADO.Cancelled)
			end
			dono[m.prop] = no
		end
		dom.tweens[no] = true
		no.v.PlaybackState = ESTADO.Playing
	end,
	Pause = function(px)
		local no = eu(px, "Pause")
		if no.dom.tweens and no.dom.tweens[no] then
			no.dom.tweens[no] = nil
			no.v.PlaybackState = ESTADO.Paused
		end
	end,
	Cancel = function(px)
		local no = eu(px, "Cancel")
		if no.dom.tweens and no.dom.tweens[no] then
			encerrarTween(no, ESTADO.Cancelled)
		else
			no.v.PlaybackState = ESTADO.Cancelled
		end
	end,
}
local function porId(a, b)
	return a.id < b.id
end
local function ordenados(conj)
	local l = {}
	for no in conj do
		table.insert(l, no)
	end
	table.sort(l, porId)
	return l
end
local function rodarTweens(dom, dt)
	for _, no in ordenados(dom.tweens or {}) do
		if not dom.tweens[no] then
			continue
		end
		local tw = no.tw
		local i = tw.info
		tw.t += dt
		local t = tw.t - i.DelayTime
		if t < 0 then
			continue
		end
		local ciclo = math.max(i.Time, 1e-6) * (if i.Reverses then 2 else 1)
		local fim = i.RepeatCount >= 0 and t >= ciclo * (i.RepeatCount + 1)
		local x = if fim then (if i.Reverses then 0 else 1) else (t % ciclo) / math.max(i.Time, 1e-6)
		if x > 1 then
			x = 2 - x
		end
		local a = suavizar(x, i.EasingStyle, i.EasingDirection)
		for _, m in tw.metas do
			tw.alvo.px[m.prop] = if fim and not i.Reverses then m.para else m.f(m.de, m.para, a)
		end
		if fim and dom.tweens[no] then
			encerrarTween(no, ESTADO.Completed)
		end
	end
end

---------------------------------------------------------------- Debris, HTTP, conteúdo, textos
MET.Debris = {
	AddItem = function(px, inst, seg)
		local dom = eu(px, "AddItem").dom
		local no = noDe(inst) or falha("Argument 1 missing or nil")
		dom.relogio:delay(dom, seg or 10, function()
			Dom.destruir(no)
		end)
	end,
}
local function jsonavel(v, cam: string): string?
	local t = tipoDe(v)
	if t == "table" then
		local n, chaves = 0, 0
		for k, x in v do
			chaves += 1
			if type(k) == "number" then
				n += 1
			elseif type(k) ~= "string" then
				return `{cam}: chave {tipoDe(k)}`
			end
			local e = jsonavel(x, `{cam}.{tostring(k)}`)
			if e then
				return e
			end
		end
		if n > 0 and (n ~= chaves or n ~= #v) then
			return `{cam}: tabela mista ou lista com buracos`
		end
	elseif t == "number" then
		if v ~= v or math.abs(v) == math.huge then
			return `{cam}: número não finito`
		end
	elseif t == "string" then
		if not utf8.len(v) then
			return `{cam}: texto não é UTF-8`
		end
	elseif t ~= "boolean" and t ~= "nil" then
		return `{cam}: {t}`
	end
	return nil
end
Servicos.jsonavel = jsonavel
MET.HttpService = {
	GenerateGUID = function(px, chaves)
		local rng = eu(px, "GenerateGUID").dom.vm.env.math.random
		local s = string.gsub("xxxxxxxx-xxxx-4xxx-8xxx-xxxxxxxxxxxx", "x", function()
			return string.format("%X", rng(0, 15))
		end)
		return if chaves == false then s else `\{{s}}`
	end,
	JSONEncode = function(_, v)
		local e = jsonavel(v, "valor")
		if e then
			falha(`Can't convert to JSON ({e})`)
		end
		return serde.encode("json", v)
	end,
	JSONDecode = function(_, s)
		local ok, r = pcall(serde.decode, "json", s)
		return if ok then r else falha("Can't parse JSON")
	end,
	UrlEncode = function(_, s)
		return (string.gsub(s, "[^%w%-_%.~]", function(c)
			return string.format("%%%02X", string.byte(c))
		end))
	end,
}
MET.ContentProvider = {
	PreloadAsync = function(px, lista, cb)
		esperar(eu(px, "PreloadAsync"), 0.1)
		for _, x in lista do
			if cb then
				cb(tostring(x), Enum.AssetFetchStatus.Success)
			end
		end
	end,
	Preload = nada,
}
-- Largura média de glifo ~0,52 do corpo: aproximação só para layout de fumaça.
local function medirTexto(s: string, corpo: number, largura: number)
	local linhas, maior = 0, 0
	for _, l in string.split(s, "\n") do
		local w = (utf8.len(l) or #l) * corpo * 0.52
		linhas += math.max(1, math.ceil(w / math.max(1, largura)))
		maior = math.max(maior, math.min(w, largura))
	end
	return V2.new(math.ceil(maior), math.ceil(linhas * corpo * 1.1))
end
MET.TextService = {
	GetTextSize = function(_, s, corpo, _fonte, quadro)
		return medirTexto(s, corpo, quadro.X)
	end,
	GetTextBoundsAsync = function(px, p)
		esperar(eu(px, "GetTextBoundsAsync"), 0.02)
		return medirTexto(p.Text, p.Size, p.Width > 0 and p.Width or 1e6)
	end,
}

---------------------------------------------------------------- física: grupos de colisão
MET.PhysicsService = {
	RegisterCollisionGroup = function(px, nome)
		local g = eu(px, "RegisterCollisionGroup").dom.fis.grupos
		g[texto(nome, 1, "RegisterCollisionGroup")] = g[nome] or {}
	end,
	UnregisterCollisionGroup = function(px, nome)
		eu(px, "UnregisterCollisionGroup").dom.fis.grupos[nome] = nil
	end,
	IsCollisionGroupRegistered = function(px, nome)
		return eu(px, "IsCollisionGroupRegistered").dom.fis.grupos[nome] ~= nil
	end,
	CollisionGroupSetCollidable = function(px, a, b, sim)
		local g = eu(px, "CollisionGroupSetCollidable").dom.fis.grupos
		if not g[a] or not g[b] then
			falha(`Collision group '{if g[a] then b else a}' is not registered`)
		end
		g[a][b], g[b][a] = not sim or nil, not sim or nil
	end,
	CollisionGroupsAreCollidable = function(px, a, b)
		return eu(px, "CollisionGroupsAreCollidable").dom.fis:gruposColidem(a, b)
	end,
	GetRegisteredCollisionGroups = function(px)
		local r = {}
		for nome in eu(px, "GetRegisteredCollisionGroups").dom.fis.grupos do
			table.insert(r, { name = nome, mask = 0 })
		end
		return r
	end,
	GetMaxCollisionGroups = function()
		return 32
	end,
}
ESC.BasePart.CollisionGroup = function(no, v)
	if not no.dom.fis.grupos[texto(v, 1, "CollisionGroup")] then
		no.dom:avisar(`[SIMULADOR] grupo de colisão não registrado: {v} ({Dom.posicao()})`)
	end
	definir(no, "CollisionGroup", v)
end
MET.Workspace = {
	GetServerTimeNow = function(px)
		return Relogio.EPOCA + eu(px, "GetServerTimeNow").dom.relogio.agora
	end,
	GetRealPhysicsFPS = function()
		return 60
	end,
	GetNumAwakeParts = function(px)
		local n = 0
		for m in eu(px, "GetNumAwakeParts").dom.fis.dinamicas do
			n += if m.dormindo then 0 else #m.partes
		end
		return n
	end,
}
LER.Workspace = {
	DistributedGameTime = function(no)
		return no.dom.relogio.agora
	end,
	Terrain = function(no)
		local t = Dom.filhoPorNome(no, "Terrain")
		return t and t.px
	end,
}

---------------------------------------------------------------- som
local function tocar(no, retomar)
	if ler(no, "SoundId") == "" then
		return -- sem id não toca e Ended nunca dispara
	end
	local dom = no.dom
	dom.sons = dom.sons or {}
	if not retomar then
		no.tocado = 0
	end
	dom.sons[no] = true
	dom.tocados = dom.tocados or {}
	dom.tocados[ler(no, "SoundId")] = (dom.tocados[ler(no, "SoundId")] or 0) + 1
	no.v.Playing = true
	disparar(no, if retomar then "Resumed" else "Played", ler(no, "SoundId"))
end
local function pararSom(no, evento)
	if no.dom.sons and no.dom.sons[no] then
		no.dom.sons[no] = nil
		no.v.Playing = false
		disparar(no, evento, ler(no, "SoundId"))
	end
end
MET.Sound = {
	Play = function(px)
		tocar(eu(px, "Play"))
	end,
	Stop = function(px)
		pararSom(eu(px, "Stop"), "Stopped")
	end,
	Pause = function(px)
		pararSom(eu(px, "Pause"), "Paused")
	end,
	Resume = function(px)
		tocar(eu(px, "Resume"), true)
	end,
}
LER.Sound = {
	IsPlaying = function(no)
		return no.dom.sons ~= nil and no.dom.sons[no] == true
	end,
	IsLoaded = function(no)
		return ler(no, "SoundId") ~= ""
	end,
	TimeLength = function(no)
		return if ler(no, "SoundId") == "" then 0 else 1
	end,
}
ESC.Sound = {
	Playing = function(no, v)
		if v then
			tocar(no)
		else
			pararSom(no, "Stopped")
		end
	end,
	SoundId = function(no, v)
		texto(v, 1, "SoundId")
		if v ~= "" and not string.find(v, "^rbxasset://") then
			no.dom:avisar(`[SIMULADOR] SoundId fora de rbxasset://: {v} ({Dom.posicao()})`)
		end
		definir(no, "SoundId", v)
	end,
}
MET.SoundService = {
	PlayLocalSound = function(px, som)
		soCliente(eu(px, "PlayLocalSound"), "PlayLocalSound")
		tocar(noDe(som) or falha("PlayLocalSound: Sound expected"))
	end,
	SetListener = nada, GetListener = nada,
}
local function rodarSons(dom, dt)
	for _, no in ordenados(dom.sons or {}) do
		no.tocado = (no.tocado or 0) + dt * math.max(ler(no, "PlaybackSpeed"), 0)
		if no.morto then
			dom.sons[no] = nil
		elseif no.tocado >= 1 then
			if no.v.Looped then
				no.tocado = 0
				disparar(no, "DidLoop", ler(no, "SoundId"), 1)
			else
				pararSom(no, "Ended")
			end
		end
	end
end

---------------------------------------------------------------- humanoide
local HE = Enum.HumanoidStateType
local EVENTO_ESTADO = { Jumping = "Jumping", FallingDown = "FallingDown", GettingUp = "GettingUp", Ragdoll = "Ragdoll", PlatformStanding = "PlatformStanding", Freefall = "FreeFalling", Climbing = "Climbing", Seated = "Seated" }
local function estadoHum(no, novo)
	local velho = no.estado or HE.Running
	if velho == novo then
		return
	end
	if no.estadosOff and no.estadosOff[novo] then
		return
	end
	no.estado = novo
	disparar(no, "StateChanged", velho, novo)
	if EVENTO_ESTADO[velho.Name] and velho ~= HE.Dead then
		disparar(no, EVENTO_ESTADO[velho.Name], false)
	end
	if EVENTO_ESTADO[novo.Name] then
		disparar(no, EVENTO_ESTADO[novo.Name], true)
	end
end
Servicos.estadoHumanoide = estadoHum
local function raizHum(no)
	return no.p and Dom.filhoPorNome(no.p, "HumanoidRootPart")
end
Servicos.raizHumanoide = raizHum
local function saude(no, v)
	if type(v) ~= "number" or v ~= v then
		falha("Unable to assign property Health. number expected")
	end
	v = math.clamp(v, 0, ler(no, "MaxHealth"))
	if definir(no, "Health", v) then
		disparar(no, "HealthChanged", v)
		if v <= 0 and not no.morreu then
			no.morreu = true
			estadoHum(no, HE.Dead)
			disparar(no, "Died")
			if no.dom.aoMorrer then
				no.dom.aoMorrer(no)
			end
		end
	end
end
MET.Humanoid = {
	ChangeState = function(px, estado)
		local no = eu(px, "ChangeState")
		if tipoDe(estado) ~= "EnumItem" or estado.EnumType ~= Enum.HumanoidStateType then
			falha("ChangeState: Enum.HumanoidStateType expected")
		end
		estadoHum(no, estado)
	end,
	GetState = function(px)
		return eu(px, "GetState").estado or HE.Running
	end,
	SetStateEnabled = function(px, estado, sim)
		local no = eu(px, "SetStateEnabled")
		no.estadosOff = no.estadosOff or {}
		no.estadosOff[estado] = not sim or nil
	end,
	GetStateEnabled = function(px, estado)
		local o = eu(px, "GetStateEnabled").estadosOff
		return not (o and o[estado])
	end,
	TakeDamage = function(px, n)
		local no = eu(px, "TakeDamage")
		saude(no, ler(no, "Health") - n)
	end,
	MoveTo = function(px, pos)
		local no = eu(px, "MoveTo")
		if tipoDe(pos) ~= "Vector3" then
			falha("MoveTo: Vector3 expected")
		end
		no.destino, no.prazo = pos, no.dom.relogio.agora + 8
		no.dom.andando = no.dom.andando or {}
		no.dom.andando[no] = true
	end,
	Move = function(px, dir)
		local no = eu(px, "Move")
		no.v.MoveDirection = if dir.Magnitude > 1 then dir.Unit else dir
	end,
	GetMoveVelocity = function(px)
		local no = eu(px, "GetMoveVelocity")
		return ler(no, "MoveDirection") * ler(no, "WalkSpeed")
	end,
	EquipTool = function(px, tool)
		noDe(tool).px.Parent = eu(px, "EquipTool").p.px
	end,
	UnequipTools = nada,
	AddAccessory = function(px, acc)
		local no, a = eu(px, "AddAccessory"), noDe(acc)
		local alca = Dom.filhoPorNome(a, "Handle")
		local cabeca = Dom.filhoPorNome(no.p, "Head")
		Dom.mudarPai(a, no.p)
		if alca and cabeca then
			local w = no.dom:criar("Weld", "AccessoryWeld")
			w.v.Part0, w.v.Part1 = alca.px, cabeca.px
			Dom.mudarPai(w, alca)
		end
	end,
	GetAccessories = function(px)
		local r = {}
		for _, f in eu(px, "GetAccessories").p.f do
			if f.c.eh.Accoutrement then
				table.insert(r, f.px)
			end
		end
		return r
	end,
	RemoveAccessories = function(px)
		for _, a in MET.Humanoid.GetAccessories(px) do
			Dom.destruir(noDe(a))
		end
	end,
	GetLimb = function()
		return Enum.Limb.Unknown
	end,
	GetPlayingAnimationTracks = function()
		return {}
	end,
}
ESC.Humanoid = {
	Health = saude,
	Jump = function(no, v)
		if v and (no.estado or HE.Running) ~= HE.Dead then
			no.pular = true
		end
	end,
	PlatformStand = function(no, v)
		if definir(no, "PlatformStand", v) then
			estadoHum(no, if v then HE.PlatformStanding else HE.GettingUp)
		end
	end,
	Sit = function(no, v)
		if definir(no, "Sit", v) then
			estadoHum(no, if v then HE.Seated else HE.Running)
		end
	end,
}
LER.Humanoid = {
	RootPart = function(no)
		local r = raizHum(no)
		return r and r.px or nil
	end,
	Jump = function(no)
		return no.pular == true
	end,
}
local function rodarHumanoides(dom, dt)
	for _, no in ordenados(dom.andando or {}) do
		local raiz = raizHum(no)
		if no.morto or not raiz or not no.destino then
			dom.andando[no] = nil
			continue
		end
		local cf = Fisica.cfDe(raiz)
		local d = (no.destino - cf.Position) * V3.new(1, 0, 1)
		local passo = ler(no, "WalkSpeed") * dt
		if d.Magnitude <= math.max(1, passo) or dom.relogio.agora > no.prazo then
			dom.andando[no] = nil
			no.destino = nil
			disparar(no, "MoveToFinished", d.Magnitude <= math.max(1, passo))
		else
			local p = cf.Position + d.Unit * passo
			dom.fis:mover(raiz, CF.lookAt(p, p + d))
		end
	end
end
local FAIXA = {
	Play = function(px)
		local no = eu(px, "Play")
		no.v.IsPlaying = true
		if not no.v.Looped then
			no.dom.relogio:delay(no.dom, 1, function()
				if no.v.IsPlaying then
					no.v.IsPlaying = false
					disparar(no, "Stopped")
					disparar(no, "Ended")
				end
			end)
		end
	end,
	Stop = function(px)
		local no = eu(px, "Stop")
		if no.v.IsPlaying then
			no.v.IsPlaying = false
			disparar(no, "Stopped")
		end
	end,
	AdjustSpeed = nada, AdjustWeight = nada,
	GetMarkerReachedSignal = function(px, nome)
		return Dom.sinalDe(eu(px, "GetMarkerReachedSignal"), "Marker:" .. nome):proxy()
	end,
	GetTimeOfKeyframe = function()
		return 0
	end,
}
MET.AnimationTrack = FAIXA
MET.Animator = {
	LoadAnimation = function(px, anim)
		local no = noDe(anim)
		if not no or not (no.c.nome == "Animation" or no.c.eh.AnimationClip) then
			falha("LoadAnimation requires an Animation object")
		end
		local t = eu(px, "LoadAnimation").dom:criar("AnimationTrack")
		t.v.Animation = anim
		return t.px
	end,
	GetPlayingAnimationTracks = function()
		return {}
	end,
}

---------------------------------------------------------------- Players / Player
MET.Players = {
	GetPlayers = function(px)
		local r = {}
		for _, f in eu(px, "GetPlayers").f do
			if f.c.nome == "Player" then
				table.insert(r, f.px)
			end
		end
		return r
	end,
	GetPlayerFromCharacter = function(px, char)
		for _, f in eu(px, "GetPlayerFromCharacter").f do
			if f.c.nome == "Player" and char ~= nil and f.v.Character == char then
				return f.px
			end
		end
		return nil
	end,
	GetPlayerByUserId = function(px, id)
		for _, f in eu(px, "GetPlayerByUserId").f do
			if f.v.UserId == id then
				return f.px
			end
		end
		return nil
	end,
	GetNameFromUserIdAsync = function(px, id)
		local no = eu(px, "GetNameFromUserIdAsync")
		if type(id) ~= "number" then
			falha("GetNameFromUserIdAsync: number expected")
		end
		esperar(no, 0.1)
		if id <= 0 or no.dom.semNomes then
			falha("Players:GetNameFromUserIdAsync() failed: HTTP 404")
		end
		return "Jogador" .. id
	end,
	GetUserIdFromNameAsync = function(px)
		esperar(eu(px, "GetUserIdFromNameAsync"), 0.1)
		return 1
	end,
	GetUserThumbnailAsync = function(px, id, tipo, tam)
		esperar(eu(px, "GetUserThumbnailAsync"), 0.1)
		return `rbxthumb://type=AvatarHeadShot&id={id}&w=48&h=48`, tipo ~= nil and tam ~= nil
	end,
	Chat = nada,
}
LER.Players = {
	LocalPlayer = function(no)
		return no.dom.jogador and no.dom.jogador.px or nil
	end,
	NumPlayers = function(no)
		return #MET.Players.GetPlayers(no.px)
	end,
}
MET.Player = {
	Kick = function(px, motivo)
		local no = eu(px, "Kick")
		if no.dom.aoExpulsar then
			no.dom.aoExpulsar(no, motivo)
		end
	end,
	LoadCharacter = function(px)
		local no = eu(px, "LoadCharacter")
		if not no.dom.servidor then
			falha("LoadCharacter can only be called from the server")
		end
		no.dom.aoCarregarPersonagem(no)
	end,
	LoadCharacterAsync = function(px)
		MET.Player.LoadCharacter(px)
	end,
	DistanceFromCharacter = function(px, p)
		local c = noDe(eu(px, "DistanceFromCharacter").v.Character)
		local r = c and Dom.filhoPorNome(c, "Head")
		return r and (Fisica.cfDe(r).Position - p).Magnitude or 0
	end,
	GetNetworkPing = function()
		return 0.05
	end,
	GetMouse = function(px)
		local no = soCliente(eu(px, "GetMouse"), "GetMouse")
		no.mouse = no.mouse or no.dom:criar("PlayerMouse")
		return no.mouse.px
	end,
	ClearCharacterAppearance = nada,
	Move = function(px, dir)
		local c = noDe(eu(px, "Move").v.Character)
		local h = c and Dom.filhoPorNome(c, "Humanoid")
		if h then
			MET.Humanoid.Move(h.px, dir)
		end
	end,
}

---------------------------------------------------------------- entrada, menus e tela
local function tela(dom)
	return dom.tela or V2.new(1280, 720)
end
Servicos.tela = tela
MET.UserInputService = {
	GetMouseLocation = function(px)
		local dom = eu(px, "GetMouseLocation").dom
		return dom.mouse or tela(dom) / 2
	end,
	GetMouseDelta = function()
		return V2.zero
	end,
	IsKeyDown = function(px, k)
		return (eu(px, "IsKeyDown").dom.teclas or {})[k] == true
	end,
	IsMouseButtonPressed = function(px, k)
		return (eu(px, "IsMouseButtonPressed").dom.teclas or {})[k] == true
	end,
	IsGamepadButtonDown = function(px, _, k)
		return (eu(px, "IsGamepadButtonDown").dom.teclas or {})[k] == true
	end,
	GetKeysPressed = function()
		return {}
	end,
	GetMouseButtonsPressed = function()
		return {}
	end,
	GetLastInputType = function(px)
		return eu(px, "GetLastInputType").dom.ultimaEntrada or Enum.UserInputType.None
	end,
	GetFocusedTextBox = function()
		return nil
	end,
	GetConnectedGamepads = function()
		return {}
	end,
	GetNavigationGamepads = function()
		return {}
	end,
	GetGamepadConnected = function()
		return false
	end,
	GetGamepadState = function()
		return {}
	end,
	GetStringForKeyCode = function(_, k)
		return if #k.Name == 1 then k.Name else ""
	end,
	GetImageForKeyCode = function()
		return ""
	end,
}
MET.ContextActionService = {
	BindAction = function(px, nome, f, botao, ...)
		MET.ContextActionService.BindActionAtPriority(px, nome, f, botao, 2000, ...)
	end,
	BindActionAtPriority = function(px, nome, f, botao, prioridade, ...)
		local dom = soCliente(eu(px, "BindAction"), "BindAction").dom
		if type(f) ~= "function" or type(botao) ~= "boolean" then
			falha("BindAction(actionName, functionToBind, createTouchButton: boolean, ...inputs)")
		end
		dom.acoes = dom.acoes or {}
		dom.acoes[texto(nome, 1, "BindAction")] = { f = f, p = prioridade, teclas = { ... }, ordem = #dom.acoes, botao = botao and dom:criar("ImageButton", nome) or nil }
	end,
	UnbindAction = function(px, nome)
		local a = eu(px, "UnbindAction").dom.acoes
		if a then
			a[nome] = nil
		end
	end,
	UnbindAllActions = function(px)
		eu(px, "UnbindAllActions").dom.acoes = {}
	end,
	GetButton = function(px, nome)
		local dom = eu(px, "GetButton").dom
		local a = dom.acoes and dom.acoes[nome]
		return a and a.botao and dom.toque and a.botao.px or nil
	end,
	GetAllBoundActionInfo = function(px)
		local r = {}
		for nome, a in eu(px, "GetAllBoundActionInfo").dom.acoes or {} do
			r[nome] = { inputTypes = a.teclas, createTouchButton = a.botao ~= nil }
		end
		return r
	end,
	SetTitle = nada, SetPosition = nada, SetImage = nada, SetDescription = nada,
}
MET.GuiService = {
	GetGuiInset = function()
		return V2.new(0, 58), V2.zero
	end,
	IsTenFootInterface = function()
		return false
	end,
	Select = nada, SetTouchControlsEnabled = nada, GetEmotesMenuOpen = function()
		return false
	end,
}
local PEDE_NUCLEO = { ResetButtonCallback = true, SendNotification = true, ChatMakeSystemMessage = true, AvatarContextMenuEnabled = true, PointsNotificationsActive = true, BadgesNotificationsActive = true, TopbarEnabled = true, ChatActive = true }
MET.StarterGui = {
	SetCore = function(px, nome, valor)
		local dom = soCliente(eu(px, "SetCore"), "SetCore").dom
		if not PEDE_NUCLEO[nome] or dom.relogio.agora - (dom.nasceu or 0) < 0.5 then
			falha(`SetCore: {nome} has not been registered by the CoreScripts`)
		elseif valor == nil then
			falha("SetCore: Argument 2 missing or nil")
		end
	end,
	GetCore = function(px, nome)
		falha(`GetCore: {nome} has not been registered by the CoreScripts`)
	end,
	SetCoreGuiEnabled = function(px, tipo)
		soCliente(eu(px, "SetCoreGuiEnabled"), "SetCoreGuiEnabled")
		if tipoDe(tipo) ~= "EnumItem" then
			falha("SetCoreGuiEnabled: Enum.CoreGuiType expected")
		end
	end,
	GetCoreGuiEnabled = function()
		return true
	end,
}
MET.HapticService = {
	SetMotor = nada, IsVibrationSupported = function()
		return false
	end,
	IsMotorSupported = function()
		return false
	end,
	GetMotor = nada,
}
MET.Lighting = {
	SetMinutesAfterMidnight = function(px, m)
		eu(px, "SetMinutesAfterMidnight").px.ClockTime = (m / 60) % 24
	end,
	GetMinutesAfterMidnight = function(px)
		return ler(eu(px, "GetMinutesAfterMidnight"), "ClockTime") * 60
	end,
	GetSunDirection = function()
		return V3.yAxis
	end,
	GetMoonDirection = function()
		return -V3.yAxis
	end,
}
-- Câmera: projeção em perspectiva simples.
local function projetar(no, p, desconto)
	local t, l = tela(no.dom), Fisica.cfDe(no):PointToObjectSpace(p)
	local prof = -l.Z
	local h = math.tan(math.rad(ler(no, "FieldOfView")) / 2) * math.max(math.abs(prof), 1e-3)
	local x, y = (l.X / (h * t.X / t.Y) + 1) / 2 * t.X, (1 - l.Y / h) / 2 * t.Y - desconto
	return V3.new(x, y, prof), prof > 0 and x >= 0 and y >= 0 and x <= t.X and y <= t.Y
end
local function raioDaTela(no, x, y, prof)
	local t, cf = tela(no.dom), Fisica.cfDe(no)
	local h = math.tan(math.rad(ler(no, "FieldOfView")) / 2)
	local d = cf:VectorToWorldSpace(V3.new((x / t.X * 2 - 1) * h * t.X / t.Y, (1 - y / t.Y * 2) * h, -1).Unit)
	return roblox.Ray.new(cf.Position + d * (prof or 0), d)
end
MET.Camera = {
	WorldToViewportPoint = function(px, p)
		return projetar(eu(px, "WorldToViewportPoint"), p, 0)
	end,
	WorldToScreenPoint = function(px, p)
		return projetar(eu(px, "WorldToScreenPoint"), p, 58)
	end,
	ViewportPointToRay = function(px, x, y, d)
		return raioDaTela(eu(px, "ViewportPointToRay"), x, y, d)
	end,
	ScreenPointToRay = function(px, x, y, d)
		return raioDaTela(eu(px, "ScreenPointToRay"), x, y + 58, d)
	end,
	GetRenderCFrame = function(px)
		return Fisica.cfDe(eu(px, "GetRenderCFrame"))
	end,
	Interpolate = nada,
}
LER.Camera = {
	ViewportSize = function(no)
		return tela(no.dom)
	end,
	CoordinateFrame = function(no)
		return Fisica.cfDe(no)
	end,
}
ESC.Camera = {
	CFrame = function(no, v)
		if tipoDe(v) ~= "CFrame" then
			falha(`Unable to assign property CFrame. CFrame expected, got {tipoDe(v)}`)
		elseif Dom.temNaN(v) then
			falha("[SIMULADOR] NaN no CFrame da câmera")
		end
		definir(no, "CFrame", v)
	end,
}
LER.Mouse = {
	Hit = function(no)
		local cam = noDe(no.dom.ws.v.CurrentCamera)
		return CF.new(cam and (Fisica.cfDe(cam) * V3.new(0, 0, -50)) or V3.zero)
	end,
	Target = function() end,
	X = function(no)
		return tela(no.dom).X / 2
	end,
	Y = function(no)
		return tela(no.dom).Y / 2
	end,
	UnitRay = function(no)
		local cam = noDe(no.dom.ws.v.CurrentCamera)
		return raioDaTela(cam, tela(no.dom).X / 2, tela(no.dom).Y / 2, 0)
	end,
}

---------------------------------------------------------------- GUI: tamanho absoluto sem listas/grades
local function absoluto(no) -- posição, tamanho
	local c = no.c.eh
	if c.ScreenGui then
		local t = tela(no.dom)
		return if no.v.IgnoreGuiInset then V2.zero else V2.new(0, 58), if no.v.IgnoreGuiInset then t else t - V2.new(0, 58)
	elseif c.SurfaceGui then
		return V2.zero, if no.v.SizingMode == Enum.SurfaceGuiSizingMode.PixelsPerStud then V2.new(400, 200) else ler(no, "CanvasSize")
	elseif c.BillboardGui then
		local s = ler(no, "Size")
		return V2.zero, V2.new(s.X.Scale * 50 + s.X.Offset, s.Y.Scale * 50 + s.Y.Offset)
	elseif not c.GuiObject then
		return V2.zero, V2.zero
	end
	local pp, pt = V2.zero, V2.zero
	local a = no.p
	while a do
		if a.c.eh.GuiBase2d then
			pp, pt = absoluto(a)
			break
		end
		a = a.p
	end
	local s, p, anc = ler(no, "Size"), ler(no, "Position"), ler(no, "AnchorPoint")
	local base = pt
	if no.v.SizeConstraint == Enum.SizeConstraint.RelativeXX then
		base = V2.new(pt.X, pt.X)
	elseif no.v.SizeConstraint == Enum.SizeConstraint.RelativeYY then
		base = V2.new(pt.Y, pt.Y)
	end
	local t = V2.new(math.max(0, base.X * s.X.Scale + s.X.Offset), math.max(0, base.Y * s.Y.Scale + s.Y.Offset))
	return pp + V2.new(pt.X * p.X.Scale + p.X.Offset - anc.X * t.X, pt.Y * p.Y.Scale + p.Y.Offset - anc.Y * t.Y), t
end
Servicos.absoluto = absoluto
LER.GuiBase2d = {
	AbsolutePosition = function(no)
		return (absoluto(no))
	end,
	AbsoluteSize = function(no)
		local _, t = absoluto(no)
		return t
	end,
	AbsoluteRotation = function(no)
		return no.v.Rotation or 0
	end,
}
LER.ScrollingFrame = {
	AbsoluteCanvasSize = function(no)
		local _, t = absoluto(no)
		local c = ler(no, "CanvasSize")
		return V2.new(t.X * c.X.Scale + c.X.Offset, t.Y * c.Y.Scale + c.Y.Offset)
	end,
	AbsoluteWindowSize = function(no)
		local _, t = absoluto(no)
		return t
	end,
}
LER.UIGridStyleLayout = {
	AbsoluteContentSize = function(no)
		local w, h = 0, 0
		for _, f in no.p and no.p.f or {} do
			if f.c.eh.GuiObject and f.v.Visible ~= false then
				local _, t = absoluto(f)
				w, h = math.max(w, t.X), h + t.Y
			end
		end
		return V2.new(w, h)
	end,
}
local function medidas(no)
	local _, t = absoluto(no)
	return medirTexto(ler(no, "Text"), ler(no, "TextSize"), if no.v.TextWrapped then t.X else 1e6), t
end
for _, classe in { "TextLabel", "TextButton", "TextBox" } do
	LER[classe] = {
		TextBounds = function(no)
			return (medidas(no))
		end,
		TextFits = function(no)
			local m, t = medidas(no)
			return m.X <= t.X and m.Y <= t.Y
		end,
		ContentText = function(no)
			return (string.gsub(ler(no, "Text"), "<[^>]->", ""))
		end,
	}
end
MET.GuiObject = {
	TweenPosition = function(px, p, _, _, _, _, cb)
		px.Position = p
		if cb then
			cb(Enum.TweenStatus.Completed)
		end
		return true
	end,
	TweenSize = function(px, s, _, _, _, _, cb)
		px.Size = s
		if cb then
			cb(Enum.TweenStatus.Completed)
		end
		return true
	end,
}
MET.TextBox = {
	CaptureFocus = function(px)
		disparar(eu(px, "CaptureFocus"), "Focused")
	end,
	ReleaseFocus = function(px, enviado)
		disparar(eu(px, "ReleaseFocus"), "FocusLost", enviado or false, nil)
	end,
	IsFocused = function()
		return false
	end,
}
MET.BasePlayerGui = {
	GetGuiObjectsAtPosition = function()
		return {}
	end,
}

---------------------------------------------------------------- efeitos, bindables e outros
MET.ParticleEmitter = {
	Emit = function(px, n)
		eu(px, "Emit")
		if n ~= nil and type(n) ~= "number" then
			falha("Emit: number expected")
		end
	end,
	Clear = nada, FastForward = nada,
}
MET.Trail = { Clear = nada }
MET.Beam = { SetTextureOffset = nada }
MET.BindableEvent = {
	Fire = function(px, ...)
		disparar(eu(px, "Fire"), "Event", ...)
	end,
}
MET.BindableFunction = {
	Invoke = function(px, ...)
		local f = eu(px, "Invoke").v.OnInvoke
		return f(...)
	end,
}
MET.AnalyticsService = {
	LogCustomEvent = nada, LogEconomyEvent = nada, LogOnboardingFunnelStepEvent = nada, LogFunnelStepEvent = nada, LogProgressionEvent = nada,
	LogProgressionStartEvent = nada, LogProgressionCompleteEvent = nada, LogProgressionFailEvent = nada,
}
MET.TextChannel = { DisplaySystemMessage = nada, SendAsync = nada }
MET.DataModel = {
	IsLoaded = function()
		return true
	end,
	BindToClose = function(px, f)
		local dom = eu(px, "BindToClose").dom
		if not dom.servidor then
			falha("BindToClose can only be called on the server")
		elseif type(f) ~= "function" then
			falha("BindToClose: function expected")
		end
		dom.aoFechar = dom.aoFechar or {}
		table.insert(dom.aoFechar, f)
	end,
	GetEngineFeature = function()
		return false
	end,
}
LER.DataModel = {
	Workspace = function(no)
		return no.dom.ws.px
	end,
}
-- Tarefas por quadro de um DataModel (fora física e eventos do RunService).
function Servicos.quadro(dom, dt)
	rodarTweens(dom, dt)
	rodarSons(dom, dt)
	rodarHumanoides(dom, dt)
end
return Servicos
