import json

from django.test import SimpleTestCase, TestCase

CONTENT_TYPE = "application/json; charset=utf-8"


class HealthTests(SimpleTestCase):
    def test_health_responde_200_con_json_acordado(self):
        respuesta = self.client.get("/api/catalogo/health/")

        self.assertEqual(respuesta.status_code, 200)
        self.assertEqual(respuesta["Content-Type"], CONTENT_TYPE)
        self.assertEqual(respuesta.json(), {"servicio": "catalogo", "ok": True})


class MediosTests(TestCase):
    fixtures = ["catalogo_inicial.json"]

    def test_listado_devuelve_los_cuatro_medios(self):
        respuesta = self.client.get("/api/catalogo/medios/")

        self.assertEqual(respuesta.status_code, 200)
        self.assertEqual(respuesta["Content-Type"], CONTENT_TYPE)
        datos = respuesta.json()
        self.assertEqual(datos["total"], 4)
        self.assertEqual(
            [m["clave"] for m in datos["medios"]],
            ["camioneta", "motocicleta", "bicicleta", "dron"],
        )

    def test_listado_tiene_los_campos_del_contrato(self):
        medio = self.client.get("/api/catalogo/medios/").json()["medios"][0]

        self.assertEqual(
            set(medio),
            {
                "clave", "nombre", "descripcion", "peso_max_kg", "distancia_max_km",
                "velocidad_kmh", "costo_base", "costo_por_km",
            },
        )

    def test_busqueda_con_resultado(self):
        respuesta = self.client.get("/api/catalogo/medios/", {"q": "moto"})

        self.assertEqual(respuesta.status_code, 200)
        datos = respuesta.json()
        self.assertEqual(datos["total"], 1)
        self.assertEqual(datos["medios"][0]["clave"], "motocicleta")

    def test_busqueda_ignora_mayusculas_y_acentos(self):
        # "RAPIDAS" debe encontrar "Entregas rápidas en ciudad".
        datos = self.client.get("/api/catalogo/medios/", {"q": "RAPIDAS"}).json()

        self.assertEqual([m["clave"] for m in datos["medios"]], ["motocicleta"])

    def test_busqueda_en_descripcion(self):
        datos = self.client.get("/api/catalogo/medios/", {"q": "ligeros"}).json()

        self.assertEqual([m["clave"] for m in datos["medios"]], ["bicicleta", "dron"])

    def test_busqueda_sin_resultado(self):
        respuesta = self.client.get("/api/catalogo/medios/", {"q": "submarino"})

        self.assertEqual(respuesta.status_code, 200)
        self.assertEqual(respuesta.json(), {"medios": [], "total": 0})

    def test_q_vacio_devuelve_todos(self):
        datos = self.client.get("/api/catalogo/medios/", {"q": "  "}).json()

        self.assertEqual(datos["total"], 4)

    def test_q_demasiado_largo_responde_400(self):
        respuesta = self.client.get("/api/catalogo/medios/", {"q": "a" * 101})

        self.assertEqual(respuesta.status_code, 400)
        self.assertEqual(respuesta["Content-Type"], CONTENT_TYPE)
        self.assertEqual(respuesta.json()["error"], "datos_invalidos")
        self.assertIn("detalle", respuesta.json())

    def test_detalle_existente(self):
        respuesta = self.client.get("/api/catalogo/medios/dron/")

        self.assertEqual(respuesta.status_code, 200)
        self.assertEqual(
            respuesta.json(),
            {
                "clave": "dron",
                "nombre": "Dron",
                "descripcion": "Paquetes ligeros en distancias cortas",
                "peso_max_kg": 2,
                "distancia_max_km": 10,
                "velocidad_kmh": 60,
                "costo_base": 80.0,
                "costo_por_km": 6.0,
            },
        )

    def test_detalle_inexistente_responde_404(self):
        respuesta = self.client.get("/api/catalogo/medios/submarino/")

        self.assertEqual(respuesta.status_code, 404)
        self.assertEqual(respuesta["Content-Type"], CONTENT_TYPE)
        self.assertEqual(
            respuesta.json(),
            {"error": "no_encontrado", "detalle": "No existe el medio con clave submarino"},
        )


