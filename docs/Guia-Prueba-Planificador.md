# Guía de prueba del Planificador con datos reales

Pasos para llenar el MPS, la secuenciación y el tablero de fabricación con los datos reales del sandbox **Dev-AFM**. Cada paso termina con lo que hay que ver (✅) para saber que ha ido bien.

---

## Paso 0. Publicar la extensión
1. En VS Code, pulsa **F5**. Se publica en Dev-AFM y se abre el navegador.
2. En BC, cambia el perfil: **Mi configuración → Rol → «Planificador MPS»**.

✅ Arriba aparece el menú del Planificador: Planificación, Previsión y Configuración.

---

## Paso 1. Configuración MPS
Ve a **Configuración → Configuración MPS** y rellena:

| Grupo | Campo | Qué poner |
|---|---|---|
| General | Semanas horizonte | Por ejemplo 26. |
| General | Años atrás sin previsión | 3, como Node. |
| General | Filtro almacenes stock | Los almacenes cuyo stock de producto acabado cuenta para el MPS. En blanco, todos. |
| MRP | Almacén MRP | El almacén de los componentes y del granel: su stock y sus pedidos de compra son los que usan el MRP y las elaboraciones. |
| Asignación de formatos | Categoría botella | La categoría de producto de las botellas en AND. |
| Asignación de formatos | Categoría caja | La categoría de producto de las cajas. |
| Asignación de formatos | Formato sin asignar | Déjalo vacío por ahora: se rellena en el paso 3. |
| Jornada por día | Capacidad lunes…viernes | Como en Node: 465 de lunes a jueves y 405 el viernes. |

✅ Ningún campo obligatorio en blanco.

---

## Paso 2. Atributos y formatos desde Excel
1. Ve a **Configuración → Formatos** y pulsa **«Paquete de configuración»**. Se abre el paquete `PLN-FORMATOS` con tres tablas.
2. En el paquete, pulsa **«Exportar a Excel»** y abre el Excel que se descarga. Tiene una hoja por tabla.
3. Abre los CSV de `F:\AL\Planificador\datos\` y copia sus filas, **sin la cabecera**, en la hoja que corresponde, debajo de la fila con los nombres de los campos:

   | CSV | Hoja |
   |---|---|
   | `1-AtributosEnvase.csv` | Atributo de envase |
   | `2-Formatos.csv` | Formato |
   | `3-ProductosAtributo.csv` | Producto (Item) |

   ⚠️ **Antes de pegar en la hoja Formato, pon la columna «Código» como Texto.** Si no, Excel convierte `001` en `1`, y el orden de los formatos debe coincidir con los ids de Node.
4. Guarda el Excel. En el paquete pulsa **«Importar desde Excel»** y después **«Aplicar paquete»**.

✅ El paquete muestra **0 errores** en las tres tablas.
- En **Atributos de envase** hay unos 154.
- En **Formatos** hay 86, con su línea L1–L7.

---

## Paso 3. Formato comodín y líneas que faltan
1. Vuelve a **Configuración MPS** y pon **Formato sin asignar = `086`**.
2. En **Formatos**, pon la **Línea** a mano a los que quedaron sin ella: 039, 057, 066, 075–078 y 023. Pregunta en planta en qué línea van.

✅ Ningún formato con producto le falta línea, salvo el 086.

---

## Paso 4. Asignar formatos a los productos
1. En **Formatos**, pulsa **«Asignar formatos»**. Al terminar sale un resumen: con formato, sin formato y cambiados.
2. Pulsa **«Productos sin formato»** para ver los que no han casado.
3. Si son muchos, ve a **Atributos de envase → «Envases sin atributo»**: es la botella o la caja de su L.M. la que no tiene atributo. Pónselo y repite el punto 1.

✅ La mayoría de los productos propios activos tienen formato. Contrástalo con el de Node en unos cuantos.

---

## Paso 5. Productos del MPS
Entran solos todos los **productos propios activos y no bloqueados**. Solo hay que marcar los que **no** deban planificarse.
1. Ve a **Configuración → Productos** y filtra por «Clase de articulo» = Prod. Propio.
2. En los que no se planifican, ficha → pestaña **MPS** → marca **«Excluir de MPS»**.

✅ Lo que queda sin marcar es el universo del MPS.

---

## Paso 6. Previsión
0. Comprueba que la empresa tiene **calendario base** (Información de empresa) con los festivos de todos los años de historia, incluidos Viernes Santo y Lunes de Pascua de cada año: con ellos se cuentan los días hábiles de cada semana. Si vienes de una versión anterior, borra antes las salidas semanales: ahora van por semana ISO.
1. Ve a **Previsión → Salidas semanales** y pulsa **«Calcular salidas AND»**.
2. Opcional: pulsa **«Importar salidas DT»** con el Excel de DT.
3. Ve a **Previsión → Previsión semanal** y pulsa **«Recalcular previsión»**. Calcula el motor y aplica los ajustes; el MPS lee directamente la «Previsión total».

✅ Sale «Previsión recalculada», y la previsión semanal tiene cifras en «Previsión total» para los productos marcados.

---

## Paso 7. MPS
1. Pulsa la acción **«Recalcular MPS»** del Área de trabajo.
2. Abre **Planificación → Plan semanal MPS**.

✅ Los productos marcados tienen semanas con «Fab. propuesta».

---

## Paso 8. Tablero
1. Abre **Planificación → Tablero de fabricación** y elige una semana con propuesta («Semana del»).
   - Ya se ven **tarjetas grises**: necesidades del MPS en «Pendiente de día».
2. Pulsa **«Generar secuenciación»**.
   - Aparecen **tarjetas azul claro discontinuas**: la propuesta colocada en línea y día.
3. Pulsa **«Aplicar propuesta»**.
   - Pasan a **tarjetas azules**: pedidos de ensamblado del planificador.
4. Arrastra una tarjeta a otro día de su misma línea: se mueve, recalcula y avisa.
   - Si la sueltas en otra línea, da error. Es lo esperado.
5. Haz clic en el **punto de color** de una tarjeta para ver el detalle de material. Con doble clic se abre el pedido de ensamblado.

✅ Tablero con tarjetas en sus líneas y con el semáforo de material.

---

## Paso 9. Necesidades de material (MRP)
1. Abre **Planificación → Necesidades de material** (o la acción del Plan semanal MPS).
2. Elige **Fabricaciones**: Efectiva (lo normal), Imputada o Propuesta.
3. Marca **«Solo semanas con necesidad neta»** para ver solo lo que falta.

✅ Salen las botellas, cajas, etiquetas y graneles de los productos marcados, con necesidad bruta, recepciones, stock y necesidad neta por semana. Contrasta unos cuantos con la pantalla MRP de Node.

---

## Si algo no sale

| Síntoma | Causa probable |
|---|---|
| Tablero en blanco | No hay formatos con línea, o los productos con formato están excluidos del MPS o no son propios activos (pasos 3–5). |
| Plan semanal vacío | La previsión no se ha recalculado o los productos no están en el universo de la previsión (paso 6). |
| «Generar secuenciación» deja productos sin colocar | Su formato no tiene «Botellas por hora» o «Línea». |
| Necesidades de material vacío | El plan semanal no tiene fabricaciones en el horizonte, o los productos no tienen L.M. de ensamblado. |
| El paquete da errores en Producto | Ese número de producto no existe en este BC, o el atributo no existe con ese tipo. |
