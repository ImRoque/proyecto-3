# Análisis de patrones (web y móvil)

> **Estado:** PENDIENTE
> Se completa cuando exista código. Cada patrón debe señalar dónde aparece en el
> repositorio o explicar por qué no aplica. No se registran patrones por adelantado.

## Patrones a analizar

Lista de referencia del enunciado del curso. Que aparezca aquí no significa que se haya decidido usarlo.

| Patrón | ¿Aplica? | Dónde (archivo / clase / función) | Qué problema resuelve | Autor del análisis |
|---|---|---|---|---|
| Strategy | Sí | `services/recomendar/recomendar/reglas.py`: interfaz `Regla` (métodos `evaluar(envio, medio)` y `descarta(envio, medio)`) con las estrategias `ReglaPesoMaximo`, `ReglaDistanciaMaxima`, `ReglaTamanoPaquete` y `ReglaUrgencia`, reunidas en la tupla `REGLAS`; las usa el estimador `RecomendadorConReglas` en `services/recomendar/recomendar/recomendador.py` (función `aptitud`) y, para explicar la respuesta, `services/recomendar/recomendar/recomendacion.py` | Hay cuatro reglas de negocio (R1 a R4 de `docs/api.md`), cada una revisa algo distinto, y forman parte del recomendador: con ellas se calculan las columnas `apto_<medio>` que recibe el árbol y se dejan en 0 % los medios que no cumplen. Con la misma interfaz, el recomendador las recorre sin saber qué revisa cada una. Agregar, quitar o reordenar una regla solo cambia `REGLAS` (y se vuelve a entrenar), y cada regla se prueba por separado. Como cada estrategia también explica cuándo cumple (`evaluar`), la respuesta trae el `ranking` con el resultado de cada regla por medio sin que el resto del código conozca los detalles de ninguna. | Int. 3 |
| Adapter | Sí | `services/asistente/asistente/adaptador.py`: clase `AdaptadorChat` (métodos `pedido`, `recomendacion` y `recomendacion_rechazada`), usada por `Asistente` en `services/asistente/asistente/conversacion.py` | El chat necesita frases para una persona, pero pedidos y recomendar responden JSON pensado para programas (`"estado": "EN_CAMINO"`, `"tipo_servicio": "mismo_dia"`, `medio_final`, `alternativas`). `AdaptadorChat` convierte esas dos interfaces en la que espera el chat (texto) y es el único lugar que conoce la forma de esos JSON: si cambia un contrato, solo cambia el adaptador. Usa el `motivo` de recomendar tal como llega, sin inventar otro. | Int. 4 |
| Facade | Sí | `services/pedidos/pedidos/confirmacion.py`: clase `ConfirmacionPedido`, usada por `registrar` en `services/pedidos/pedidos/views.py` | Registrar un pedido requiere varios pasos: validar el cuerpo y la `Idempotency-Key`, revisar si la clave ya se usó, consultar `catalogo` por HTTP, calcular el costo y guardar (resolviendo la carrera de dos peticiones con la misma clave). La vista solo llama a `confirmar()` y recibe el pedido y el código HTTP; el orden de los pasos y el manejo de errores quedan en una sola clase que se prueba sin HTTP. | Int. 2 |
| Repository | Sí | `services/catalogo/catalogo/repositorio.py`: clases `MedioRepositorio`, `TipoServicioRepositorio`, `ProductoRepositorio`, `CategoriaRepositorio` y `UbicacionRepositorio`, usadas por `services/catalogo/catalogo/views.py` | Las vistas no usan el ORM: piden datos al repositorio y reciben diccionarios con los campos exactos de `docs/api.md`. La consulta, la búsqueda sin mayúsculas ni acentos, los filtros y el orden de productos, las facetas y la forma del JSON quedan en un solo lugar; si cambia el almacenamiento (SQLite, PostgreSQL) o la búsqueda, las vistas no cambian. | Int. 2 |
| Repository | Sí | `services/pedidos/pedidos/repositorio.py`: clase `PedidoRepositorio`, usada por `ConfirmacionPedido` y por `services/pedidos/pedidos/views.py` | Ni las vistas ni la confirmación usan el ORM. El repositorio encapsula la creación con folio único (reintenta si choca), la detección de una `Idempotency-Key` repetida por la restricción única, el bloqueo de la fila al cambiar el estado y las dos formas del JSON del contrato (completa al registrar, mínima al consultar). | Int. 2 |
| Gateway / BFF | | | | |
| Observer | Sí | `app_flutter/lib/services/carrito.dart`: clase `Carrito` (`ChangeNotifier`), escuchada con `ListenableBuilder` en `inicio_screen.dart` (contador de la pestaña), `catalogo_screen.dart` y `carrito_screen.dart` | Varias pantallas muestran el mismo carrito (contador en la barra, lista, totales y peso). Cuando cambia, el carrito avisa a quien lo escucha y cada pantalla se redibuja sola; ninguna pantalla tiene que avisar a las demás. | |
| Front Controller | | | | |
| MVC | | | | |

## Servidor vs cliente

<!-- Contraste entre el diseño del servidor y el del cliente Flutter -->

## Web vs móvil

| Aspecto | Igual | Cambia |
|---|---|---|
| Código Flutter | | |
| URL base | | |
| Empaquetado | | |
| Restricciones de plataforma | | |

## Conclusiones del equipo
