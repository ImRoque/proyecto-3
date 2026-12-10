# services/recomendar

**Propósito:** microservicio del recomendador (IA 1): modelo entrenado y reglas de negocio adaptados al tema.


## Contenido previsto (pendiente de acuerdo)

- Dataset y script de entrenamiento (fuera de la petición HTTP)
- Artefacto del modelo y métrica
- Reglas que pueden corregir al modelo
- Endpoint de recomendación
- Pruebas


## Estado actual

Django 5 (proyecto `config`, app `recomendar`). Expone las rutas de `docs/api.md`:

```
GET  /api/recomendar/health/  ->  200  {"servicio": "recomendar", "ok": true}
POST /api/recomendar/         ->  200  recomendación (ver "Recomendación con reglas integradas")
```

## Recomendación con reglas integradas

Las reglas de negocio R1 a R4 **son parte del recomendador**: no se aplican después de sus
porcentajes, sino que el propio recomendador las usa para calcularlos. Un medio que no cumple
alguna regla sale con 0 %, así que el recomendador nunca propone un medio inválido.

| Archivo | Qué hace |
|---|---|
| `recomendar/recomendador.py` | `RecomendadorConReglas`, un estimador de scikit-learn con el árbol de decisión y las reglas juntos. El árbol recibe los 6 datos del paquete **más** 4 columnas `apto_<medio>` calculadas con las reglas, y `predict_proba` deja en 0 los medios no aptos y reparte el 100 % entre los aptos. Se guarda completo en el `.joblib`. |
| `recomendar/reglas.py` | Reglas R1 a R4 de `docs/api.md`, una clase por regla con la misma interfaz (Strategy). Las usa el recomendador y, para explicar la respuesta, `recomendacion.py`. |
| `recomendar/modelo.py` | Carga `modelos/recomendador.joblib` **una vez** al iniciar el servicio (`RecomendarConfig.ready`). Rechaza un `.joblib` viejo que solo traiga el árbol sin las reglas. |
| `recomendar/validacion.py` | Valida la solicitud y la convierte en un `Envio`. |
| `recomendar/recomendacion.py` | No decide nada: con las probabilidades que dio el recomendador arma `ranking`, `motivo`, `alternativas` y `pasos`. |
| `recomendar/views.py` | `POST /api/recomendar/`: valida, pide la predicción al modelo y devuelve la respuesta. |

Cómo se calcula:

1. Para cada medio, las reglas dicen si es apto (columnas `apto_camioneta`,
   `apto_motocicleta`, `apto_bicicleta`, `apto_dron`).
2. El árbol, entrenado con esas columnas, da una probabilidad por medio.
3. Los medios no aptos quedan en 0 % y el resto se reparte hasta sumar 100 %. Si el árbol no
   le diera probabilidad a ningún medio apto, se reparte en partes iguales entre los aptos.
4. `medio_final` es el de mayor probabilidad. `alternativas` son los demás aptos.
5. `medio_modelo` (igual a `medio_final`) y `corregido_por_reglas` (siempre `false`) se
   mantienen solo por compatibilidad con Flutter, `pedidos` y el asistente: ya no existe una
   corrección después del modelo.

| Caso | Respuesta |
|---|---|
| Faltan datos o son inválidos | `400 datos_invalidos` |
| Ningún medio cumple las reglas | `400 sin_medio_apto` |
| No hay modelo cargado (falta el `.joblib`, está dañado, es un `.joblib` viejo sin reglas o falla al predecir) | `503 modelo_no_disponible` |
| El servicio está caído | `503 servicio_no_disponible` (lo responde el gateway) |

Si no existe el `.joblib`, el servicio arranca igual: la ruta de salud responde `200` y la
recomendación responde `503 modelo_no_disponible`.

### Evidencia por el gateway

Ejecutado el 2026-12-10 con `bash scripts/sistema.sh up recomendar gateway` (el modelo se
entrena al construir la imagen) y `POST http://localhost:8080/api/recomendar/`.

**1 kg, 4 km, urgente, 42 × 18 × 12 cm.** Antes el árbol daba 74.8 % al dron y una regla lo
corregía después. Ahora el dron sale en 0 % desde el recomendador:

| Posición | Medio | Probabilidad | Reglas |
|---|---|---|---|
| 1 | motocicleta | 96.34 % | apto (elegido) |
| 2 | camioneta | 3.66 % | apto |
| 3 | bicicleta | 0 % | no cumple R4. Urgencia |
| 4 | dron | 0 % | no cumple R3. Tamaño del paquete |