class TiposServicioTests(TestCase):
    fixtures = ["catalogo_inicial.json"]

    def test_lista_los_tres_tipos(self):
        respuesta = self.client.get("/api/catalogo/tipos-servicio/")

        self.assertEqual(respuesta.status_code, 200)
        datos = respuesta.json()
        self.assertEqual(datos["total"], 3)
        self.assertEqual(
            datos["tipos_servicio"][2],
            {
                "clave": "mismo_dia",
                "nombre": "Mismo día",
                "descripcion": "Entrega el mismo día",
                "tiempo_max_horas": 12,
                "multiplicador_costo": 2.0,
            },
        )


class ErroresGeneralesTests(TestCase):
    def test_ruta_inexistente_responde_404_en_json(self):
        respuesta = self.client.get("/api/catalogo/no-existe/")

        self.assertEqual(respuesta.status_code, 404)
        self.assertEqual(respuesta["Content-Type"], CONTENT_TYPE)
        self.assertEqual(respuesta.json()["error"], "ruta_no_encontrada")

    def test_metodo_no_soportado_responde_404(self):
        respuesta = self.client.post("/api/catalogo/medios/")

        self.assertEqual(respuesta.status_code, 404)
        self.assertEqual(respuesta.json()["error"], "ruta_no_encontrada")


class ProductosTests(TestCase):
    fixtures = ["catalogo_inicial.json"]

    def test_listado_devuelve_productos_variados_con_peso_y_medidas(self):
        respuesta = self.client.get("/api/catalogo/productos/")

        self.assertEqual(respuesta.status_code, 200)
        self.assertEqual(respuesta["Content-Type"], CONTENT_TYPE)
        datos = respuesta.json()
        self.assertGreaterEqual(datos["total"], 40)
        self.assertGreaterEqual(len({p["categoria"]["clave"] for p in datos["productos"]}), 8)
        producto = datos["productos"][0]
        self.assertEqual(
            set(producto),
            {
                "sku", "nombre", "descripcion", "categoria", "marca", "precio", "moneda", "stock",
                "disponible", "calificacion", "num_resenas", "peso_kg", "dimensiones_cm",
            },
        )
        self.assertEqual(set(producto["dimensiones_cm"]), {"largo", "ancho", "alto"})
        self.assertGreater(producto["peso_kg"], 0)

    def test_filtra_por_categoria(self):
        datos = self.client.get("/api/catalogo/productos/", {"categoria": "libros"}).json()

        self.assertGreater(datos["total"], 0)
        self.assertTrue(all(p["categoria"]["clave"] == "libros" for p in datos["productos"]))

    def test_categoria_inexistente_responde_404(self):
        respuesta = self.client.get("/api/catalogo/productos/", {"categoria": "autos"})

        self.assertEqual(respuesta.status_code, 404)
        self.assertEqual(respuesta.json()["error"], "no_encontrado")

    def test_busqueda_ignora_acentos_y_busca_en_marca(self):
        datos = self.client.get("/api/catalogo/productos/", {"q": "LAMPARA"}).json()
        self.assertEqual([p["sku"] for p in datos["productos"]], ["HOG-003"])

        datos = self.client.get("/api/catalogo/productos/", {"q": "sonora"}).json()
        self.assertEqual({p["marca"] for p in datos["productos"]}, {"Sonora"})

    def test_filtra_por_rango_de_precio_y_ordena(self):
        datos = self.client.get(
            "/api/catalogo/productos/",
            {"precio_min": "500", "precio_max": "1000", "orden": "precio_asc"},
        ).json()

        precios = [p["precio"] for p in datos["productos"]]
        self.assertTrue(precios)
        self.assertTrue(all(500 <= precio <= 1000 for precio in precios))
        self.assertEqual(precios, sorted(precios))

    def test_filtra_por_marca_y_peso(self):
        datos = self.client.get(
            "/api/catalogo/productos/", {"marca": "fitpro", "peso_max": "2"}
        ).json()

        self.assertEqual([p["sku"] for p in datos["productos"]], ["DEP-003"])

    def test_facetas_de_la_categoria(self):
        datos = self.client.get("/api/catalogo/productos/", {"categoria": "computo"}).json()

        self.assertIn("Orion", datos["facetas"]["marcas"])
        self.assertLessEqual(datos["facetas"]["precio_min"], datos["facetas"]["precio_max"])

    def test_filtros_invalidos_responden_400(self):
        for parametros in (
            {"precio_min": "abc"},
            {"precio_min": "-1"},
            {"precio_min": "900", "precio_max": "100"},
            {"orden": "al_azar"},
            {"solo_disponibles": "tal_vez"},
        ):
            with self.subTest(parametros=parametros):
                respuesta = self.client.get("/api/catalogo/productos/", parametros)
                self.assertEqual(respuesta.status_code, 400)
                self.assertEqual(respuesta.json()["error"], "datos_invalidos")

    def test_detalle_de_producto(self):
        respuesta = self.client.get("/api/catalogo/productos/ele-002/")

        self.assertEqual(respuesta.status_code, 200)
        self.assertEqual(respuesta.json()["sku"], "ELE-002")

    def test_detalle_inexistente_responde_404(self):
        respuesta = self.client.get("/api/catalogo/productos/NO-999/")

        self.assertEqual(respuesta.status_code, 404)

    def test_categorias_con_total_de_productos(self):
        datos = self.client.get("/api/catalogo/categorias/").json()

        self.assertEqual(datos["total"], 10)
        self.assertTrue(all(c["total_productos"] > 0 for c in datos["categorias"]))


