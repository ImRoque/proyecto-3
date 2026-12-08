#!/usr/bin/env bash
# Comprueba por el gateway que el sistema levantado responde de punta a punta.
# La usa el CI; en local: docker compose up -d --build && bash scripts/prueba_integracion.sh
# Variable opcional: GATEWAY_URL (por defecto http://localhost:8080).
set -euo pipefail

GATEWAY_URL="${GATEWAY_URL:-http://localhost:8080}"

# Falla si la respuesta no es 2xx y muestra el cuerpo.
pedir() {
  curl --silent --show-error --fail-with-body --max-time 15 "$@"
  echo
}

# UUID v4 para Idempotency-Key, sin depender de uuidgen ni python.
uuid4() {
  printf '%04x%04x-%04x-4%03x-%04x-%04x%04x%04x'     $RANDOM $RANDOM $RANDOM $((RANDOM & 0x0fff)) $(((RANDOM & 0x3fff) | 0x8000))     $RANDOM $RANDOM $RANDOM
}

for servicio in catalogo pedidos recomendar asistente; do
  echo "== Esperando $servicio"
  curl --silent --fail --retry 30 --retry-delay 2 --retry-all-errors --max-time 5 \
    "$GATEWAY_URL/api/$servicio/health/"
  echo
done

echo "== Catálogo: productos"
pedir "$GATEWAY_URL/api/catalogo/productos/"

echo "== Recomendación"
pedir -X POST "$GATEWAY_URL/api/recomendar/" -H 'Content-Type: application/json' \
  --data '{"peso_kg": 3.5, "distancia_km": 6, "urgente": false, "dimensiones_cm": {"largo": 30, "ancho": 20, "alto": 15}}'

echo "== Registrar un pedido (pedidos consulta a catalogo)"
fecha_limite="$(date -d '+30 days' +%F)"
respuesta="$(pedir -X POST "$GATEWAY_URL/api/pedidos/" -H 'Content-Type: application/json' \
  -H "Idempotency-Key: $(uuid4)" \
  --data "{\"origen\": \"Av. Juarez 100, Guadalajara\", \"destino\": \"Calle Hidalgo 25, Zapopan\",
    \"distancia_km\": 8.5, \"peso_kg\": 2.3,
    \"dimensiones_cm\": {\"largo\": 30, \"ancho\": 20, \"alto\": 15},
    \"urgente\": false, \"seguro\": true, \"fecha_limite\": \"$fecha_limite\",
    \"medio\": \"motocicleta\", \"tipo_servicio\": \"express\"}")" || { echo "$respuesta"; exit 1; }
echo "$respuesta"
folio="$(grep -o '"folio": *"[^"]*"' <<<"$respuesta" | sed 's/.*"\([^"]*\)"$/\1/')"

echo "== Asistente: rastrear el pedido (usa pedidos)"
pedir -X POST "$GATEWAY_URL/api/asistente/" -H 'Content-Type: application/json' \
  --data "{\"mensaje\": \"Donde esta mi pedido $folio?\"}"

echo "Integración correcta."
