# infra

**Propósito:** cómo se levantan los microservicios con Docker, en una computadora o repartidos
en varias.

## Un proyecto Docker por servicio

Cada servicio y el gateway son **proyectos Docker independientes**, cada uno con su propio
`docker-compose.yml`, su red y (los servicios) su propia base PostgreSQL:

| Proyecto | Archivo | Contenedores | Puerto publicado |
|---|---|---|---|
| `catalogo` | `services/catalogo/docker-compose.yml` | `catalogo`, `db` | `CATALOGO_PORT` (8001) |
| `pedidos` | `services/pedidos/docker-compose.yml` | `pedidos`, `db` | `PEDIDOS_PORT` (8002) |
| `recomendar` | `services/recomendar/docker-compose.yml` | `recomendar`, `db` | `RECOMENDAR_PORT` (8003) |
| `asistente` | `services/asistente/docker-compose.yml` | `asistente`, `db` | `ASISTENTE_PORT` (8004) |
| `gateway` | `gateway/docker-compose.yml` | `gateway` | `GATEWAY_PORT` (8080) |

Los proyectos no comparten red: se hablan por HTTP a través del puerto publicado de cada
servicio, usando la dirección `<SERVICIO>_HOST` del `.env`:

| Quién llama | A quién | Variables |
|---|---|---|
| `gateway` | los cuatro servicios | `<SERVICIO>_HOST` y `<SERVICIO>_PORT` |
| `pedidos` | `catalogo` | `CATALOGO_HOST`, `CATALOGO_PORT` |
| `asistente` | `pedidos` y `recomendar` | `PEDIDOS_HOST`, `PEDIDOS_PORT`, `RECOMENDAR_HOST`, `RECOMENDAR_PORT` |

`catalogo` y `recomendar` no llaman a nadie. La base de datos de cada servicio no se publica:
solo la ve su servicio.

`host.docker.internal` significa "esta misma computadora" (funciona en Windows, macOS y Linux
gracias a `extra_hosts: host-gateway`). Por eso, con el `.env` de ejemplo, todo funciona en
una sola computadora sin cambiar nada.

## Una sola computadora

Requisitos: Docker con Docker Compose v2. Desde la raíz del repositorio:

```powershell
Copy-Item .env.example .env      # y cambia las contraseñas
.\scripts\sistema.ps1 up
```

En Linux/macOS o Git Bash: `cp .env.example .env` y `bash scripts/sistema.sh up`.

El script levanta los cinco proyectos (`catalogo recomendar pedidos asistente gateway`). Se le
pueden pasar solo algunos: `.\scripts\sistema.ps1 up pedidos`.

## Varias computadoras

Todas en la **misma red** y con el repositorio clonado. Ejemplo:

| Computadora | IP | Corre |
|---|---|---|
| A | `192.168.1.10` | `gateway`, `recomendar`, `asistente` |
| B | `192.168.1.20` | `pedidos` |
| C | `192.168.1.30` | `catalogo` |

1. En **cada** computadora, crea el `.env` (`Copy-Item .env.example .env`) y dile dónde está
   cada servicio. Es el mismo comando en las tres:

   ```powershell
   .\scripts\sistema.ps1 apuntar catalogo=192.168.1.30 pedidos=192.168.1.20 recomendar=192.168.1.10 asistente=192.168.1.10
   ```

   `servicio=local` o `todos=local` vuelve a apuntar a esta misma computadora (el caso de una
   sola PC). Las contraseñas de la base son de cada computadora: solo importan las de los
   servicios que ella corre.

2. Abre los puertos de lo que corre cada una (PowerShell como administrador):

   ```powershell
   .\scripts\sistema.ps1 firewall catalogo                         # en C
   .\scripts\sistema.ps1 firewall pedidos                          # en B
   .\scripts\sistema.ps1 firewall recomendar asistente gateway     # en A
   ```

3. Levanta en cada una solo lo suyo:

   ```powershell
   .\scripts\sistema.ps1 up catalogo                       # en C
   .\scripts\sistema.ps1 up pedidos                        # en B
   .\scripts\sistema.ps1 up recomendar asistente gateway   # en A
   ```

   El orden no importa: el gateway y los servicios arrancan aunque los demás aún no estén, y
   los encuentran en cuanto se encienden.