class UbicacionesTests(TestCase):
    fixtures = ["catalogo_inicial.json"]

    def test_listado_incluye_distancia_desde_el_almacen(self):
        datos = self.client.get("/api/catalogo/ubicaciones/").json()

        distancias = {u["clave"]: u["distancia_km"] for u in datos["ubicaciones"]}
        self.assertLess(distancias["centro"], 2)
        self.assertLess(distancias["roma"], distancias["coyoacan"])
        self.assertGreater(distancias["puebla"], 100)
        self.assertLessEqual(max(distancias.values()), 300)


class PaqueteTests(TestCase):
    fixtures = ["catalogo_inicial.json"]

    def _post(self, cuerpo):
        return self.client.post(
            "/api/catalogo/paquete/", data=json.dumps(cuerpo), content_type="application/json"
        )

    def test_un_producto_usa_sus_medidas_y_su_peso(self):
        respuesta = self._post({"productos": [{"sku": "ELE-002", "cantidad": 1}],
                                "ubicacion": "roma"})

        self.assertEqual(respuesta.status_code, 200)
        datos = respuesta.json()
        self.assertEqual(datos["peso_kg"], 0.45)
        self.assertEqual(datos["dimensiones_cm"], {"largo": 17, "ancho": 10, "alto": 6})
        self.assertEqual(datos["destino"]["clave"], "roma")
        self.assertGreater(datos["distancia_km"], 0)
        self.assertEqual(datos["subtotal_productos"], 5999.0)

    def test_varios_productos_suman_peso_y_la_caja_alcanza(self):
        datos = self._post({
            "productos": [{"sku": "LIB-001", "cantidad": 3}, {"sku": "COM-004", "cantidad": 1}],
            "ubicacion": "coyoacan",
        }).json()

        self.assertEqual(datos["peso_kg"], round(0.4 * 3 + 0.15, 2))
        caja = datos["dimensiones_cm"]
        volumen_caja = caja["largo"] * caja["ancho"] * caja["alto"]
        self.assertGreaterEqual(volumen_caja, 23 * 15 * 3 * 3 + 14 * 9 * 6)
        self.assertEqual(datos["piezas"], 4)
        self.assertEqual(datos["subtotal_productos"], 299 * 3 + 449)

    def test_errores(self):
        casos = [
            ({"productos": [], "ubicacion": "roma"}, 400, "datos_invalidos"),
            ({"productos": [{"sku": "ELE-002", "cantidad": 0}], "ubicacion": "roma"}, 400,
             "datos_invalidos"),
            ({"productos": [{"sku": "ELE-002"}]}, 400, "datos_invalidos"),
            ({"productos": [{"sku": "NO-1", "cantidad": 1}], "ubicacion": "roma"}, 404,
             "no_encontrado"),
            ({"productos": [{"sku": "ELE-002", "cantidad": 1}], "ubicacion": "marte"}, 404,
             "no_encontrado"),
            ({"productos": [{"sku": "ELD-001", "cantidad": 7}], "ubicacion": "roma"}, 409,
             "sin_existencias"),
        ]
        for cuerpo, status, error in casos:
            with self.subTest(cuerpo=cuerpo):
                respuesta = self._post(cuerpo)
                self.assertEqual(respuesta.status_code, status)
                self.assertEqual(respuesta.json()["error"], error)

    def test_get_no_existe(self):
        self.assertEqual(self.client.get("/api/catalogo/paquete/").status_code, 404)
