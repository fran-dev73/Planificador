"""
Política de reaprovisionamiento de los insumos en Node (Proyecto Victor) → Excel para BC.

Lee de la base de datos de Node (solo SELECT) la política de compra de cada insumo, la resuelve
igual que Node (`compras-calculator.js`, `resolverPolitica`: global > tipo > producto, campo a
campo) y la escribe con los campos de reaprovisionamiento del producto de BC (tabla 27):

    Node                         BC (ficha del producto)
    bajo_pedido (por defecto)    Directiva reaprov. = Lote a lote
    foq                          Cant. fija pedido + Punto pedido + Cantidad pedido
    min_max                      Cant. máxima + Punto pedido + Inventario máximo
    cobertura / por_periodo      Lote a lote (BC no los tiene; se avisa en «Observaciones»)
    moq / multiplo               Cantidad mínima pedido / Múltiplos de pedido
    plazo del proveedor          Plazo entrega (semanas → «nS»)
    a_extinguir                  Bloqueado compra = Sí
    stock_seguridad_sem          No se pasa: en Node son semanas de demanda, en BC unidades
                                 (se avisa en «Observaciones»)

Insumo = producto que va en alguna L.M. de Node y se compra: «es_comprable» de
config.producto_compra si está informado; si no, que no tenga L.M. propia (regla de
shared/fabricable.js, `esCompraSql`, sin el caso del producto externo nacional que se precinta).

Además, como información (no son de la política de Node ni entran en su cálculo), el proveedor
preferente y su lote mínimo de purchasing.proveedor_producto.

Hoja «Producto» con el formato de los paquetes PLN: fila 1 = paquete, tabla y nº de tabla; fila 3
= cabeceras; datos desde la fila 4.

Uso (Python 3 con openpyxl; sqlcmd instalado):
    python Extraer-reaprovisionamiento-Node.py [--env "F:\\Proyecto Victor\\apps\\api\\.env"]
                                               [--salida PLN-REAPROV.xlsx]
La conexión se lee del .env de Node (SQLSERVER_SERVER, _PORT, _USER, _PASSWORD, _DATABASE). La
contraseña se pasa a sqlcmd por la variable SQLCMDPASSWORD y no se escribe en ningún sitio.
"""

import argparse
import os
import subprocess
import sys

import openpyxl
from openpyxl.styles import Font

SQLCMD = r"C:\Program Files\Microsoft SQL Server\Client SDK\ODBC\170\Tools\Binn\sqlcmd.exe"
SEPARADOR = "|"

PAQUETE = "PLN-REAPROV"
CAMPOS_POLITICA = [
    "metodo", "cobertura_sem_alta", "cobertura_sem_baja", "stock_seguridad_sem",
    "punto_pedido", "cantidad_fija", "nivel_maximo", "periodo_sem",
    "moq", "multiplo", "unidad_compra", "horizonte_sem", "a_extinguir",
]
DIRECTIVA = {
    "bajo_pedido": "Lote a lote",
    "foq": "Cant. fija pedido",
    "min_max": "Cant. máxima",
    "cobertura": "Lote a lote",
    "por_periodo": "Lote a lote",
}
CABECERAS = [
    "Nº", "Descripción", "Directiva reaprov.", "Punto pedido", "Cantidad pedido",
    "Inventario máximo", "Cantidad mínima pedido", "Múltiplos de pedido", "Plazo entrega",
    "Bloqueado compra", "Método Node", "Origen en Node", "Proveedor preferente (Node)",
    "Lote mínimo proveedor (Node)", "Observaciones",
]

SQL_POLITICAS = """
SELECT ambito, ISNULL(CAST(ref AS NVARCHAR(50)), ''), activo, ISNULL(metodo, ''),
       cobertura_sem_alta, cobertura_sem_baja, stock_seguridad_sem, punto_pedido, cantidad_fija,
       nivel_maximo, periodo_sem, moq, multiplo, ISNULL(unidad_compra, ''), horizonte_sem, a_extinguir
FROM config.politica_compra;
"""

SQL_INSUMOS = """
WITH lm AS (SELECT DISTINCT producto_padre_id AS id FROM master.bom),
     hijo AS (SELECT DISTINCT producto_hijo_id AS id FROM master.bom),
     pref AS (
       SELECT pp.producto_id, pr.codigo AS proveedor, pp.lote_minimo, pp.plazo_semanas,
              ROW_NUMBER() OVER (PARTITION BY pp.producto_id
                                 ORDER BY pp.preferente DESC, pp.plazo_semanas, pp.id) AS n
       FROM purchasing.proveedor_producto pp
       JOIN purchasing.proveedor pr ON pr.id = pp.proveedor_id
       WHERE pp.activo = 1)
SELECT p.id, p.codigo, REPLACE(ISNULL(p.descripcion, ''), '|', '/'), ISNULL(p.tipo, ''),
       ISNULL(pref.proveedor, ''), pref.lote_minimo, pref.plazo_semanas
FROM master.producto p
JOIN hijo ON hijo.id = p.id
LEFT JOIN lm ON lm.id = p.id
LEFT JOIN config.producto_compra pc ON pc.producto_id = p.id
LEFT JOIN pref ON pref.producto_id = p.id AND pref.n = 1
WHERE pc.es_comprable = 1 OR (pc.es_comprable IS NULL AND lm.id IS NULL)
ORDER BY p.codigo;
"""


