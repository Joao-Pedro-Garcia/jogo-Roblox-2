--!nocheck
-- Classes do Roblox: propriedades, tipos, somente-leitura e valores padrão vêm do banco de reflexão
-- do Lune (@lune/roblox). O banco não traz métodos nem eventos: os eventos estão listados aqui e os
-- métodos são registrados por dom.luau, servicos.luau e fisica.luau em `Classes.metodos`.
local roblox = require("@lune/roblox")
local db = roblox.getReflectionDatabase()

local Classes = {
	metodos = {}, -- [classe][nome] = function(proxy, ...)
	ler = {}, -- [classe][prop] = function(no, proxy) -> valor      (propriedades calculadas)
	escrever = {}, -- [classe][prop] = function(no, valor, proxy)
	funcoes = {}, -- [classe][nome] = true: callbacks (OnServerInvoke...)
	padroes = {}, -- [classe][prop] = valor: padrões que o banco não informa
}

local EVENTOS = {
	Object = "Changed",
	Instance = "AncestryChanged AttributeChanged ChildAdded ChildRemoved DescendantAdded DescendantRemoving Destroying StyledPropertiesChanged",
	DataModel = "Loaded GraphicsQualityChangeRequest Close ServiceAdded ServiceRemoving",
	BasePart = "Touched TouchEnded LocalSimulationTouched OutfitChanged",
	Humanoid = "ApplyDescriptionFinished Climbing Died FallingDown FreeFalling GettingUp HealthChanged Jumping MoveToFinished PlatformStanding Ragdoll Running Seated StateChanged StateEnabledChanged Strafing Swimming Touched",
	Animator = "AnimationPlayed",
	AnimationTrack = "DidLoop Ended KeyframeReached Stopped",
	Player = "CharacterAdded CharacterAppearanceLoaded CharacterRemoving Chatted Idled OnTeleport",
	Players = "PlayerAdded PlayerRemoving PlayerMembershipChanged UserSubscriptionStatusChanged",
	RunService = "Heartbeat PostSimulation PreAnimation PreRender PreSimulation RenderStepped Stepped",
	BaseRemoteEvent = "OnServerEvent OnClientEvent",
	RemoteEvent = "OnServerEvent OnClientEvent",
	UnreliableRemoteEvent = "OnServerEvent OnClientEvent",
	BindableEvent = "Event",
	ClickDetector = "MouseClick MouseHoverEnter MouseHoverLeave RightMouseClick",
	ProximityPrompt = "PromptButtonHoldBegan PromptButtonHoldEnded PromptHidden PromptShown Triggered TriggerEnded",
	ProximityPromptService = "PromptButtonHoldBegan PromptButtonHoldEnded PromptHidden PromptShown PromptTriggered PromptTriggerEnded",
	GuiBase2d = "SelectionChanged",
	GuiObject = "InputBegan InputChanged InputEnded MouseEnter MouseLeave MouseMoved MouseWheelBackward MouseWheelForward SelectionGained SelectionLost TouchLongPress TouchPan TouchPinch TouchRotate TouchSwipe TouchTap",
	GuiButton = "Activated MouseButton1Click MouseButton1Down MouseButton1Up MouseButton2Click MouseButton2Down MouseButton2Up SecondaryActivated",
	TextBox = "Focused FocusLost ReturnPressedFromOnScreenKeyboard",
	UIPageLayout = "PageEnter PageLeave Stopped",
	UIDragDetector = "DragContinue DragEnd DragStart",
	TweenBase = "Completed",
	Sound = "DidLoop Ended Loaded Paused Played Resumed Stopped",
	UserInputService = "GamepadConnected GamepadDisconnected InputBegan InputChanged InputEnded JumpRequest LastInputTypeChanged PointerAction TextBoxFocused TextBoxFocusReleased TouchEnded TouchLongPress TouchMoved TouchPan TouchPinch TouchRotate TouchStarted TouchSwipe TouchTap TouchTapInWorld WindowFocused WindowFocusReleased",
	ContextActionService = "LocalToolEquipped LocalToolUnequipped",
	GuiService = "MenuClosed MenuOpened",
	Camera = "InterpolationFinished",
	Tool = "Activated Deactivated Equipped Unequipped",
	Workspace = "PersistentLoaded",
	CollectionService = "TagAdded TagRemoved",
	Explosion = "Hit",
	LogService = "MessageOut",
	ScriptContext = "Error",
	MarketplaceService = "PromptProductPurchaseFinished PromptPurchaseFinished PromptGamePassPurchaseFinished PromptPremiumPurchaseFinished",
	TextChatService = "BubbleDisplayed MessageReceived SendingMessage",
	TextChannel = "MessageReceived",
	TextChatCommand = "Triggered",
}
-- Métodos que EXISTEM no Roblox mas o simulador não faz: o erro diz isso em vez de "membro inexistente".
local REAIS = {
	Instance = "GetActor GetStyled GetStyledPropertyChangedSignal QueryDescendants IsPropertyModified ResetPropertyToDefault GetPredictionMode SetPredictionMode",
	BasePart = "SubtractAsync UnionAsync IntersectAsync Resize GetNoCollisionConstraints SetSubPartCollisionGroup TorqueToAngularAcceleration AngularAccelerationToTorque MakeJoints",
	Humanoid = "ApplyDescription ApplyDescriptionAsync ApplyDescriptionReset ReplaceBodyPartR15 BuildRigFromAttachments PlayEmote PlayEmoteAsync GetAppliedDescription AddCustomStatus LoadAnimation",
	Players = "CreateHumanoidModelFromDescription CreateHumanoidModelFromUserId CreateHumanoidModelFromDescriptionAsync CreateHumanoidModelFromUserIdAsync GetHumanoidDescriptionFromUserId GetHumanoidDescriptionFromUserIdAsync GetFriendsAsync GetCharacterAppearanceInfoAsync BanAsync UnbanAsync GetBanHistoryAsync ReportAbuse",
	Player = "GetFriendsOnline GetFriendsOnlineAsync GetRankInGroup GetRankInGroupAsync GetRoleInGroup GetRoleInGroupAsync IsInGroup IsInGroupAsync IsFriendsWith IsFriendsWithAsync HasAppearanceLoaded LoadCharacterWithHumanoidDescription RequestStreamAroundAsync GetJoinData AddReplicationFocus",
	PathfindingService = "CreatePath FindPathAsync",
	MarketplaceService = "GetProductInfo GetProductInfoAsync PromptPurchase PromptProductPurchase PromptGamePassPurchase UserOwnsGamePassAsync PlayerOwnsAsset",
	BadgeService = "AwardBadge AwardBadgeAsync UserHasBadgeAsync GetBadgeInfoAsync",
	TeleportService = "TeleportAsync Teleport ReserveServer ReserveServerAsync",
	MessagingService = "PublishAsync SubscribeAsync",
	MemoryStoreService = "GetQueue GetSortedMap GetHashMap",
	HttpService = "GetAsync PostAsync RequestAsync GetSecret",
	InsertService = "LoadAsset LoadAssetAsync CreateMeshPartAsync",
	AssetService = "CreateEditableImage CreateEditableMesh CreateEditableImageAsync CreateEditableMeshAsync CreateMeshPartAsync",
	PolicyService = "GetPolicyInfoForPlayerAsync",
	WorldRoot = "ArePartsTouchingOthers BulkMoveTo GetPartsInPart IKMoveTo Shapecast StepPhysics CacheCurrentTerrain",
	Terrain = "FillBall FillBlock FillCylinder FillRegion FillWedge Clear ReadVoxels WriteVoxels SetMaterialColor GetMaterialColor ReplaceMaterial CellCenterToWorld WorldToCell",
	Camera = "GetPartsObscuringTarget SetRoll GetRoll GetPanSpeed GetTiltSpeed ZoomToExtents",
	KeyframeSequenceProvider = "RegisterKeyframeSequence GetKeyframeSequenceAsync RegisterActiveKeyframeSequence",
	ContentProvider = "GetAssetFetchStatus GetAssetFetchStatusChangedSignal ListEncryptedAssets",
	VRService = "GetUserCFrame RecenterUserHeadCFrame",
	TextChatService = "CanUserChatAsync CanUsersChatAsync CanUsersDirectChatAsync ChatAsync",
}
local FUNCOES = {
	RemoteFunction = "OnServerInvoke OnClientInvoke",
	BindableFunction = "OnInvoke",
	MarketplaceService = "ProcessReceipt",
	TextChatService = "OnIncomingMessage OnBubbleAdded OnChatWindowAdded",
	TextChannel = "OnIncomingMessage ShouldDeliverCallback",
	ProximityPrompt = "",
}
-- Valores de propriedades calculadas/não serializadas que o banco não informa.
local V2, V3 = roblox.Vector2.new, roblox.Vector3.new
Classes.padroes = {
	Humanoid = { Health = 100, RigType = roblox.Enum.HumanoidRigType.R6, MoveDirection = V3(), FloorMaterial = roblox.Enum.Material.Plastic },
	Camera = { ViewportSize = V2(1280, 720) },
	Workspace = { DistributedGameTime = 0, FilteringEnabled = true },
	Players = { MaxPlayers = 12, RespawnTime = 5, CharacterAutoLoads = true, PreferredPlayers = 12 },
	Player = { AccountAge = 365, LocaleId = "pt-br", FollowUserId = 0, GameplayPaused = false },
	DataModel = { JobId = "", PlaceId = 0, GameId = 0, PlaceVersion = 1, CreatorId = 0, PrivateServerId = "", PrivateServerOwnerId = 0 },
	Sound = { IsLoaded = true, IsPlaying = false, IsPaused = false, TimeLength = 1, PlaybackLoudness = 0 },
	UserInputService = { KeyboardEnabled = true, MouseEnabled = true, TouchEnabled = false, GamepadEnabled = false, VREnabled = false, AccelerometerEnabled = false, GyroscopeEnabled = false, OnScreenKeyboardVisible = false },
	GuiService = { MenuIsOpen = false },
	BasePart = { ReceiveAge = 0, ResizeIncrement = 1 },
	Lighting = { ClockTime = 14 },
}