`motivo`: «Motocicleta tiene la mayor probabilidad (96.3 %); el recomendador calcula los
porcentajes con las reglas de negocio incluidas. Quedaron en 0 % por no cumplir las reglas:
bicicleta (R4. Urgencia), dron (R3. Tamaño del paquete).»

**5 kg, 4 km, urgente, 30 × 20 × 15 cm:** motocicleta 100 %, camioneta 0 % (apta), bicicleta
0 % (R4) y dron 0 % (R1).

**2000 kg:** `400 sin_medio_apto`, con el motivo de cada medio.

## Modelo del recomendador (IA 1)

El modelo se entrena **fuera de la API**, con scripts aparte. El servicio solo lo carga al
iniciar.

| Archivo | Qué es |
|---|---|
| `entrenamiento/generar_dataset.py` | Genera `datasets/envios.csv` de forma reproducible. |
| `datasets/envios.csv` | Dataset sintético de 3000 envíos. |
| `entrenamiento/entrenar.py` | Entrena el clasificador, imprime métricas y guarda el modelo. |
| `modelos/recomendador.joblib` | Modelo entrenado (ver "Archivo del modelo"). |
| `entrenamiento/tests.py` | Pruebas del generador y del entrenamiento. |

### Features y etiqueta

| Columna | Tipo | Descripción |
|---|---|---|
| `peso_kg` | número | Peso del paquete. |
| `distancia_km` | número | Distancia del envío. |
| `urgente` | 0 o 1 | 1 si el envío es urgente. |
| `largo_cm`, `ancho_cm`, `alto_cm` | número | Dimensiones del paquete. |
| `medio` | texto | **Etiqueta:** `camioneta`, `motocicleta`, `bicicleta` o `dron`. |

Las seis primeras son las features, en ese orden. Son los mismos datos que recibe
`POST /api/recomendar/` (`dimensiones_cm` se separa en tres columnas).

### Cómo se generó el dataset

El dataset es **sintético**: no hay datos reales de envíos. `generar_dataset.py` usa la
semilla fija `42` y solo la biblioteca estándar de Python, así que siempre produce el mismo
archivo.

1. **Muestreo de envíos.** El peso y la distancia salen de rangos que van un poco más allá de
   los límites de cada medio, para que el modelo vea las fronteras. Los pesos y distancias
   grandes usan escala logarítmica. El 30 % de los envíos son urgentes. Las dimensiones
   crecen con la raíz cúbica del peso, con variación de forma.
2. **Medios aptos.** Se descartan los medios que no pueden hacer el envío según las reglas
   R1 a R4 de `docs/api.md` (peso máximo, distancia máxima, lado más largo y urgencia).
   Los límites son los del catálogo.
3. **Etiqueta.** Entre los aptos se elige, en este orden:
   - dron, si el envío es urgente o va a más de ~3 km;
   - bicicleta, la opción más barata para envíos cortos;
   - motocicleta;
   - camioneta en cualquier otro caso.
4. **Ruido.** El umbral de ~3 km del dron varía un poco en cada fila (desviación de 0.5 km),
   y el 5 % de las etiquetas se cambia por **otro medio que también es apto**. Así el dataset
   no es una copia exacta de las reglas, pero nunca tiene una etiqueta imposible (por
   ejemplo, un dron con 50 kg).

Reparto de clases que salió: camioneta 1203, motocicleta 1173, bicicleta 341, dron 283.
Bicicleta y dron son minoría porque solo aplican a envíos ligeros y cortos.

### Cómo entrenar

Desde `services/recomendar/`, con las dependencias instaladas:

```bash
python -m entrenamiento.generar_dataset
```

```bash
python -m entrenamiento.entrenar
```

`entrenar.py` separa 80 % para entrenamiento y 20 % para prueba (estratificado, semilla 42),
entrena un `RecomendadorConReglas` (árbol de decisión con `max_depth=8` y
`min_samples_leaf=5` sobre las 6 columnas del paquete más las 4 `apto_<medio>` de las reglas)
e imprime accuracy, cuántas predicciones de prueba eligieron un medio no apto (debe ser 0),
la importancia de cada entrada en el árbol, la matriz de confusión y el reporte por clase.

