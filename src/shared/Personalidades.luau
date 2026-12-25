-- Quem entra no mercado: números de comportamento (servidor), jeito de andar (cliente) e falas.
-- vel = studs/s; itens = {mín, máx}; lote = quantos iguais de cada vez; paciencia = segundos até explodir na fila;
-- espera = segundos diante da prateleira vazia; olhar/pegar = tempo de escolha e de cada unidade;
-- escorrega = chance de cair ao pisar numa poça; paga = multiplicador da conta; arte = intervalo entre as artes que apronta.
-- andar: amplitude da perna e do braço (rad), gingado (rad), pulo (studs), inclinação para a frente (rad).
export type Tipo = {
	nome: string, peso: number, vel: number, itens: { number }, lote: number?, paciencia: number, espera: number,
	olhar: { number }, pegar: number, escorrega: number, paga: number, pagamento: string, arte: { number },
	andar: { perna: number, braco: number, gingado: number, pulo: number, inclina: number },
	falas: { [string]: { string } },
}
local M = {}
M.tipos = {
	apressado = {
		nome = "Apressado", peso = 14, vel = 14.5, itens = { 1, 3 }, paciencia = 34, espera = 5, olhar = { 0.3, 0.8 }, pegar = 0.35,
		escorrega = 0.85, paga = 1, pagamento = "cartao", arte = { 0.2, 0.2 },
		andar = { perna = 0.95, braco = 1.1, gingado = 0.05, pulo = 0.3, inclina = 0.22 },
		falas = {
			papo = {
				"Tô atrasado desde 2019!", "Licença, é urgente!", "Estacionei em fila dupla!", "Deixei o feijão no fogo!",
				"Cinco minutos! CINCO!", "Depois eu respiro!", "Vim correndo e vou correndo!", "Minha carona tá buzinando!",
				"A reunião já começou. Sou eu que apresento.", "Correr no mercado é cardio!",
			},
			fila = {
				"Dá pra bipar em 2x?", "Já era pra eu ter saído!", "Isso é fila ou é museu?", "Meu ônibus sai em 40 segundos!",
				"Pode jogar tudo na sacola!", "Alguém me empresta um lugar?", "Eu envelheci dois meses aqui!", "Pago o dobro pela pressa! Mentira.",
			},
			tromba = {
				"Foi mal, foi mal, foi mal!", "LICENÇAAA!", "Não freei a tempo!", "Desculpa! Tchau!",
				"Tava no meu ponto cego!", "O seguro cobre!", "Bi-bi! BI-BI!", "Depois a gente conversa!",
			},
		},
	},
	indeciso = {
		nome = "Indeciso", peso = 12, vel = 8, itens = { 2, 3 }, paciencia = 60, espera = 10, olhar = { 1.6, 3.2 }, pegar = 0.8,
		escorrega = 0.4, paga = 1, pagamento = "dinheiro", arte = { 7, 11 },
		andar = { perna = 0.55, braco = 0.35, gingado = 0.09, pulo = 0.1, inclina = 0.02 },
		falas = {
			papo = {
				"Levo? Não levo? Levo. Não levo.", "E se o outro for melhor?", "Vou dar só mais uma volta...", "Tava decidido. Não tô mais.",
				"Deixa eu ligar pra minha mãe.", "Talvez. Definitivamente talvez.", "Vou pensar no próximo corredor.", "Qual combina com terça-feira?",
				"Minha lista tem três listas.",
			},
			fila = {
				"Será que eu precisava disso?", "A outra fila parece mais feliz.", "Débito ou crédito? Que pergunta difícil...", "Ainda dá tempo de desistir?",
				"Entrei na fila. Acho. Entrei?", "Vou ficar. Ou vou. Fico.", "E se eu devolver tudo?", "Sacola grande ou pequena? Socorro.",
			},
			devolve = {
				"Não. Melhor não.", "Não é você, sou eu.", "Fica aqui, é mais feliz.", "Vou deixar aqui. Ninguém viu.",
				"Não combina com a minha cozinha.", "Esse me olhou estranho.", "Volta pra casa, amiguinho.", "A gente quer coisas diferentes.",
			},
			esqueci = {
				"Esqueci uma coisa! Acho!", "Segura meu lugar! Ou não segura!", "Mudei de ideia na boca do caixa!", "Peraí, lembrei de uma dúvida!",
				"Vou lá trocar a cor do pacote!", "Já volto! Provavelmente!", "Não era esse, era o outro!", "Faltou o principal: certeza!",
			},
		},
	},
	impaciente = {
		nome = "Impaciente", peso = 12, vel = 10, itens = { 2, 4 }, paciencia = 30, espera = 6, olhar = { 0.6, 1.4 }, pegar = 0.5,
		escorrega = 0.5, paga = 1, pagamento = "dinheiro", arte = { 4, 6 },
		andar = { perna = 0.8, braco = 0.7, gingado = 0.16, pulo = 0.12, inclina = 0.12 },
		falas = {
			papo = {
				"Isso aqui já foi melhor!", "Cadê o gerente?", "Eu tenho MAIS o que fazer!", "Vou reclamar na internet!",
				"No outro mercado tem massagem!", "Uma estrela! UMA!", "Tô contando até três...", "Que demora é essa?",
				"Meu relógio tá até suando!",
			},
			fila = {
				"BIPA, CRIATURA!", "Abre outro caixa!", "Vou fazer aniversário aqui!", "Tô criando raiz!",
				"Se eu fosse iogurte, tinha vencido!", "Um... dois... dois e meio...", "Meu cabelo cresceu nessa fila!", "Essa fila tem CEP?",
			},
			fura = {
				"É só uma coisinha!", "Eu tava aqui antes. Em espírito.", "Licença, prioridade emocional!", "Finge que não me viu!",
				"Meu lugar é esse aqui ó!", "Rapidinho, nem dói!", "Tenho hora no dentista. De ontem.", "Quem piscou perdeu!",
			},
		},
	},
	comprador = {
		nome = "Compra do Mês", peso = 11, vel = 8, itens = { 6, 9 }, lote = 3, paciencia = 75, espera = 9, olhar = { 0.5, 1.2 }, pegar = 0.45,
		escorrega = 0.5, paga = 1, pagamento = "cartao", arte = { 8, 12 },
		andar = { perna = 0.6, braco = 0.2, gingado = 0.17, pulo = 0.08, inclina = -0.05 },
		falas = {
			papo = {
				"É a compra do mês, meu amor!", "Tá barato? Leva dez.", "A família é grande. E come.", "Isso é só o café da manhã.",
				"Leva dois, vai que um é tímido.", "Cabe. Sempre cabe.", "Vou precisar de um caminhão.", "Promoção é meu esporte.",
				"Óculos escuros: não vejo o preço!",
			},
			fila = {
				"É tudo junto, tá?", "Pode ir bipando, eu trouxe lanche.", "Espero que tenha bobina no caixa!", "Ninguém olha pra minha torre, por favor.",
				"Isso é pouco, viu? Tô de dieta.", "Tem desconto por tonelada?", "Vou parcelar em vidas.", "A torre tá firme. Eu é que não.",
			},
			maisum = {
				"Já que eu tô aqui...", "Só mais esse. E esse.", "Opa, esse tava me chamando!", "Vai que acaba, né?",
				"Esse é pro cachorro da vizinha.", "Não preciso, mas ele precisa de mim.", "Nunca se sabe!", "Esse é de sobremesa da sobremesa.",
			},
		},
	},
	distraido = {
		nome = "Distraído", peso = 12, vel = 6.5, itens = { 2, 4 }, paciencia = 70, espera = 12, olhar = { 1.5, 3 }, pegar = 0.9,
		escorrega = 1, paga = 1, pagamento = "dinheiro", arte = { 6, 9 },
		andar = { perna = 0.5, braco = 0.4, gingado = 0.12, pulo = 0.05, inclina = 0.06 },
		falas = {
			papo = {
				"Haha! Manda mais uma.", "Tô no mercado... eu acho.", "Sem sinal no corredor 3!", "Deixa eu postar esse feijão.",
				"Onde eu tava mesmo?", "Vou mandar um áudio de 7 minutos.", "Tô chegando! (não tô)", "Bateria 2%. Eu também.",
				"Só vou ver mais um vídeo...", "Curti a prateleira. Curti mesmo.",
			},
			fila = {
				"Já é minha vez? Do quê?", "Achei que era a fila do banco.", "Peraí, tô na última fase!", "Alguém me avisa quando andar?",
				"Kkkkkk. Desculpa, é o grupo.", "Vim comprar carregador. Peguei arroz.", "Tô na fila! Manda foto da fila aí.", "Nem vi o tempo passar. Nem o preço.",
			},
			derruba = {
				"Isso já tava assim.", "Não fui eu, foi o 5G.", "Caiu? Aqui não caiu nada. Alô?", "Ops. Filtro resolve.",
				"Depois eu vejo isso.", "Foi o algoritmo.", "Peraí que caiu a ligação. E a prateleira.", "Quem botou uma prateleira aqui?",
			},
			derrama = {
				"Eita, meu refri!", "Choveu aqui dentro?", "Isso não é meu. Era meu.", "Alguém passa um pano na minha vida?",
				"Derramei? Nem senti.", "Gente, fiz um laguinho!", "O copo tava com o fundo aberto. Eu também.", "Foi hidratação do piso.",
			},
		},
	},
	exigente = {
		nome = "Exigente", peso = 10, vel = 8.5, itens = { 2, 4 }, paciencia = 48, espera = 8, olhar = { 1, 2 }, pegar = 0.7,
		escorrega = 0.3, paga = 1.6, pagamento = "cartao", arte = { 9, 13 },
		andar = { perna = 0.5, braco = 0.3, gingado = 0.05, pulo = 0.04, inclina = -0.08 },
		falas = {
			papo = {
				"Esse piso já viu dias melhores.", "Quero o rótulo alinhado.", "Isso é arroz ou é descaso?", "Meu paladar tem diploma.",
				"Só aceito banana simétrica.", "Nota 6. Sendo generosa.", "Meu cachorro merece mais.", "Passei o dedo. Vi pó. Anotei.",
				"Que iluminação... corajosa.",
			},
			fila = {
				"Existe fila VIP? Existia.", "Eu? Em pé? Com gente?", "Minha bolsa está cansada.", "Vou anotar cada segundo.",
				"Embrulhe com delicadeza e silêncio.", "Meu cachorro não gosta de esperar.", "Em Paris a fila vem até você.", "Alguém me abane, por favor.",
			},
			pedindo = {
				"Traga: {produto}. Por gentileza. JÁ.", "Eu não procuro. Eu recebo. {produto}!", "{produto}, e de respeito, por favor.", "Quem serve {produto} aqui?",
				"Onde esconderam {produto}?", "Quero {produto}. Do fundo da prateleira!", "{produto}. Repito: {produto}.", "Meu reino por {produto}!",
			},
			entregue = {
				"Finalmente, civilização!", "Aceitável. Bastante aceitável.", "Viu? Não doeu.", "Vou citar você no meu diário.",
				"Excelente. Quase sorri.", "Você tem futuro. Talvez.", "Até o cachorro aprovou.", "Isso sim é serviço!",
			},
		},
	},
	maluco = {
		nome = "Maluco", peso = 10, vel = 9, itens = { 2, 5 }, paciencia = 85, espera = 8, olhar = { 0.5, 2 }, pegar = 0.5,
		escorrega = 0.6, paga = 1.2, pagamento = "dinheiro", arte = { 8, 12 },
		andar = { perna = 0.9, braco = 1.4, gingado = 0.2, pulo = 0.55, inclina = -0.1 },
		falas = {
			papo = {
				"Vocês vendem silêncio?", "Tem leite de dragão? Desnatado?", "Meia dúzia de segunda-feira, por favor.", "A banana me contou tudo.",
				"Quanto custa o teto?", "Procuro um sapato sabor uva.", "Shhh... as latas estão ouvindo.", "Esse carrinho sabe o que fez.",
				"Tem vento em pó?", "Eu já fui um liquidificador.", "Quero devolver uma terça-feira.", "Meu pato tem conta aqui.",
			},
			fila = {
				"Essa fila é uma centopeia tímida.", "O caixa é meu primo de outra dimensão.", "Vou pagar com três danças.", "Eu sou o último? Sou o primeiro ao contrário!",
				"A panela é pra captar ofertas.", "Meu pato vai na frente.", "Fila boa! Vou levar uma pra casa.", "Bip é o nome do meu gato.",
			},
			danca = {
				"É A MINHA MÚSICA!", "Ninguém dança sozinho!", "Olha o passinho da gôndola!", "O biscoito pediu, eu dancei!",
				"Cinco, seis, sete, ARROZ!", "Solta o som, Dona Oferta!", "O pato conduz!", "Quem para vira estátua!",
			},
		},
	},
	vovo = {
		nome = "Vovó", peso = 10, vel = 5.6, itens = { 2, 4 }, paciencia = 110, espera = 16, olhar = { 1.5, 3 }, pegar = 1.1,
		escorrega = 0.15, paga = 1, pagamento = "moedas", arte = { 8, 12 },
		andar = { perna = 0.5, braco = 0.25, gingado = 0.12, pulo = 0.04, inclina = 0.2 },
		falas = {
			papo = {
				"No meu tempo era um cruzeiro.", "Você tá tão magrinho!", "Trouxe sacolinha de casa.", "Ô, meu bem, lê isso pra mim?",
				"Esse feijão dá um caldo!", "Devagar se chega na promoção.", "Ai, minhas cadeiras!", "Eu vi esse mercado nascer.",
				"Vou fazer um bolinho, quer?", "Meu joelho disse que vai chover.",
			},
			fila = {
				"Tenho todo o tempo do mundo, benzinho.", "Quem tá na frente? É gente boa?", "Fila boa é fila com conversa.", "Deixa eu contar as moedinhas...",
				"Conheci meu marido numa fila.", "Alguém quer uma balinha de menta?", "Tô bem em pé, a bengala é charme.", "Já bordei um pano nessa fila.",
			},
			conversa = {
				"Você é filho de quem?", "Parece o meu neto! O bonito.", "Já almoçou, minha flor?", "Deixa eu te contar do meu joelho...",
				"Olha a foto do meu gato!", "Esse casaco é fininho, hein!", "Conheci sua avó num baile!", "Come direito, criatura!",
			},
			moedas = {
				"Peraí que eu tenho trocado...", "Uma moedinha... duas moedinhas...", "Essa aqui é de 1994, vale?", "Tá no fundo da bolsa, meu bem.",
				"Achei uma bala. Serve?", "Cadê meus óculos? Ah, no rosto.", "Conta comigo, meu anjo!", "Essa eu ganhei no bingo.",
			},
		},
	},
	turista = {
		nome = "Turista", peso = 6, vel = 8.5, itens = { 1, 3 }, paciencia = 55, espera = 8, olhar = { 1, 2 }, pegar = 0.6,
		escorrega = 0.5, paga = 1.3, pagamento = "nota", arte = { 5, 8 },
		andar = { perna = 0.65, braco = 0.5, gingado = 0.1, pulo = 0.2, inclina = 0 },
		falas = {
			papo = {
				"Que lindo! Um carrinho!", "Foto! Foto com o feijão!", "Isto é típico? Muito típico!", "Onde fica a praia?",
				"Bom dia! Boa noite! Obrigado!", "Melhor museu da viagem!", "O mapa diz: aqui tem cultura.", "Uau! Arroz de verdade!",
				"Vou levar de lembrança!", "Selfie com o gerente?",
			},
			fila = {
				"Que fila linda! Histórica!", "É aqui que embarca?", "Fila para foto? Eu entro!", "No meu país a fila é redonda.",
				"Aceita cartão-postal?", "Moço, isto é a roda-gigante?", "Vou contar disso em casa!", "Quanto custa a experiência?",
			},
			foto = {
				"Digam XIIIS!", "Mais uma! Com a geladeira!", "Ninguém respira! Clique!", "Olha o passarinho! Digo, a galinha!",
				"Essa vai pra parede!", "Segura essa pose, sabão!", "Luz perfeita nesse freezer!", "Clique! Ficou tremida. Adorei!",
			},
		},
	},
	-- Só entra pela mão do Caos (S.Clientes.ladrao).
	ninja = {
		nome = "Ninja Suspeito", peso = 0, vel = 9.5, itens = { 5, 8 }, lote = 8, paciencia = 90, espera = 2, olhar = { 1, 1.8 }, pegar = 0.24,
		escorrega = 0.35, paga = 0, pagamento = "nunca", arte = { 3, 5 },
		andar = { perna = 0.85, braco = 0.3, gingado = 0.06, pulo = 0.1, inclina = 0.25 },
		falas = {
			papo = {
				"Eu não estou aqui.", "Sou apenas uma planta.", "Ninja? Que ninja?", "Passos de algodão...",
				"Cliente comum fazendo coisas comuns.", "Silêncio, sapato!", "Isso no meu bolso é saudade.", "O alho-poró é decorativo.",
			},
			foge = {
				"FUI!", "Bomba de fumaça! ...esqueci a bomba.", "Nunca me pegarão! Acho!", "Promoção de 100%!",
				"Compre um, leve TODOS!", "Pago na próxima vida!", "É emprestado!", "As sombras me chamam!",
			},
			preso = {
				"Eu ia pagar, juro!", "Eu tropecei nesses produtos!", "Minha mãe não pode saber!", "Isso é fantasia, eu sou contador!",
				"Caíram no meu colo!", "Foi meu irmão gêmeo!", "Tava testando a segurança. Nota 10!", "Devolvo tudo! Até a dignidade!",
			},
		},
	},
} :: { [string]: Tipo }

