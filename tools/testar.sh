#!/usr/bin/env bash
# Assa o mapa, monta o place e roda as suítes no simulador Roblox (tests/motor), em paralelo.
#   tools/testar.sh                      tudo
#   tools/testar.sh persistencia         só uma suíte ("integracao caos" entre aspas escolhe a parte)
#   FILTRO="trecho" tools/testar.sh ...  só os testes cujo nome contém o trecho
#   DETALHE=1 tools/testar.sh ...        lista cada teste com o tempo
# Código de saída 0 só se tudo passou.
set -u
cd "$(dirname "$0")/.."
PATH="$PATH:/root/tools/bin:$HOME/.rokit/bin:$HOME/.aftman/bin"
command -v lune >/dev/null && command -v rojo >/dev/null || { echo "instale lune e rojo" >&2; exit 2; }
# Sem ASLR a ordem de iteração de tabelas com chave Instance se repete: falha reproduzível.
FIXO=""; setarch -R true 2>/dev/null && FIXO="setarch -R"

TMP="$(mktemp -d)"; trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$TMP"' EXIT
export LUGAR="$TMP/teste.rbxl"
# só reassa se o construtor, os modelos ou o layout mudaram: senão cada teste sujaria o git
if [ ! -f assets/Mercado.rbxm ] || [ -n "$(find src/world src/shared tools/assar.luau -newer assets/Mercado.rbxm -print -quit)" ]; then
	lune run tools/assar.luau >"$TMP/assar" 2>&1 || { echo "FALHOU ao assar o mapa"; cat "$TMP/assar"; exit 1; }
	touch assets/Mercado.rbxm
fi
rojo build default.project.json -o "$LUGAR" >"$TMP/rojo" 2>&1 || { echo "FALHOU no rojo build"; cat "$TMP/rojo"; exit 1; }

if [ $# -gt 0 ]; then SUITES=("$@"); else
	# das mais longas para as mais curtas: os processos terminam juntos
	SUITES=("integracao teclado" "integracao celular" "integracao turno" "integracao reacao" "integracao vazamento" "integracao caos" "integracao turnos" "seguranca"
		"integracao saidas" "integracao carrinho" "integracao interface" "persistencia" "integracao mapa" "motor/estatico" "motor/autoteste")
fi
INICIO=$SECONDS; PIDS=(); I=0
for s in "${SUITES[@]}"; do
	while [ "$(jobs -rp | wc -l)" -ge "${PARALELO:-4}" ]; do wait -n; done
	# shellcheck disable=SC2086
	timeout "${LIMITE:-240}" $FIXO lune run tests/$s >"$TMP/$I" 2>&1 &
	PIDS+=($!); I=$((I + 1))
done
RUIM=0; I=0
for p in "${PIDS[@]}"; do
	wait "$p"; c=$?
	cat "$TMP/$I"
	[ $c -eq 124 ] && echo "FALHOU ${SUITES[$I]}: passou de ${LIMITE:-240} s (laço infinito?)"
	[ $c -ne 0 ] && RUIM=$((RUIM + 1))
	I=$((I + 1))
done
echo "— $((I - RUIM)) de $I suítes passaram em $((SECONDS - INICIO)) s"
[ $RUIM -eq 0 ]
