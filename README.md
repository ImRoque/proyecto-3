# Proyecto 3 — Integración, aplicación web y móvil

**Equipo 5:**
- Daniel Adrián Roque Cortés
- Cesar Figueroa Merino
- Armando Casanova Lemus
- Kelly Merali Rodríguez Reyna
- Annatar Armando Murillo Rivera


**Arquitectura seleccionada:** microservicios con API Gateway. Los clientes web y
móvil (una sola aplicación Flutter) se comunican únicamente con el gateway, que
enruta las solicitudes hacia cada microservicio.

## Estructura

| Carpeta | Propósito |
|---|---|
| `services/catalogo/` | Microservicio de catálogo (pendiente) |
| `services/pedidos/` | Microservicio de pedidos (pendiente) |
| `services/recomendar/` | Microservicio del recomendador — IA 1 (pendiente) |
| `services/asistente/` | Microservicio del asistente — IA 2 (pendiente) |
| `gateway/` | API Gateway: punto único de entrada para web y móvil (pendiente) |
| `app_flutter/` | Aplicación Flutter web y Android (pendiente) |
| `infra/` | Infraestructura y entorno local (pendiente) |
| `docs/` | Arquitectura, contratos de API, patrones e informes (plantillas) |
| `scripts/` | Configuración inicial del repositorio en GitHub |
| `.github/` | CODEOWNERS y plantillas de PR e Issues |

## Flujo de la aplicación

1. **Tienda**: catálogo de productos variados (electrónica, hogar, deportes, libros, ...)
   con búsqueda, categorías, filtros (marca, precio, peso, disponibilidad) y orden.
2. **Carrito**: el cliente elige su **ubicación** y escribe su calle y número. El
   peso y las medidas salen de cada producto y la distancia de la ubicación
   (`POST /api/catalogo/paquete/`).
3. **Recomendación**: `POST /api/recomendar/` devuelve el medio elegido, el **ranking** de
   los cuatro medios con la regla que descartó a cada uno. La app muestra el ranking.
4. **Pedido**: `POST /api/pedidos/` con los productos y la ubicación; devuelve el folio, que
   se rastrea en la pestaña Rastrear o se consulta con el asistente.

## Cómo empezar a trabajar

```bash
git clone https://github.com/<owner>/<repo>.git
cd <repo>
git checkout develop
git pull
git checkout -b feature/<area>-<descripcion>
```

Las reglas completas están en [CONTRIBUTING.md](CONTRIBUTING.md).

### Levantar todo el sistema

Requisitos: Docker con Docker Compose v2.

Cada microservicio (con su propia base PostgreSQL) y el gateway son **proyectos Docker
independientes**. Para levantar todo en una sola computadora, desde la raíz:

```powershell
Copy-Item .env.example .env
.\scripts\sistema.ps1 up
```

(En Linux/macOS o Git Bash: `cp .env.example .env` y `bash scripts/sistema.sh up`.)

Los servicios también se pueden repartir entre varias computadoras de la misma red: cada una
levanta solo los suyos (`.\scripts\sistema.ps1 up pedidos`) y en el `.env` se pone la IP de
dónde corre cada uno. Si una computadora apaga su servicio, los demás siguen funcionando.
Paso a paso en [infra/README.md](infra/README.md#varias-computadoras).

Flutter solo habla con el gateway, en `http://localhost:8080`; todo pasa por él:

```bash
curl http://localhost:8080/api/catalogo/health/
curl http://localhost:8080/api/pedidos/health/
curl http://localhost:8080/api/recomendar/health/
curl http://localhost:8080/api/asistente/health/
```

Para apagar: `.\scripts\sistema.ps1 down` (conserva las bases) o
`.\scripts\sistema.ps1 down -v` (las borra). Se puede apagar solo uno: `.\scripts\sistema.ps1 stop pedidos`.
Más detalles en [gateway/README.md](gateway/README.md) e [infra/README.md](infra/README.md).

## Pendientes

- [ ] Asignar áreas y responsables (actualizar esta tabla y `.github/CODEOWNERS`)
- [ ] Documentar detalles de la arquitectura seleccionada → `docs/arquitectura.md`
- [ ] Acordar los contratos de API → `docs/api.md`
- [ ] Definir el análisis de patrones → `docs/patrones.md`
- [ ] Definir y crear las tareas reales como Issues
- [x] CI y APK con GitHub Actions → `.github/workflows/` (`ci.yml` y `release.yml`)