def leer_env(ruta):
    valores = {}
    with open(ruta, encoding="utf-8") as fichero:
        for linea in fichero:
            linea = linea.strip()
            if not linea or linea.startswith("#") or "=" not in linea:
                continue
            clave, valor = linea.split("=", 1)
            valores[clave.strip()] = valor.strip().strip('"').strip("'")
    return valores


def consultar(env, sql):
    """Filas de la consulta (listas de textos; 'NULL' → None)."""
    entorno = dict(os.environ, SQLCMDPASSWORD=env["SQLSERVER_PASSWORD"])
    orden = [
        SQLCMD, "-S", f"{env['SQLSERVER_SERVER']},{env.get('SQLSERVER_PORT', '1433')}",
        "-U", env["SQLSERVER_USER"], "-d", env["SQLSERVER_DATABASE"], "-l", "30",
        "-W", "-h", "-1", "-s", SEPARADOR, "-f", "65001",
        "-Q", "SET NOCOUNT ON; " + sql,
    ]
    salida = subprocess.run(orden, env=entorno, capture_output=True, text=True, encoding="utf-8")
    if salida.returncode != 0:
        sys.exit("Error de sqlcmd: " + (salida.stderr or salida.stdout).strip())
    filas = []
    for linea in salida.stdout.splitlines():
        if not linea.strip():
            continue
        filas.append([None if v == "NULL" else v for v in linea.split(SEPARADOR)])
    return filas


def numero(valor):
    if valor in (None, ""):
        return None
    n = float(valor)
    return int(n) if n.is_integer() else n


def resolver_politica(tipo, codigo_id, politicas):
    """Igual que resolverPolitica de Node. Node no le pasa el proveedor al cálculo, así que el
    nivel proveedor no aplica nunca."""
    valores, origen = {}, {}
    niveles = [
        ("global", lambda p: p["ambito"] == "global"),
        ("tipo", lambda p: p["ambito"] == "tipo" and p["ref"] == tipo),
        ("producto", lambda p: p["ambito"] == "producto" and p["ref"] == codigo_id),
    ]
    for nombre, coincide in niveles:
        for pol in politicas:
            if not pol["activo"] or not coincide(pol):
                continue
            for campo in CAMPOS_POLITICA:
                if pol[campo] not in (None, ""):
                    valores[campo] = pol[campo]
                    origen[campo] = nombre
    return valores, origen


def main():
    argumentos = argparse.ArgumentParser(description=__doc__.split("\n")[1])
    argumentos.add_argument("--env", default=r"F:\Proyecto Victor\apps\api\.env")
    argumentos.add_argument("--salida", default="PLN-REAPROV.xlsx")
    opciones = argumentos.parse_args()
    env = leer_env(opciones.env)

    politicas = []
    for f in consultar(env, SQL_POLITICAS):
        politica = dict(zip(["ambito", "ref", "activo"] + CAMPOS_POLITICA[:1] + CAMPOS_POLITICA[1:], f))
        politica["activo"] = politica["activo"] in ("1", "True", "true")
        for campo in CAMPOS_POLITICA[1:]:
            if campo not in ("unidad_compra",):
                politica[campo] = numero(politica[campo])
        politicas.append(politica)

    libro = openpyxl.Workbook()
    hoja = libro.active
    hoja.title = "Producto"
    hoja.append([PAQUETE, "Producto", "27"])
    hoja.append([])
    hoja.append(CABECERAS)
    for celda in hoja[3]:
        celda.font = Font(bold=True)

    insumos = consultar(env, SQL_INSUMOS)
    por_metodo = {}
    for id_producto, codigo, descripcion, tipo, proveedor, lote_proveedor, plazo in insumos:
        valores, origen = resolver_politica(tipo, id_producto, politicas)
        metodo = valores.get("metodo") or "bajo_pedido"
        if metodo not in DIRECTIVA:
            metodo = "bajo_pedido"
        por_metodo[metodo] = por_metodo.get(metodo, 0) + 1
        observaciones = []
        punto = cantidad = maximo = None
        if metodo == "foq":
            punto, cantidad = valores.get("punto_pedido"), valores.get("cantidad_fija")
        elif metodo == "min_max":
            punto, maximo = valores.get("punto_pedido"), valores.get("nivel_maximo")
        elif metodo in ("cobertura", "por_periodo"):
            observaciones.append(f"Node usa «{metodo}», que BC no tiene: va como Lote a lote.")
        if valores.get("stock_seguridad_sem"):
            observaciones.append(
                f"Node tiene un colchón de {valores['stock_seguridad_sem']} semanas de demanda: "
                "en BC el stock de seguridad va en unidades, póngalo a mano si hace falta.")
        plazo_semanas = numero(plazo)
        hoja.append([
            codigo, descripcion, DIRECTIVA[metodo], punto, cantidad, maximo,
            valores.get("moq"), valores.get("multiplo"),
            f"{plazo_semanas}S" if plazo_semanas else None,
            "Sí" if valores.get("a_extinguir") else None,
            metodo, ", ".join(f"{c}: {n}" for c, n in sorted(origen.items())),
            proveedor or None, numero(lote_proveedor), " ".join(observaciones) or None,
        ])

    for columna, ancho in zip("ABCDEFGHIJKLMNO", [14, 40, 18, 12, 12, 12, 14, 12, 10, 10, 12, 24, 14, 14, 60]):
        hoja.column_dimensions[columna].width = ancho
    libro.save(opciones.salida)
    resumen = ", ".join(f"{m}: {n}" for m, n in sorted(por_metodo.items()))
    print(f"{opciones.salida}: {len(insumos)} insumos ({resumen}).")


if __name__ == "__main__":
    main()
