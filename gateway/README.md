# gateway

**Propósito:** punto único de entrada para los clientes web y móvil. Flutter solo conoce
esta dirección, nunca las internas de los servicios.

**Tecnología:** nginx 1.27 (imagen `nginx:1.27-alpine`). Configuración en la plantilla
[`nginx.conf.template`](nginx.conf.template): al arrancar, la imagen sustituye las variables
`<SERVICIO>_HOST` y `<SERVICIO>_PORT` y escribe `/etc/nginx/nginx.conf`.
Es un proyecto Docker independiente ([`docker-compose.yml`](docker-compose.yml)):

```powershell
.\scripts\sistema.ps1 up gateway        # o: bash scripts/sistema.sh up gateway
```

## Enrutamiento

| Prefijo | Destino (variables del `.env`) | Por defecto |
|---|---|---|
| `/api/catalogo/` | `CATALOGO_HOST:CATALOGO_PORT` | `host.docker.internal:8001` |
| `/api/pedidos/` | `PEDIDOS_HOST:PEDIDOS_PORT` | `host.docker.internal:8002` |
| `/api/recomendar/` | `RECOMENDAR_HOST:RECOMENDAR_PORT` | `host.docker.internal:8003` |
| `/api/asistente/` | `ASISTENTE_HOST:ASISTENTE_PORT` | `host.docker.internal:8004` |
| cualquier otra ruta | `404 {"error": "ruta_no_encontrada", ...}` | |

`host.docker.internal` es la computadora donde corre el gateway. Si un servicio corre en otra
computadora, pon su IP en `<SERVICIO>_HOST` y vuelve a correr `up gateway` para que la lea
(ver [infra/README.md](../infra/README.md#varias-computadoras)). Usa IPs o nombres que siempre
se puedan resolver: nginx resuelve cada dirección al arrancar y no inicia si una no existe.

El gateway conserva la ruta completa: `GET /api/pedidos/PQ-.../` llega igual a `pedidos`.
Se publica en el puerto `8080` del anfitrión (configurable con `GATEWAY_PORT` en `.env`).

## CORS

- `Access-Control-Allow-Origin: *` en todas las respuestas, incluidos los errores.
- Métodos: `GET, POST, PATCH, OPTIONS`. Encabezados: `Content-Type, Idempotency-Key`.
- El preflight `OPTIONS` lo responde el gateway con `204`, sin llegar al servicio.
- Si un servicio manda sus propios encabezados CORS, el gateway los ignora.

## Servicio no disponible

- Cada servicio es un `upstream` con `max_fails=0`: el gateway arranca aunque el servicio (o
  su computadora) esté apagado, nunca lo marca como caído y lo usa en la siguiente petición
  en cuanto vuelve a encenderse.
- Si el gateway no puede hablar con el servicio (apagado, sin red o sin respuesta a tiempo),
  **solo esa ruta** responde:

  ```
  HTTP/1.1 503
  {"error": "servicio_no_disponible", "detalle": "El servicio <servicio> no respondió"}
  ```

- Los `503` que genere el propio servicio (por ejemplo `modelo_no_disponible`) pasan sin cambios.

## Tiempos límite

| Parámetro | Valor |
|---|---|
| Conexión al servicio (`proxy_connect_timeout`) | 3 s |
| Envío de la solicitud (`proxy_send_timeout`) | 10 s |
| Lectura de la respuesta (`proxy_read_timeout`) | 10 s |

## Probar

```bash
curl -i http://localhost:8080/api/catalogo/health/
bash scripts/sistema.sh stop recomendar                # en la computadora que lo corre
curl -i http://localhost:8080/api/recomendar/health/   # 503
curl -i http://localhost:8080/api/pedidos/health/      # sigue en 200
bash scripts/sistema.sh start recomendar
```

Demo completa de fallo parcial: `./scripts/demo_fallo_parcial.sh` (ver
[docs/arquitectura.md](../docs/arquitectura.md#53-fallos-parciales), 5.3).

Validar la sintaxis sin levantar nada:

```bash
docker compose -f gateway/docker-compose.yml --env-file .env run --rm gateway nginx -t
```
