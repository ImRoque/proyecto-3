"""Modelos del catálogo (docs/api.md, sección "Catálogo").

Las vistas no usan estos modelos directamente: pasan por catalogo/repositorio.py.
"""
from django.db import models


class MedioEntrega(models.Model):
    """Medio con el que se entrega un paquete: camioneta, motocicleta, bicicleta o dron."""

    clave = models.CharField(max_length=30, unique=True)
    nombre = models.CharField(max_length=60)
    descripcion = models.CharField(max_length=200)
    peso_max_kg = models.FloatField()
    distancia_max_km = models.FloatField()
    velocidad_kmh = models.FloatField()
    costo_base = models.FloatField(help_text="Costo fijo por envío, en MXN.")
    costo_por_km = models.FloatField(help_text="Costo por kilómetro, en MXN.")

    class Meta:
        ordering = ["id"]

    def __str__(self):
        return self.nombre


class TipoServicio(models.Model):
    """Nivel de servicio: estándar, express o mismo día."""

    clave = models.CharField(max_length=30, unique=True)
    nombre = models.CharField(max_length=60)
    descripcion = models.CharField(max_length=200)
    tiempo_max_horas = models.PositiveIntegerField()
    multiplicador_costo = models.FloatField()

    class Meta:
        ordering = ["id"]

    def __str__(self):
        return self.nombre


class Categoria(models.Model):
    """Departamento de la tienda (Electrónica, Hogar, Deportes, ...)."""

    clave = models.CharField(max_length=30, unique=True)
    nombre = models.CharField(max_length=60)
    descripcion = models.CharField(max_length=200)

    class Meta:
        ordering = ["id"]

    def __str__(self):
        return self.nombre


class Producto(models.Model):
    """Artículo que se vende en la tienda.

    Cada producto ya trae su peso y sus medidas empacado, así el cliente no las escribe:
    el paquete del envío se calcula a partir de los productos que compra.
    """

    sku = models.CharField(max_length=20, unique=True)
    nombre = models.CharField(max_length=120)
    descripcion = models.CharField(max_length=400)
    categoria = models.ForeignKey(Categoria, on_delete=models.PROTECT, related_name="productos")
    marca = models.CharField(max_length=60)
    precio = models.DecimalField(max_digits=10, decimal_places=2, help_text="Precio en MXN.")
    stock = models.PositiveIntegerField()
    calificacion = models.FloatField(help_text="Promedio de reseñas, de 0 a 5.")
    num_resenas = models.PositiveIntegerField(default=0)
    peso_kg = models.FloatField(help_text="Peso empacado, en kg.")
    largo_cm = models.FloatField(help_text="Medidas de la caja del producto, en cm.")
    ancho_cm = models.FloatField()
    alto_cm = models.FloatField()

    class Meta:
        ordering = ["id"]

    def __str__(self):
        return self.nombre


class Ubicacion(models.Model):
    """Zona de entrega que el cliente elige como destino.

    Con sus coordenadas se calcula la distancia desde el almacén, así el cliente solo indica
    dónde está y no escribe kilómetros.
    """

    clave = models.CharField(max_length=30, unique=True)
    nombre = models.CharField(max_length=80)
    estado = models.CharField(max_length=60)
    latitud = models.FloatField()
    longitud = models.FloatField()

    class Meta:
        ordering = ["id"]

    def __str__(self):
        return self.nombre