El `.joblib` guarda un diccionario con `modelo` (el `RecomendadorConReglas` completo, con
las reglas), `features` (las 6 entradas, en orden), `features_internas` (las 10 que ve el
árbol), `reglas` (`R1` a `R4`), `clases`, `sklearn_version` y `accuracy_prueba`. Para cargarlo hace falta la misma versión
de scikit-learn que está en `requirements.txt`.

### Métrica

Resultado real de `python -m entrenamiento.entrenar` con el dataset de este repositorio
(Python 3.12.16, scikit-learn 1.9.1), sobre 600 filas de prueba:

**Accuracy: 0.9700** (antes, con el árbol sin las reglas: 0.9633). **Predicciones no aptas: 0
de 600.**

Matriz de confusión (filas = real, columnas = predicho):

| | camioneta | motocicleta | bicicleta | dron |
|---|---|---|---|---|
| **camioneta** | 228 | 12 | 0 | 1 |
| **motocicleta** | 0 | 231 | 2 | 1 |
| **bicicleta** | 0 | 0 | 68 | 0 |
| **dron** | 0 | 0 | 2 | 55 |

| Clase | Precisión | Recall | F1 |
|---|---|---|---|
| camioneta | 1.000 | 0.946 | 0.972 |
| motocicleta | 0.951 | 0.987 | 0.969 |
| bicicleta | 0.944 | 1.000 | 0.971 |
| dron | 0.965 | 0.965 | 0.965 |

Importancia de cada entrada en el árbol: `apto_motocicleta` 0.522, `apto_bicicleta` 0.246,
`apto_dron` 0.116, `peso_kg` 0.061, `distancia_km` 0.026, `urgente` 0.018 y las medidas
0.004 cada una. Es decir, el árbol se apoya sobre todo en las columnas que vienen de las
reglas.

El error más común sigue siendo confundir camioneta con motocicleta (12 casos): las dos son
aptas y la diferencia es de preferencia, no de reglas. Parte de los errores viene del 5 % de
ruido que se metió a propósito en las etiquetas. Como el dataset es sintético, esta métrica
mide qué tan bien el modelo aprende la forma de elegir de los datos, no su desempeño con
envíos reales.

### Archivo del modelo

`modelos/recomendador.joblib` **no se sube al repositorio**: la imagen de Docker lo genera al
construirse (`RUN python -m entrenamiento.entrenar` en el `Dockerfile`), a partir de
`datasets/` y con semilla fija. Así cualquiera que clone el repo y corra
`scripts/sistema.sh up` tiene el modelo, y el servicio nunca entrena dentro de una
petición. El `.dockerignore` excluye `modelos/` para no copiar un archivo local viejo.

Fuera de Docker, genéralo con `python -m entrenamiento.entrenar` desde la carpeta del servicio.
Si cambias el dataset, reconstruye la imagen: `bash scripts/sistema.sh up recomendar`.

## Variables de entorno

| Variable | Uso | Por defecto |
|---|---|---|
| `SECRET_KEY` | Clave de Django | Valor de desarrollo (cámbiala fuera de tu equipo) |
| `DEBUG` | `True` o `False` | `False` |
| `ALLOWED_HOSTS` | Hosts permitidos, separados por coma | `localhost,127.0.0.1` |
| `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `DB_HOST`, `DB_PORT` | PostgreSQL | Si no hay `DB_NAME`, usa SQLite |
| `MODELO_RUTA` | Ruta del archivo `.joblib` del modelo | `modelos/recomendador.joblib` |

Ver `.env.example`.

## Correrlo solo (sin Docker)

Desde `services/recomendar/`:

```bash
python -m venv .venv
source .venv/bin/activate        # En Windows: .venv\Scripts\activate
pip install -r requirements.txt
python manage.py runserver 8000
```

```bash
curl -i http://localhost:8000/api/recomendar/health/
```

## Correrlo con Docker

Desde `services/recomendar/`:

```bash
docker build -t proyecto3-recomendar .
docker run --rm -p 8000:8000 proyecto3-recomendar
```

```bash
curl -i http://localhost:8000/api/recomendar/health/
```

Dentro de Docker Compose, agrega el nombre del servicio a los hosts permitidos, por ejemplo
`ALLOWED_HOSTS=recomendar,localhost`.

## Pruebas

Desde `services/recomendar/`, con las dependencias instaladas:

```bash
python manage.py test
```

Esto incluye las pruebas de `entrenamiento/tests.py`, que entrenan un modelo pequeño en una
carpeta temporal y no tocan `modelos/recomendador.joblib`.
