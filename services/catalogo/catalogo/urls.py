from django.urls import path

from . import views

urlpatterns = [
    path("health/", views.health, name="health"),
    path("medios/", views.listar_medios, name="listar_medios"),
    path("medios/<str:clave>/", views.detalle_medio, name="detalle_medio"),
    path("productos/", views.listar_productos, name="listar_productos"),
    path("productos/<str:sku>/", views.detalle_producto, name="detalle_producto"),
    path("categorias/", views.listar_categorias, name="listar_categorias"),
    path("ubicaciones/", views.listar_ubicaciones, name="listar_ubicaciones"),
    path("paquete/", views.paquete, name="paquete"),
    path("tipos-servicio/", views.listar_tipos_servicio, name="listar_tipos_servicio"),
]