local TEXTO = { String = true, ContentId = true, BinaryString = true }
local V = roblox
local ZERO = {
	Bool = false, String = "", ContentId = "", Float32 = 0, Float64 = 0, Int32 = 0, Int64 = 0,
	Vector3 = V.Vector3.zero, Vector2 = V.Vector2.zero, CFrame = V.CFrame.identity, Color3 = V.Color3.new(),
	UDim2 = V.UDim2.new(), UDim = V.UDim.new(), Rect = V.Rect.new(0, 0, 0, 0), NumberRange = V.NumberRange.new(0),
}

local memo = {}
local function palavras(s, destino)
	for p in string.gmatch(s or "", "%S+") do
		destino[p] = true
	end
end
local function mesclar(destino, origem)
	for k, v in origem or {} do
		destino[k] = v
	end
	return destino
end
-- Descritor achatado (herança resolvida) de uma classe.
function Classes.info(nome: string)
	local c = memo[nome]
	if c ~= nil then
		return c or nil
	end
	local d = db:GetClass(nome)
	if not d then
		memo[nome] = false
		return nil
	end
	local sup = d.Superclass and Classes.info(d.Superclass)
	c = {
		nome = nome, super = sup, eh = sup and table.clone(sup.eh) or {}, props = sup and table.clone(sup.props) or {},
		eventos = sup and table.clone(sup.eventos) or {}, reais = sup and table.clone(sup.reais) or {},
		funcoes = sup and table.clone(sup.funcoes) or {}, extras = sup and table.clone(sup.extras) or {},
		metodos = sup and table.clone(sup.metodos) or {}, ler = sup and table.clone(sup.ler) or {},
		escrever = sup and table.clone(sup.escrever) or {}, padroes = {}, servico = false, criavel = true,
	}
	c.eh[nome] = true
	for _, t in d.Tags do
		if t == "Service" then
			c.servico = true
		elseif t == "NotCreatable" then
			c.criavel = false
		end
	end
	for p, info in d.Properties do
		local tipo = info.Datatype
		local enum = string.match(tipo, "^Enum%.(.+)")
		local s = info.Scriptability
		local obsoleta, sincroniza = false, true
		for _, t in info.Tags do
			obsoleta = obsoleta or t == "Deprecated"
			sincroniza = sincroniza and t ~= "NotReplicated"
		end
		c.props[p] = { nome = p, tipo = enum and "Enum" or tipo, enum = enum, le = s == "Read" or s == "ReadWrite", escreve = s == "ReadWrite" or s == "Write", obsoleta = obsoleta, replica = sincroniza }
	end
	palavras(EVENTOS[nome], c.eventos)
	palavras(REAIS[nome], c.reais)
	palavras(FUNCOES[nome], c.funcoes)
	mesclar(c.extras, Classes.padroes[nome])
	mesclar(c.metodos, Classes.metodos[nome])
	mesclar(c.ler, Classes.ler[nome])
	mesclar(c.escrever, Classes.escrever[nome])
	local defaults = d.DefaultProperties
	for p, info in c.props do
		if info.le then
			local v = c.extras[p]
			if v == nil then
				v = defaults[p]
			end
			if v == nil then
				if info.enum then
					v = roblox.Enum[info.enum]:GetEnumItems()[1]
				else
					v = ZERO[info.tipo]
				end
			end
			c.padroes[p] = v -- nil continua nil (Ref, Content...)
		end
	end
	memo[nome] = c
	return c