4. Flutter apunta solo al gateway: `--dart-define=API_URL=http://192.168.1.10:8080`.

   Para comprobarlo desde otra computadora: `curl http://192.168.1.20:8002/health/`.

Para **agregar** una computadora a un sistema que ya corre en una sola: levanta el servicio en
la nueva, apágalo en la original (`.\scripts\sistema.ps1 down pedidos`), cambia su
`<SERVICIO>_HOST` en el `.env` de las computadoras que lo llaman y vuelve a correr `up` del
gateway y de quien lo use (por ejemplo `.\scripts\sistema.ps1 up gateway asistente`), para que
lean la nueva IP. Los datos de la base **no se mueven**: el servicio empieza con su base vacía
en la computadora nueva (catálogo vuelve a cargar sus datos iniciales).

## Apagar un servicio

Cada computadora apaga lo suyo y el resto sigue funcionando:

```powershell
.\scripts\sistema.ps1 stop pedidos     # o down pedidos
```

Mientras está apagado, solo su ruta del gateway responde `503 servicio_no_disponible` y quien
lo usa avisa del problema (ver [docs/arquitectura.md](../docs/arquitectura.md#53-fallos-parciales), 5.3).
Al volver a encenderlo (`start pedidos` o `up pedidos`), el gateway lo usa en la siguiente
petición, sin reiniciar nada más. Lo mismo pasa si se apaga o desconecta la computadora entera.

## Persistencia

- Cada servicio tiene su propio PostgreSQL 16 (`postgres:16-alpine`) con volumen
  `<servicio>_pgdata`. La imagen crea la base y el usuario `<servicio>` la primera vez, con la
  contraseña `<SERVICIO>_DB_PASSWORD`. Si cambias esa contraseña después, borra el volumen de
  ese servicio (se pierden sus datos): `.\scripts\sistema.ps1 down -v pedidos`.
- El usuario `<servicio>` es dueño de su servidor, así que `python manage.py test` puede crear y
  borrar la base temporal `test_<servicio>`.
- Las migraciones se aplican solas al iniciar cada contenedor:

  | Servicio | Al arrancar |
  |---|---|
  | `catalogo` | `migrate` + `loaddata catalogo_inicial.json` desde su `entrypoint.sh`. La carga es idempotente: actualiza por clave, no duplica. |
  | `pedidos` | `migrate` desde su `entrypoint.sh`. |
  | `recomendar`, `asistente` | `migrate` desde el `command` de su `docker-compose.yml`. |

- Los datos sobreviven a `stop`, `restart` y `down` (sin `-v`).

### Comprobar la persistencia

```bash
bash scripts/sistema.sh up
bash scripts/prueba_integracion.sh                 # registra un pedido y muestra su folio
bash scripts/sistema.sh restart pedidos
curl http://localhost:8080/api/pedidos/<folio>/    # debe responder 200 con el mismo pedido
docker compose -p pedidos exec db psql -U pedidos -c 'select folio, estado from pedidos_pedido;'
```

## Variables de entorno

Todas están en [`.env.example`](../.env.example) con valores de ejemplo. Copia el archivo como
`.env`; Docker se niega a levantar un servicio si falta su contraseña o su `SECRET_KEY`.
`.env` está en `.gitignore` y nunca se sube.

## Comandos útiles

`sistema.ps1` (PowerShell) y `sistema.sh` (bash) aceptan las mismas acciones. Sin servicios,
actúan sobre los cinco.

```powershell
.\scripts\sistema.ps1 ps                       # estado
.\scripts\sistema.ps1 logs gateway             # últimos logs
.\scripts\sistema.ps1 stop recomendar          # apagar uno
.\scripts\sistema.ps1 start recomendar         # volver a encenderlo
.\scripts\sistema.ps1 down                     # apagar todo (conserva las bases)
docker compose -p pedidos exec db psql -U pedidos          # consola de la base de pedidos
docker compose -p pedidos exec pedidos python manage.py test   # pruebas contra PostgreSQL
```
