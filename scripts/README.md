# scripts

**Propósito:** scripts de mantenimiento del repositorio y de demostración.

## Contenido

| Archivo | Uso |
|---|---|
| `.gitattributes` | Fuerza fin de línea LF en los `.sh`. |
| `setup_github.sh` | Configuración inicial del repositorio en GitHub (ya ejecutado). |
| `demo_fallo_parcial.sh [servicio]` | Apaga un servicio (por defecto `recomendar`), prueba las demás rutas por el gateway y lo vuelve a encender. Ver `docs/arquitectura.md`, 5.3. |
| `prueba_integracion.sh` | Comprueba por el gateway que el sistema levantado responde de punta a punta. La usa el CI. |

