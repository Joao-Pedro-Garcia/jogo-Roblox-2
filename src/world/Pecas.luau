-- Atalhos do construtor do mapa em cima das primitivas de Modelos.
local Modelos = require(script.Parent.Parent.shared.Modelos)
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local COR = Modelos.cores
local bloco, bola = Modelos.bloco, Modelos.bola
local P = {}

function P.pasta(pai: Instance, nome: string): Folder
	local f = Instance.new("Folder")
	f.Name = nome
	f.Parent = pai
	return f
end
function P.modelo(pai: Instance, nome: string): Model
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = pai
	return m
end
-- Alvo do jogo: tag Interativo + Tipo + atributos
function P.interativo(pai: Instance, nome: string, tipo: string, atributos: { [string]: any }?): Model
	local m = P.modelo(pai, nome)
	m:AddTag("Interativo")
	m:SetAttribute("Tipo", tipo)
	for k, v in atributos or {} do
		m:SetAttribute(k, v)
	end
	return m
end
-- Caixa invisível que colide. A câmera do Roblox ignora peça transparente, então móvel não dá tranco no zoom.
function P.colisor(pai: Instance, tam: Vector3, cf: CFrame): Part
	return bloco(pai, "Colisor", tam, cf, COR.noite, { colide = true, transp = 1 })
end
-- Marcador invisível (vaga de produto ou de caixa)
function P.vaga(pai: Instance, nome: string, cf: CFrame)
	bloco(pai, nome, V(0.2, 0.2, 0.2), cf, COR.verde, { transp = 1 })
end
-- Referencial com -Z local apontando para `dir`
function P.olhando(pos: Vector3, dir: Vector3): CFrame
	return CFrame.lookAt(pos, pos + dir)
end
-- Placa fina com SurfaceGui na frente (-Z do cf). Largura e altura em studs.
function P.placa(pai: Instance, nome: string, larg: number, alt: number, cf: CFrame, cor: Color3, pps: number, esp: number?): (SurfaceGui, Part)
	local p = bloco(pai, nome, V(larg, alt, esp or 0.2), cf, cor)
	return Modelos.gui(p, Enum.NormalId.Front, pps), p
end
-- Placa com moldura: peça maior atrás, na cor do contorno
function P.quadro(pai: Instance, nome: string, larg: number, alt: number, cf: CFrame, cor: Color3, borda: Color3, pps: number): (SurfaceGui, Part)
	bloco(pai, "Moldura", V(larg + 0.5, alt + 0.5, 0.2), cf * CF(0, 0, 0.1), borda)
	return P.placa(pai, nome, larg, alt, cf, cor, pps)
end
-- Estrela de encarte (12 pontas) desenhada na interface. W, H = placa em studs; d = diâmetro em studs.
function P.estrela(gui: Instance, W: number, H: number, x: number, y: number, d: number, cor: Color3, texto: string, corTexto: Color3, rot: number?)
	for passo, cada in { COR.noite, cor } do
		local lado = d * (if passo == 1 then 0.77 else 0.68)
		for i = 0, 2 do
			Modelos.quadro(gui, x, y, lado / W, lado / H, cada, { rot = i * 30 + 8 })
		end
	end
	Modelos.texto(gui, texto, x, y, d * 0.72 / W, d * 0.56 / H, corTexto, { rot = rot or -8 })
end
-- A mesma estrela em 3D, para fachada e testeiras. O texto fica numa placa invisível à frente.
function P.estrela3d(pai: Instance, cf: CFrame, d: number, cor: Color3, texto: string, corTexto: Color3, pps: number)
	for i = 0, 2 do
		bloco(pai, "EstrelaBorda", V(d * 0.79, d * 0.79, 0.3 + i * 0.03), cf * CF(0, 0, 0.12) * ANG(0, 0, rad(i * 30)), COR.noite)
		bloco(pai, "Estrela", V(d * 0.68, d * 0.68, 0.4 + i * 0.03), cf * ANG(0, 0, rad(i * 30)), cor)
	end
	local g, p = P.placa(pai, "EstrelaTexto", d * 0.8, d * 0.56, cf * CF(0, 0, -0.3) * ANG(0, 0, rad(8)), cor, pps, 0.05)
	p.Transparency = 1
	Modelos.texto(g, texto, 0.5, 0.5, 1, 1, corTexto)
end
-- Listras diagonais de obra numa faixa da interface
function P.zebra(gui: Instance, x: number, y: number, w: number, h: number)
	local f = Modelos.quadro(gui, x, y, w, h, COR.branco)
	local g = Instance.new("UIGradient")
	local pontos = {}
	for i = 0, 8 do
		local cor = if i % 2 == 0 then COR.amarelo else COR.preto
		table.insert(pontos, ColorSequenceKeypoint.new(if i == 0 then 0 else i / 9 + 0.001, cor))
		table.insert(pontos, ColorSequenceKeypoint.new((i + 1) / 9, cor))
	end
	g.Color = ColorSequence.new(pontos)
	g.Rotation = 30
	g.Parent = f
end
-- Toldo listrado: desce de y para y - queda, avançando `prof` para -Z do cf. cf = meio da borda presa na parede.
function P.toldo(pai: Instance, cf: CFrame, larg: number, prof: number, queda: number, n: number, corA: Color3, corB: Color3)
	local passo = larg / n
	local comp = math.sqrt(prof * prof + queda * queda)
	local inclina = CF(0, -queda / 2, -prof / 2) * ANG(-math.atan2(queda, prof), 0, 0)
	for i = 0, n - 1 do
		local cor = if i % 2 == 0 then corA else corB
		local x = -larg / 2 + (i + 0.5) * passo
		bloco(pai, "Toldo", V(passo, 0.2, comp), cf * CF(x, 0, 0) * inclina, cor, { mat = Enum.Material.Fabric, sombra = true })
		Modelos.cil(pai, "Babado", passo, 0.2, cf * CF(x, -queda - 0.05, -prof) * ANG(rad(90), 0, 0), cor, { mat = Enum.Material.Fabric })
	end
end
-- Haste entre dois pontos
function P.barra(pai: Instance, nome: string, a: Vector3, b: Vector3, diam: number, cor: Color3, op: Modelos.Op?): Part
	local d = b - a
	local lado = if math.abs(d.Unit.Y) > 0.99 then V(1, 0, 0) else V(0, 1, 0)
	return Modelos.cil(pai, nome, diam, d.Magnitude, CFrame.lookAt(a + d / 2, b, lado) * ANG(rad(90), 0, 0), cor, op)
end
-- Coloca um modelo pronto como enfeite fixo
function P.enfeite(pai: Instance, m: Model, cf: CFrame): Model
	m:PivotTo(cf)
	Modelos.fixar(m)
	m.Parent = pai
	return m
end
function P.lampada(pai: Instance, nome: string, d: number, cf: CFrame, cor: Color3): Part
	return bola(pai, nome, d, cf, cor, { mat = Enum.Material.Neon })
end
return P