end
-- Esquece os descritores: chamado por quem registra métodos depois do primeiro uso.
function Classes.limpar()
	table.clear(memo)
end

local bf = buffer.create(4)
local function f32(v)
	buffer.writef32(bf, 0, v)
	return buffer.readf32(bf, 0)
end
Classes.f32 = f32
local typeofN = typeof
-- Converte `valor` para o tipo da propriedade com as regras de coerção do Roblox. Devolve ok, valor|mensagem.
function Classes.converter(p, valor, tipoDe)
	local tipo, t = p.tipo, tipoDe(valor)
	if tipo == "Float32" or tipo == "Float64" or tipo == "Int32" or tipo == "Int64" then
		if t ~= "number" then
			return false, `number expected, got {t}`
		end
		if tipo == "Float32" then
			return true, f32(valor)
		elseif tipo == "Float64" then
			return true, valor
		end
		return true, if valor ~= valor then valor else (if valor >= 0 then math.floor(valor) else math.ceil(valor))
	elseif tipo == "Bool" then
		return t == "boolean", if t == "boolean" then valor else `boolean expected, got {t}`
	elseif TEXTO[tipo] then
		if t == "number" then
			return true, tostring(valor)
		end
		return t == "string", if t == "string" then valor else `string expected, got {t}`
	elseif tipo == "Enum" then
		local e = roblox.Enum[p.enum]
		if t == "EnumItem" then
			if valor.EnumType == e then
				return true, valor
			end
			return false, `Enum.{p.enum} expected, got {tostring(valor)}`
		elseif t == "string" or t == "number" then
			local item = if t == "string" then e:FromName(valor) else e:FromValue(valor)
			if item then
				return true, item
			end
		end
		return false, `Invalid value "{tostring(valor)}" for enum {p.enum}`
	elseif tipo == "Ref" then
		return valor == nil or t == "Instance", if valor == nil or t == "Instance" then valor else `Instance expected, got {t}`
	elseif tipo == "PhysicalProperties" and valor == nil then
		return true, nil
	elseif t == tipo then
		return true, valor
	end
	return false, `{tipo} expected, got {t}`
end
Classes.typeofNativo = typeofN
Classes.db = db
return Classes
