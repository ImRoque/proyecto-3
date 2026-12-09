#!/usr/bin/env bash
# =============================================================================
# sistema.sh — Maneja los servicios, cada uno como proyecto Docker independiente.
#
# Uso (desde cualquier carpeta del repositorio):
#   bash scripts/sistema.sh up                       # todo en esta computadora
#   bash scripts/sistema.sh up pedidos               # solo pedidos
#   bash scripts/sistema.sh up catalogo gateway      # varios
#   bash scripts/sistema.sh stop recomendar          # apagar uno (los demás siguen)
#   bash scripts/sistema.sh start recomendar         # volver a encenderlo
#   bash scripts/sistema.sh ps | logs | down [servicio ...]
#   bash scripts/sistema.sh apuntar pedidos=192.168.1.20 asistente=local   # dónde corre cada uno
#   bash scripts/sistema.sh apuntar todos=local                            # todo aquí
#   bash scripts/sistema.sh down -v pedidos          # apagar y BORRAR su base
#
# Servicios: catalogo recomendar pedidos asistente gateway.
# Lee el .env de la raíz. Equivalente en PowerShell: scripts/sistema.ps1
# =============================================================================
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TODOS="catalogo recomendar pedidos asistente gateway"

if [ $# -lt 1 ]; then
  sed -n '4,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit 1
fi

accion="$1"
shift

if [ "$accion" = apuntar ]; then
  [ -f "$RAIZ/.env" ] || { echo "Falta $RAIZ/.env" >&2; exit 1; }
  for arg in "$@"; do
    nombre="${arg%%=*}"; destino="${arg#*=}"
    [ "$nombre" != "$arg" ] || { echo "Usa servicio=ip o servicio=local (recibí: $arg)" >&2; exit 1; }
    [ "$destino" = local ] && destino=host.docker.internal
    if [ "$nombre" = todos ]; then lista="catalogo recomendar pedidos asistente"; else
      case " catalogo recomendar pedidos asistente " in
        *" $nombre "*) lista="$nombre" ;;
        *) echo "Servicio no válido: $nombre" >&2; exit 1 ;;
      esac
    fi
    for s in $lista; do
      sed -i "s|^${s^^}_HOST=.*|${s^^}_HOST=$destino|" "$RAIZ/.env"
    done
  done
  echo "Dónde está cada servicio (según .env):"
  grep -E '^(CATALOGO|PEDIDOS|RECOMENDAR|ASISTENTE)_HOST=' "$RAIZ/.env" | sed 's/^/  /'
  echo 'Vuelve a correr "up gateway" y "up" de quien llame al servicio que cambiaste.'
  exit 0
fi

servicios=()
opciones=()
for arg in "$@"; do
  case "$arg" in
    -*) opciones+=("$arg") ;;
    *)
      case " $TODOS " in
        *" $arg "*) servicios+=("$arg") ;;
        *) echo "Servicio no válido: $arg (usa: $TODOS)" >&2; exit 1 ;;
      esac
      ;;
  esac
done
if [ ${#servicios[@]} -eq 0 ]; then
  read -r -a servicios <<<"$TODOS"
fi

if [ ! -f "$RAIZ/.env" ]; then
  echo "Falta $RAIZ/.env. Créalo con: cp .env.example .env" >&2
  exit 1
fi

case "$accion" in
  up) opciones=(-d --build "${opciones[@]+"${opciones[@]}"}") ;;
  logs) opciones=(--tail 100 "${opciones[@]+"${opciones[@]}"}") ;;
  down | stop | start | restart | ps) ;;
  *) echo "Acción no válida: $accion (usa: up down stop start restart ps logs)" >&2; exit 1 ;;
esac

for s in "${servicios[@]}"; do
  if [ "$s" = gateway ]; then
    archivo="$RAIZ/gateway/docker-compose.yml"
  else
    archivo="$RAIZ/services/$s/docker-compose.yml"
  fi
  echo "== $accion $s"
  docker compose -f "$archivo" --env-file "$RAIZ/.env" "$accion" "${opciones[@]+"${opciones[@]}"}"
done