-- Contextos comuns a todo mundo. {produto} vira o nome do produto.
M.falas = {
	entrada = {
		"Cheguei! Cadê o tapete vermelho?", "Ar-condicionado! Já valeu!", "Só vim dar uma olhadinha.", "Hoje eu gasto pouco. Hoje sim.",
		"Esqueci a lista em casa.", "Que cheirinho de promoção!", "Cadê os carrinhos que andam reto?", "Vim por um item. Um.",
	},
	vazia = {
		"Cadê {produto}?!", "Prateleira fitness, hein?", "Tão vendendo ar agora?", "Alô, reposição?", "Nem um pra contar história!",
		"Que vazio... igual à minha geladeira.", "Vim só por isso, acredita?", "Acabou ou tá de folga?", "Vou esperar. Um pouquinho.",
	},
	desiste = {
		"Quer saber? Deixa.", "Vou fazer sem mesmo.", "Nem queria tanto. (queria)", "Miojo de novo, então.",
		"Vou plantar, é mais rápido.", "Risca da lista. Com raiva.", "Meu jantar acabou aqui.", "Fica pra próxima vida.",
	},
	chegou = {
		"Aí sim! Chegou!", "Fresquinho da caixa!", "Saiu do forno da logística!", "Milagre da reposição!",
		"Agora vai!", "Obrigado, herói de avental!", "Peguei antes de todo mundo!", "Valeu a espera!",
	},
	fila = {
		"Fila é ótimo pra pensar na vida.", "Escolhi a fila errada. Sempre.", "A outra fila anda mais!", "Vou ler esse chiclete inteiro.",
		"Quem é o último? Sou eu?", "Anda, anda, anda...", "Já somos quase uma família aqui.", "Será que dá tempo de um cochilo?",
	},
	bravo = {
		"CHEGA! Vou comer em casa!", "Perderam um cliente! E um amigo!", "Nunca mais! Até sexta!", "Vou abrir meu próprio mercado!",
		"Zero estrelas! ZERO!", "Meu tempo vale ouro! Ou bronze!", "Vou contar pro grupo da família!", "Fiquem com tudo! TUDO!",
	},
	nada = {
		"Vim, vi e não tinha.", "Saio como entrei: com fome.", "Passeio bonito. Compra, nenhuma.", "Mercado conceitual, entendi.",
		"Levo só a lembrança.", "Volto quando tiver mercado.", "Nem a sacola eu usei.", "Pelo menos andei bastante.",
	},
	pago = {
		"Obrigado! Volto já já!", "Que atendimento, hein!", "Cinco estrelas e um abraço!", "Economizei! Gastando!",
		"Não precisa de sacola, tenho cabeça!", "Dona Oferta, te amo!", "Melhor parte do meu dia!", "Rápido que só pastel de feira!",
	},
	escorrega = {
		"AAAH! Meu cóccix!", "Tô bem! Tô bem! Não tô bem!", "Quem encerou o mundo?!", "Foi de propósito. É arte.",
		"Nota do tombo: 9,5!", "Ninguém viu, né?", "O chão tava com saudade!", "Vou morar aqui embaixo.",
	},
	quase = {
		"Opa! Quase!", "Tem uma lagoa no corredor!", "Alguém chama o rodo!", "Poça detectada. Desviando.",
		"Isso é água ou é destino?", "Pulei! Nota 10!", "Cuidado, piso traiçoeiro!", "Hoje não, poça!",
	},
	tromba = {
		"Ei! Olha por onde corre!", "Meu ombro tinha dono!", "Anotou a placa?", "Isso é mercado, não é pista!",
		"Dá seta, pelo menos!", "Falta! Cadê o juiz?", "Eu tava parado!", "Meu iogurte interior azedou!",
	},
	susto = {
		"CORRE!", "SALVEM AS BANANAS!", "Isso tá na promoção?!", "Eu só queria leite!",
		"AAAAAAAH!", "Mãe! MÃÃÃE!", "Não vim vestido pra isso!", "SAI, SAI, SAI!",
	},
	apagao = {
		"Quem apagou a luz?!", "É festa surpresa?", "Eu paguei a conta, juro!", "Pisaram no meu pé!",
		"Agora sim, clima romântico.", "Não vejo nada! Nem o preço!", "Alguém segura a minha mão?", "Se eu sumir, foi o escuro.",
	},
	luz = {
		"ÊÊÊÊÊÊ!", "Voltou! Fecha a geladeira!", "Luz! Que invenção boa!", "Ué, quem é você na minha mão?",
		"Tava me acostumando.", "AÊÊÊ! Palmas pro fio!", "Eu vejo! EU VEJO!", "Não olhem pra mim. Eu gritei.",
	},
	galinha = {
		"Isso é uma galinha?!", "O frango tá MUITO fresco.", "Ela tá me encarando.", "Có? Có pra você também.",
		"Galinha solta, preço preso!", "Será que ela aceita cartão?", "Ela furou a fila!", "Moça, seu frango fugiu!",
	},
	perdido = {
		"Acho que já passei por aqui.", "Onde é a saída? E a entrada?", "Esse corredor não acaba nunca!", "Meu mapa é de outro mercado.",
		"Socorro, tô dando voltas!", "Eu moro aqui agora?", "Alguém viu meu carrinho? E eu?", "Se eu sumir, fica com meu pão.",
	},
	ajudado = {
		"Ah, era só virar!", "Você é um GPS de avental!", "Nunca estive perdido. Obrigado.", "Achei! Quer dizer, você achou.",
		"Que orientação! Que sinal!", "Meu herói de crachá!", "Pronto, sei onde estou. Acho.", "Vou te dar cinco estrelas na vida!",
	},
	acheiSo = {
		"Ah, ali! Sempre esteve ali.", "Achei sozinho! Bati palma.", "Segui o cheiro do pão.", "Perguntei pro sabão. Ele sabia.",
		"Não preciso de ninguém! Quase.", "Era atrás de mim o tempo todo.", "Me achei! Oi, eu!", "Virei à esquerda na vida.",
	},
	aham = {
		"Aham... aham...", "Nossa, que coisa, né?", "Uhum. Sei.", "Que gracinha o gatinho!",
		"Jura? E o joelho?", "Não me diga!", "Preciso ir, dona... não? Tá.", "Que história comprida! Digo, bonita!",
	},
	furado = {
		"Ei! Olha a fila!", "Eu VI isso, hein!", "A fila começa lá atrás!", "Cara de pau! Peroba pura!",
		"FURA-FILA! FURA-FILA!", "Minha avó tá atrás de mim!", "Eu respeitei a fila! EU!", "Vou fingir que não doeu.",
	},
	danca = {
		"Eu nem sei dançar!", "Meu pé foi sozinho!", "Baile no corredor!", "É contagioso!",
		"Joga a sacola pro alto!", "Quem tá olhando? TODO MUNDO!", "Um, dois, prateleira!", "Dancei, logo não reclamo!",
	},
	correria = {
		"PROMOÇÃO! SAI DA FRENTE!", "É MEU! É MEU!", "Nem preciso, mas QUERO!", "Últimas unidades! EU OUVI!",
		"{produto} EM OFERTA!", "Larguei tudo por isso!", "Cotovelo é permitido?", "CORRE QUE ACABA!",
	},
	caixaAbriu = {
		"Abriu o outro caixa! CORRE!", "É a minha chance!", "Eu vi primeiro!", "Caixa livre! LIVRE!",
		"Hoje é meu dia!", "Ninguém se mexe! Só eu!", "Tchau, fila velha!", "Troquei de fila e de vida!",
	},
	caixaFechou = {
		"Ué, fechou? Fechou?!", "Cadê a pessoa do caixa?", "Me abandonaram com o leite!", "Alô? Tem alguém aí?",
		"Era uma miragem o caixa?", "Tava tão pertinho...", "Vou bipar sozinho! Piiip!", "Lá vou eu de novo.",
	},
	lento = {
		"Hoje ainda?", "O bipe tá de férias?", "Quer que eu bipe?", "Meu sorvete virou sopa!",
		"Pode ir, eu espero. Ou não.", "Tá difícil aí?", "Já decorei o preço do chiclete.", "Bip? Bip? BIP!",
	},
	trocoMenos = {
		"Opa, opa, opa. Conta de novo.", "Tá faltando troco aí!", "Minha calculadora discorda!", "Faltou uma moedinha, hein!",
		"Matemática é difícil, né?", "Meu bolso sentiu a falta!", "Esse troco encolheu?", "Eu contei nos dedos! Nos dois!",
	},
	trocoMais = {
		"Fiquei rico! Obrigado!", "Não vou falar nada... tchau!", "Veio certinho! Certíssimo! TCHAU!", "Melhor investimento do ano!",
		"Esse mercado é uma mãe!", "Compro e ainda ganho!", "Vou voltar todo dia!", "Guardo segredo se você guardar.",
	},
	maquina = {
		"A máquina me ofendeu!", "Eu ENSAQUEI, criatura!", "Ela não vai com a minha cara.", "Moça de lata, colabora!",
		"Que item inesperado? É ARROZ!", "Ela disse 'aguarde'. Com deboche.", "Quem ensinou grosseria pra ela?", "Socorro, ela travou. De novo.",
	},
	cartao = {
		"No débito! Eu acho!", "Aproxima que é moderno!", "A senha é minha idade. A verdadeira.", "Passa na fé!",
		"Crédito. Muito crédito.", "Cuidado que o cartão tá cansado.", "Aproximei. Bipou. Chorei.", "Pode parcelar o chiclete?",
	},
} :: { [string]: { string } }

local rng = Random.new()
local ultima: { [any]: number } = {} -- por lista: evita repetir a mesma fala em seguida
-- Sorteia uma fala: a do tipo tem preferência; sem fala própria, usa a do contexto comum.
function M.fala(tipo: string, contexto: string, produto: string?): string
	local propria = M.tipos[tipo].falas[contexto]
	local comum = M.falas[contexto]
	local lista = if propria and (not comum or rng:NextNumber() < 0.75) then propria else comum
	local i = rng:NextInteger(1, #lista)
	if i == ultima[lista] then
		i = i % #lista + 1
	end
	ultima[lista] = i
	return (string.gsub(lista[i], "{produto}", produto or ""))
end
return M
