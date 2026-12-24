# Planificador de Fábrica: manual de uso

Para quien planifica la fábrica en Business Central y para quien deja configurado el planificador.
Explica qué hace cada parte, qué significa cada número y color, qué conclusión sacar de él y qué
hacer después. Las reglas para desarrollo están en [Diseno.md](Diseno.md).

Las cifras de los ejemplos son inventadas y sirven para entender el cálculo.

**Índice**

1. [La idea en una página](#1-la-idea-en-una-página)
2. [Dónde está cada cosa](#2-dónde-está-cada-cosa)
3. [Puesta en marcha](#3-puesta-en-marcha)
4. [Configuración, campo a campo](#4-configuración-campo-a-campo)
5. [La previsión](#5-la-previsión)
6. [Pestaña Plan](#6-pestaña-plan)
7. [Pestaña Tablero](#7-pestaña-tablero)
8. [El material: colores y detalle](#8-el-material-colores-y-detalle)
9. [Pestaña Graneles](#9-pestaña-graneles)
10. [Pestaña Insumos](#10-pestaña-insumos)
11. [Rutina de trabajo](#11-rutina-de-trabajo)
12. [«¿Por qué me sale esto?»](#12-por-qué-me-sale-esto)
13. [Glosario](#13-glosario)
14. [Ficheros de apoyo](#14-ficheros-de-apoyo)

---

## 1. La idea en una página

El planificador responde a cinco preguntas, en este orden. Cada una usa la respuesta anterior:

| Paso | Pregunta | Dónde se ve |
|---|---|---|
| 1. Previsión | ¿Cuánto venderemos de cada producto cada semana? | Previsiones semanales |
| 2. Plan de fabricación | ¿Cuánto hay que fabricar y en qué semana? | Pestaña Plan |
| 3. Secuenciación | ¿En qué línea, qué día y en qué orden? | Pestaña Tablero |
| 4. Graneles | ¿Qué granel hay que elaborar, cuánto y cuándo empezar? | Pestaña Graneles |
| 5. Insumos | ¿Qué hay que comprar, cuánto y cuándo pedirlo? | Pestaña Insumos |

Tres cosas que conviene tener presentes:

- **Todo sale de BC**: productos, listas de materiales (L.M.), stock, pedidos de venta, de compra y de ensamblado, calendario y plazos. El planificador solo guarda su configuración, los ajustes de previsión, los datos de la distribuidora (DT) y el resultado de sus cálculos.
- **Nada se recalcula solo** por abrir o volver a una pantalla. Usted pulsa *Recalcular previsión*, *Recalcular plan*, *Generar propuesta* o *Actualizar*.
- **El planificador propone, usted decide.** Nada llega a BC hasta que pulsa *Crear pedidos de ensamblado*, *Crear elaboraciones* o *Proponer compras*.

Dos palabras que aparecen en todo el manual:

- **Propuesta**: algo que el planificador sugiere y todavía no es un documento de BC.
- **Pedido de ensamblado**: el documento de BC. Uno de embotellado fabrica producto terminado; uno de elaboración fabrica granel.

---

## 2. Dónde está cada cosa

Área de trabajo (rol) **Planificador de fábrica**:

| Menú | Qué abre |
|---|---|
| **Abrir planificador** | La pantalla con las pestañas Plan, Tablero, Graneles e Insumos |
| **1. Recalcular previsión** | Calcula la previsión de todos los productos (pregunta antes) |
| **2. Recalcular plan** | Calcula el plan de fabricación de todos los productos |
| Previsiones semanales | La previsión por producto y semana, y las importaciones de la distribuidora |
| Pedidos de ensamblado | Los pedidos de ensamblado de BC |
| Consultar → Ajustes de previsión | Correcciones manuales de la previsión |
| Consultar → Productos en la distribuidora | Código de cada producto en la distribuidora y si está de alta |
| Configurar → Configuración | Parámetros del planificador (sección 4) |
| Configurar → Líneas de embotellado, Formatos, Semanas de temporada, Productos | Datos maestros |
| Configurar → Política de compra de insumos | Los insumos con sus campos de reaprovisionamiento |

Dentro del planificador:

- Arriba están las pestañas, el periodo (‹ › mueven, **Hoy** vuelve, el selector de fecha salta), la hora del último cálculo y el botón de modo claro u oscuro.
- Los botones que están en gris necesitan que antes elija algo con un clic (un producto, una semana, una tarjeta).
- Un **doble clic** explica: en el Plan, por qué esa cantidad; en el Tablero, el material; en Graneles e Insumos, quién lo consume.
- El aviso **«Plan desactualizado: recalcule»** indica que han cambiado pedidos de ensamblado o el stock después del último cálculo.
- El planificador se abre sin cargar nada: pulse la pestaña que quiera ver.

---

## 3. Puesta en marcha

Se hace una vez, en este orden.

### 3.1 Configuración básica
En **Configurar → Configuración** rellene al menos: **Almacén**, **Cliente distribuidora**, los **minutos de línea por día** y la **plantilla y sección de la hoja de demanda**. Cree en BC una sección de hoja de demanda solo para el planificador, porque cada propuesta de compra la vacía antes de llenarla.

### 3.2 Importar la configuración inicial
**Configuración → Importar configuración inicial**. Admite un fichero cada vez; si algo falla no se importa nada, y al terminar enseña un resumen.

| Fichero | Qué carga |
|---|---|
| `ConfiguracionPlanificador.json` (extensión anterior) | Parámetros, formatos y semanas de temporada |
| `Lineas-Node.json` | Líneas L1…L9 y los minutos por día de Node (465 de lunes a jueves, 405 los viernes) |
| `PLN-FORMATOS-relleno.xlsx` | Formatos y, por los atributos de envase, el formato de los productos propios que no lo tienen |
| `PLN-BAJOPEDIDO-relleno.xlsx` | La acción bajo pedido de cada producto |
| `PLN-STOCKFIJO-relleno.xlsx` | Directiva, punto y cantidad de pedido de los productos de stock fijo |
| El de **Exportar configuración inicial** | Todo lo anterior más lo de BC que usan los cálculos; sirve para copiar a otra empresa o como copia de seguridad |

### 3.3 Calendario
Los días laborables salen del **calendario base de BC** de la empresa o del almacén. Los festivos y puentes se ponen en BC (Calendarios base → Cambios del calendario).

### 3.4 Datos de la distribuidora
En **Previsiones semanales**:

| Acción | Hoja y columnas del Excel | Para qué |
|---|---|---|
| Importar ventas de la distribuidora | «Historico de salidas»: `CalendarYearWeek`, `Cod_prod_AND`, `Salidas_DT` | La previsión usa su venta al mercado |
| Importar stock de la distribuidora | «Paletizados_StockProdAcab»: `RefProdAcabadoAND`, `InventarioBotellas DT` | El plan y el material suman su stock al de la fábrica |
| Productos de la distribuidora (no importa nada) | Abre las referencias de producto del cliente distribuidora | Qué productos vende, con qué código y si están de alta |

El stock de la DT y su fecha se ven en la ficha del producto, grupo *Planificador de fábrica*.

### 3.5 Datos maestros

**Líneas de embotellado**: código, descripción y *Bloqueada* (una línea bloqueada no sale en el tablero ni recibe fabricaciones).

**Formatos**: el dato más importante del planificador. Cada producto tiene un formato en su ficha y de él salen la línea, la velocidad y las reglas de stock.

| Campo del formato | Qué significa | Ejemplo (formato «750 ml») |
|---|---|---|
| Línea | Dónde se embotella | L3 |
| Botellas por hora | Velocidad. Da los minutos de cada fabricación | 3.000 → 4.500 botellas ocupan 90 min |
| Stock de seguridad alta / baja (semanas) | Cuántas semanas de venta quiere siempre en stock. 0 = usar la configuración | 3 / 2 |
| Fabricar para (semanas) alta / baja | Para cuántas semanas fabrica cada vez. 0 = usar la configuración | 6 / 4 |
| Fabricaciones anuales | Cuántas veces al año quiere fabricarlo como mucho. Da el lote mínimo | 12 → con 52.000 de venta anual, lote mínimo 4.333 |
| Límite bajo pedido | Los productos en «Automática» que venden menos que esto al año solo se fabrican bajo pedido | 1.200 |

**Semanas de temporada**: para cada semana del año (1 a 53), alta o baja. La que no se ponga cuenta como baja.

**En la ficha del producto** (grupo *Planificador de fábrica*): Formato, *Bajo pedido de venta* (forzada, excluida o automática) y *Excluir del plan de fabricación*. Sin marcar esta última, todo producto propio activo y no bloqueado entra en el plan.

### 3.6 Política de compra de los insumos
Se pone en los campos estándar de BC del producto (pestaña Planificación) o de su ficha de almacén (si tiene ficha de almacén, manda ella). En **Configurar → Política de compra de insumos** los ve todos juntos y puede descargarlos con «Abrir en Excel».

| Directiva de reaprovisionamiento | Cuándo compra | Cuánto | Campos |
|---|---|---|---|
| (vacía), Lote a lote o Pedido | Cuando el stock bajaría del stock de seguridad | Lo justo para volver a él | Stock de seguridad |
| Cant. fija pedido | Cuando bajaría del punto de pedido | Siempre la cantidad de pedido | Punto pedido, Cantidad pedido |
| Cant. máxima | Cuando bajaría del punto de pedido | Hasta el inventario máximo | Punto pedido, Inventario máximo |

En los tres casos la cantidad se sube hasta **Cantidad mínima pedido** y al **Múltiplo de pedido**, y la fecha de pedido sale del **plazo de entrega**.

El script `docs/Extraer-reaprovisionamiento-Node.py` genera `PLN-REAPROV.xlsx` con la política que tiene Node (hoy, comprar justo lo que falta). Sirve de plantilla para poner mínimos o múltiplos. Se carga en BC con un paquete de configuración (tabla 27) o a mano; que lo importe el planificador está pendiente de decidir.

---

## 4. Configuración, campo a campo

**Configurar → Configuración.** Entre paréntesis, el valor que trae.

### 4.1 General

**Almacén** (vacío, obligatorio). El de la fábrica. El plan cuenta su stock, sus pedidos de venta y sus pedidos de ensamblado. El cálculo de material es distinto: suma el stock y las compras de **todos** los almacenes.
*Ejemplo:* hay 500 botellas en FABRICA y 300 en TIENDA. Con Almacén = FABRICA, el plan cuenta 500 (más las de la DT).

**Semanas a planificar** (0). Cuántas semanas, contando la actual, calculan la previsión y el plan. 0 = tantas como tiene el año en curso (52 o 53).
*Ejemplo:* 26 planifica medio año y calcula más rápido. Ojo: la «previsión anual» que decide el lote mínimo y el bajo pedido es la suma de **esas** semanas; con 26 saldrá la mitad.

**Recalcular al cambiar** (No). Si es Sí, al crear, cambiar o borrar un pedido de ensamblado del almacén se recalcula el plan de ese producto. Si es No, solo aparece el aviso de plan desactualizado.

### 4.2 Plan de fabricación

**Semanas de seguridad (temporada alta / baja)** y **de cobertura (alta / baja)** (vacías). Se usan cuando el formato tiene 0.

> **Importante:** si el formato y la configuración están a 0, el plan **no propone nada** por cobertura. Si el plan sale vacío, mire esto primero.

*Ejemplo:* seguridad 2 y cobertura 4 significa «cuando me queden menos de 2 semanas de venta, fabrica para tener 4». Se admiten decimales, que se redondean hacia arriba a semanas enteras (1,5 cuenta como 2).

### 4.3 Previsión

**Cliente distribuidora** (vacío). El cliente de BC que es la DT. Sus compras no cuentan como venta propia; su venta al mercado se importa por Excel.

**Semanas de historia** (156, mínimo 52). Cuántas semanas de venta se miran.
*Ejemplo:* 156 son 3 años y permite comparar tres años seguidos para la tendencia. Con 52 no hay tendencia: se repite el último año.

### 4.4 Secuenciación

**Semanas de la ventana** (3, de 1 a 13). Cuántas semanas del plan entran juntas en *Generar propuesta*.
*Ejemplo:* con 3, si un producto tiene 2.000 en la semana 10 y 1.500 en la 12, se puede hacer una sola tirada de 3.500. Con 1 solo se colocaría la semana 10. Más semanas agrupan más y adelantan más stock.

**Fecha que manda en los pedidos de venta** (Fecha de envío). Qué fecha de la línea de venta dice para cuándo tiene que estar fabricado lo que falta: envío, entrega solicitada, prometida o planificada. Si la línea no la tiene, se usa la de envío. Tras cambiarla, pulse *Generar propuesta*.
*Ejemplo:* hay 100 en stock y dos pedidos, 80 para el día 10 y 50 para el día 20. El primero está cubierto; el segundo no, así que hay que fabricar antes del día 20.

**Minutos de línea, lunes a domingo** (480 de lunes a viernes, 0 sábado y domingo). Minutos de trabajo de cada línea cada día. Si un día es laborable en el calendario y tiene 0, se usa la media de lunes a viernes.

**% de capacidad útil** (90). Parte de esos minutos que se llena.
*Ejemplo:* 480 × 90 % = 432 minutos aprovechables por línea y día. El 10 % restante queda para imprevistos.

**Minutos mínimos por fabricación** (30). Una propuesta ocupa al menos esto.
*Ejemplo:* 500 botellas a 3.000 por hora son 10 min, pero cuentan 30.

**Minutos de cambio de formato** (120) y **de limpieza** (30). Se suman cuando en un día entra un formato distinto del primero que se puso.

| En un día que ya hace 750 ml de granel A, se añade… | Minutos extra |
|---|---|
| 750 ml de granel A | 0 |
| 750 ml de granel B | 0 (solo cuenta el cambio de formato) |
| 1 L de granel A | 120 |
| 1 L de granel B | 150 |

**Permitir partir bloque** (Sí). Si es No, en cada línea y día solo entra un formato: habrá menos cambios y probablemente más fabricaciones sin colocar.

### 4.5 Material

**Días que se juntan en una elaboración** (7). Las necesidades de un granel dentro de ese plazo van en una sola elaboración.
*Ejemplo:* se necesitan 5.000 L el lunes 4 y 3.000 L el jueves 7. Con 7 sale una elaboración de 8.000 L para el lunes 4. Con 0 salen dos.

**Días de antelación de una elaboración** (1). Se usa si el granel no tiene *plazo de entrega* en su ficha.
*Ejemplo:* se embotella el lunes 11 y la antelación es 2 → la elaboración empieza el jueves 7 (cuenta días laborables hacia atrás).

**Semanas del cálculo de insumos** (0). Cuántas semanas desde la actual trata la pestaña Insumos. 0 = todas las semanas a planificar.
*Ejemplo:* 3 mira esta semana y las dos siguientes. Calcula mucho más rápido, pero no verá necesidades posteriores: ponga al menos el plazo de entrega más largo de sus proveedores (con plazos de 8 semanas, ponga 10).

**Plantilla y sección de la hoja de demanda** (vacías). Dónde deja *Proponer compras* sus líneas.

### 4.6 Ajustes avanzados de la previsión

No los cambie sin un motivo. Tras cambiarlos, recalcule la previsión.

| Campo (valor) | Qué hace | Ejemplo |
|---|---|---|
| Amortiguación de la tendencia (0,5) | Cuánto de la tendencia se aplica, de 0 a 1 | Se vende un 14 % más cada año: con 0,5 la previsión sube un 7 %; con 1, un 14 %; con 0, nada |
| Crecimiento mínimo (0,5) | Tope por abajo del factor de tendencia | Aunque las ventas se hundan, no prevé menos de la mitad |
| Crecimiento máximo (2) | Tope por arriba | Aunque se tripliquen, no prevé más del doble |
| Peso del perfil del grupo (0,05) | Cuánto se parece el reparto por semanas al de su grupo | 0,05 = 95 % historia propia y 5 % del grupo. Súbalo para productos con ventas a saltos |
| Semanas antes / después de Pascua (2 / 1) | Semanas que se comparan «con Pascua» y no por número de semana | La venta de la semana anterior a Pascua se prevé en la semana anterior a Pascua, caiga en marzo o abril |

### 4.7 Ajustes avanzados de la secuenciación

Son **puntos**, no unidades. Deciden dos cosas distintas.

**a) Quién se coloca primero.** Siempre va delante lo que hace falta para pedidos de venta, por la fecha del pedido. Después, y para desempatar, la puntuación (mayor primero):

| Peso (valor) | Suma cuando… |
|---|---|
| Falta de pedido (100) | El producto no tiene stock para sus pedidos de venta (ya va delante; no cambia el orden) |
| Déficit (80) | El stock previsto queda negativo |
| Agregar producto (25) | Por cada semana extra que junta la tirada |
| Lote grande (10) | Por cada 10.000 unidades |

*Ejemplo:* sin pedidos de venta, un producto en déficit que junta 3 semanas y 20.000 unidades puntúa 80 + 2×25 + 2×10 = **150**. Uno de 5.000 unidades sin urgencia puntúa 5. El primero elige hueco antes, pero los dos van detrás de uno que falte para un pedido.

**b) Dónde se coloca** (coste del hueco, gana el menor):

| Peso (valor) | Efecto |
|---|---|
| Desplazar semana (15) | Cuesta por cada semana de retraso respecto a la que tocaba |
| Agrupar granel (30) | Resta coste si el día ya hace ese granel |
| Equilibrio (20) | Cuesta en proporción a lo lleno que está el día: reparte la carga |
| Penalización por partir (50) | Cuesta meter otro formato en un día |
| Minutos por punto (10) | Cada 10 minutos de cambio cuestan 1 punto |
| Penalización no urgente (30) | Cuesta además partir un día por algo sin falta de pedido de venta |

*Ejemplo:* el lunes tiene 200 de 432 minutos ocupados con el mismo granel: coste −30 + 200/432×20 ≈ **−21**. El martes está vacío: coste **0**. El mismo lunes de la semana que viene, vacío: **15**. Se coloca el lunes.

---

## 5. La previsión

### 5.1 Cómo se calcula

Con un producto de ejemplo:

1. **Nivel**: lo vendido en las últimas 52 semanas → 52.000.
2. **Tendencia**: se comparan los tres últimos años (52.000, 46.000, 40.000). Pesa doble la comparación más reciente: (1,15 + 2 × 1,13) / 3 ≈ 1,137. Con amortiguación 0,5 el factor es 1,068.
3. **Reparto por semanas**: según en qué semanas se vendió el último año. Si la semana 20 se llevó el 2,5 % del año…
4. **Base** de la semana 20 = 52.000 × 1,068 × 2,5 % ≈ 1.388.
5. **Ajuste**, si lo hay (×1,2 → 1.666).

Se suma la venta propia y la de la distribuidora. La semana en curso no cuenta como historia.

### 5.2 Ajustes de previsión

Para lo que la historia no sabe: una promoción, un cliente que se pierde, un producto nuevo. **Consultar → Ajustes de previsión**.

| Caso | Qué poner |
|---|---|
| Promoción de dos semanas, +30 % en un producto | Eje Producto, su código, desde/hasta, Factor 1,3 |
| Una familia baja un 20 % desde junio | Eje Familia, desde junio, sin «hasta», Factor 0,8 |
| Producto nuevo sin historia | Eje Producto, **Cantidad anual** 12.000 |

*Ajusta venta propia* y *Ajusta distribuidora* dicen a qué venta afecta. Si coinciden varios, manda el más concreto: producto antes que familia, y familia antes que «todos». Ponga siempre el **motivo**. Después, **Recalcular previsión** y **Recalcular plan**.

### 5.3 Cómo leer la pantalla Previsiones semanales

| Columna | Qué es |
|---|---|
| Base propia / Base DT | Lo que sale de la historia, sin ajustes |
| Previsión propia / DT | Lo mismo con los ajustes |
| Previsión | La suma: lo que usa el plan |
| Tiene ajuste | Esa semana la ha cambiado un ajuste |

**Conclusiones:**

- *Base y previsión distintas* → hay un ajuste; compruebe que sigue vigente.
- *Previsión 0 en un producto que se vende* → no tiene ventas en las últimas 52 semanas, o no está en el universo del plan.
- *Base DT a 0 en un producto que vende la distribuidora* → su referencia no está vigente o no se han importado las ventas.
- *Un pico raro en una semana* → el año pasado hubo un pedido excepcional. Corríjalo con un factor menor que 1 para esa semana.

---

## 6. Pestaña Plan

Muestra 13 semanas desde la elegida y solo los productos que tienen algo en ellas. Hay un buscador por código o descripción.

### 6.1 La cabecera de cada producto

Código, **política** (Cobertura, Stock fijo, Bajo pedido o Se compra), descripción, **Stock** (almacén más distribuidora), **Vencida** (pedidos de ensamblado con fecha pasada: no cuentan), formato y línea.

### 6.2 Las cuatro líneas de cada casilla

| Línea | Qué es |
|---|---|
| **Previsión** | Venta esperada esa semana |
| **Ped. ensamblado** | Lo que ya hay en pedidos de ensamblado abiertos que vencen esa semana |
| **Propuesta** | Lo que el plan sugiere fabricar. Si además hay pedido de ensamblado, se ve atenuada porque **no cuenta** |
| **Stock inicio** | Stock previsto el lunes |

La cuenta de una semana a la siguiente es:

> **Stock de la semana siguiente = Stock inicio + (Ped. ensamblado, o Propuesta si no hay) − Previsión**

Colores: casilla azul = hay pedidos de ensamblado; verde = hay propuesta; rayada = cancelada; stock en rojo = negativo.

### 6.3 Ejemplo leído paso a paso

Formato con seguridad 2 semanas, cobertura 4 y 12 fabricaciones anuales. Venta anual 52.000 (1.000 por semana). Lote mínimo = 52.000 / 12 = 4.333.

| | S1 | S2 | S3 | S4 | S5 |
|---|---|---|---|---|---|
| Previsión | 1.000 | 1.000 | 1.000 | 1.000 | 1.000 |
| Ped. ensamblado | | | | | |
| Propuesta | **4.333** | | | | **4.333** |
| Stock inicio | 1.500 | 4.833 | 3.833 | 2.833 | 1.833 |

- **S1**: las 2 semanas de seguridad venden 2.000, más que los 1.500 que hay → hay que fabricar. Cubrir 4 semanas son 4.000 − 1.500 = 2.500, pero el lote mínimo es 4.333, así que propone 4.333.
- **S2 a S4**: el stock cubre de sobra la seguridad → nada.
- **S5**: 1.833 < 2.000 → vuelve a proponer.

**Conclusión:** este producto se fabrica cada 4 semanas. Si le parece demasiado a menudo, baje las fabricaciones anuales del formato (lotes más grandes) o suba la cobertura.

### 6.4 Las reglas según la política

Se aplica la primera que corresponda:

1. **Se compra** (el producto se repone por compra): nunca propone fabricarlo.
2. **Stock fijo** (directiva *Cant. fija pedido* con cantidad de pedido): si el stock inicio es menor que el *punto de pedido*, propone la *cantidad de pedido*. No mira la previsión para decidir.
3. **Bajo pedido** (forzada, o automática y venta anual por debajo del límite del formato): solo en la **primera semana** propone lo que falta para servir los pedidos de venta: pendiente de servir − stock del almacén.
4. **Cobertura** (el resto): como en el ejemplo.

Además:

- Un **pedido de ensamblado cuenta en la semana en que vence**. Si el planificador lo creó para una semana anterior en la que no cabía, el plan no vuelve a proponer lo mismo en las semanas de en medio. *Ejemplo:* faltan 1.000 esta semana y el pedido de 1.000 vence la próxima: esta semana propone 0. Si faltan 1.500, propone los 500 restantes (o el lote mínimo, si es mayor).
- Los **pedidos de venta pendientes solo se restan en Bajo pedido**. En cobertura y stock fijo manda la previsión.
- Un pedido de ensamblado **manual** en una semana posterior anula las propuestas de las semanas anteriores (cobertura y bajo pedido). Uno creado por el planificador no.
- La semana en curso resta su previsión **completa**, aunque ya haya pasado parte: a final de semana puede verse un poco pesimista.

### 6.5 Botones

| Botón | Para qué |
|---|---|
| Por qué (o doble clic) | La explicación con las cifras de esa semana |
| Cancelar o recuperar semana | Esa semana no propone; el plan del producto se rehace al momento |
| Pedidos de ensamblado | Los del producto |
| Recalcular previsión / Recalcular plan | Rehacen el cálculo |
| Actualizar | Vuelve a leer el plan sin recalcularlo |

### 6.6 Conclusiones que puede sacar del Plan

| Lo que ve | Qué significa | Qué hacer |
|---|---|---|
| Stock en rojo en S1 o S2 | Riesgo inmediato de rotura | Fabricar ya: compruebe que está en el tablero y sin falta de material |
| Stock en rojo en semanas lejanas sin propuesta | La regla no está proponiendo (bajo pedido, se compra, semana cancelada o pedido manual posterior) | Doble clic y lea el motivo |
| Stock en rojo en bajo pedido | Normal: no se fabrica por previsión | Nada, salvo que deba pasar a cobertura |
| «Vencida» en la cabecera | Pedidos de ensamblado con fecha pasada que no cuentan | Registrarlos, borrarlos o cambiar su fecha, y recalcular |
| Stock que crece semana a semana | Lote mínimo o cobertura demasiado grandes, o previsión a la baja | Revisar el formato |
| Propuestas todas las semanas | Cobertura igual o muy cercana a la seguridad, o lote pequeño | Separar cobertura y seguridad |
| Ningún producto propone | Semanas de seguridad y cobertura a 0, o previsión sin calcular | Sección 4.2; recalcular la previsión |

---

## 7. Pestaña Tablero

Una semana: filas por línea, columnas por día y una columna **Pendiente de día**.

### 7.1 Las tarjetas

Cada tarjeta es una fabricación: punto de color (material), producto, origen (*Manual*, *Planificador* o *Propuesta*), descripción, unidades y minutos. Si pone **«Después de su semana»**, se fabrica más tarde de cuando hacía falta.

La **línea de la tarjeta** distingue pedido manual, pedido del planificador y propuesta (leyenda encima de la rejilla).

Cada celda muestra los minutos ocupados frente a la capacidad. Con **marco naranja y ⚠** tiene avisos: exceso de capacidad, día sin capacidad, cambios de formato o limpiezas. Entre dos tarjetas, una **línea amarilla** marca un cambio de formato y una **azul**, una limpieza por cambio de granel; si coinciden, la línea es amarilla con el último tercio azul. Al pasar el ratón dice de cuál a cuál.

### 7.2 Botones

| Botón | Para qué |
|---|---|
| Generar propuesta | Coloca en líneas y días lo pendiente del plan de las semanas de la ventana. Si ya hay una, pregunta |
| Crear pedidos de ensamblado | Convierte en pedidos de BC lo que tiene día; lo que no lo tiene vuelve a quedar pendiente |
| Abrir | El documento o la propuesta elegida |
| Material / Por qué esta cantidad (o doble clic) | El detalle de la tarjeta |
| Detalle sin colocar | La lista completa, exportable a Excel |
| Elaboraciones › | De qué elaboración sale el granel de cada embotellado |
| Actualizar | Vuelve a leer los datos de BC |

**La propuesta es una sola y común a todos los usuarios.** Generar otra borra la anterior, incluido lo movido a mano.

Puede **arrastrar** tarjetas de un día a otro o cambiar su orden, siempre dentro de su línea. Soltarla en *Pendiente de día* la deja sin día: sigue en su semana, pero no ocupa línea (un pedido de ensamblado sin día vence el último laborable).

**Lo que no cabe en la semana** pasa solo a la primera semana posterior con hueco (hasta 8 más). Si algo hace falta para un pedido de venta, se coloca antes de la fecha del pedido y desplaza lo propuesto que no es para pedidos. Si aun así no cabe a tiempo, la tarjeta avisa: **No llega al pedido del…** No se mueven solos los pedidos de ensamblado ni lo que usted haya colocado a mano.

### 7.3 Sin colocar

El botón **⚠ n** de la esquina abre la lista, agrupada por motivo. Al pasar el ratón se ve **de dónde sale**: origen, semana del plan y la regla que la propuso.

| Motivo | Qué pasa | Qué hacer |
|---|---|---|
| Formato sin línea / Línea no válida | El formato no dice dónde se embotella | Poner la línea en el formato |
| Pedido con una línea que no es de embotellado | La línea de fabricación del pedido no existe en Líneas | Arrastrarlo a un día de su línea |
| Formato sin velocidad | No hay botellas por hora | Ponerlas en el formato |
| Sin minutos de línea esta semana | Ningún día tiene capacidad | Revisar minutos, % útil y calendario |
| No cabe en un día | Necesita más minutos que el mejor día | Revisar la velocidad o ponerla a mano (quedará con ⚠) o partirla en dos pedidos |
| Sin hueco esta semana | La línea ya está llena | No hay hueco tampoco en las 8 semanas siguientes: falta capacidad en esa línea |
| Ahora cabe | Ya hay sitio | Generar propuesta o arrastrarla |

En *Detalle sin colocar* están además los minutos que necesita, los del mejor día, los libres, si falta para pedidos de venta, si hay déficit y la puntuación.

*Ejemplo:* «Necesita 87 min en la línea L3 y el día con más hueco tiene 45 min libres». Conclusión: L3 está saturada esa semana. Ordene la lista por *Falta pedido* y *Déficit*: si la que no cabe es urgente, mueva a otra semana una tarjeta que no lo sea.

### 7.4 Elaboraciones

Un bloque por embotellado de la semana con su granel y de dónde sale:

| Marca | Significa |
|---|---|
| ← Stock | Sale de lo que hay |
| ← Elaboración … ✓ | Termina antes del día |
| ← Elaboración … ◯ | Termina el mismo día: muy justo |
| ← Elaboración … ✗ (rojo) | Termina tarde |
| ✗ sin cubrir | No hay nada que lo cubra |

El reparto es por orden: primero el stock y después las elaboraciones por fecha.

**Conclusiones:** un ✗ tarde se arregla adelantando la elaboración o retrasando el embotellado; un ✗ sin cubrir, creando la elaboración en *Graneles*; muchos ◯ indican que conviene subir los días de antelación.

### 7.5 Conclusiones que puede sacar del Tablero

| Lo que ve | Conclusión |
|---|---|
| Una línea llena y otras vacías | Cuello de botella en esa línea: valore turnos o revise qué formatos van a ella |
| Muchos cambios de formato | Demasiado partido: suba la penalización por partir o no lo permita |
| Muchas «Después de su semana» | Falta capacidad o la ventana empieza tarde |
| Muchos puntos rojos | El plan es correcto, pero falta material: vaya a Insumos antes de confirmar |
| Todo colocado y verde | Puede crear los pedidos de ensamblado |

---

## 8. El material: colores y detalle

| Punto | Significa | ¿Se puede fabricar? | Qué hacer |
|---|---|---|---|
| Verde | Hay material | Sí | Nada |
| Naranja | Llega una compra antes del día | Sí, si llega | Confirmar con el proveedor |
| Anillo morado | **Posible**: lo cubre un pedido de granel ya creado, si termina a tiempo | Sí, si se cumple | Vigilar esa elaboración |
| Lila | Falta elaborar granel; hay material para elaborarlo | Sí, pero hay que crear la elaboración | Pestaña Graneles |
| Rojo | Falta material, la compra está vencida o la elaboración termina tarde | No | Comprar, reclamar o mover la fabricación |
| Gris | Sin lista de materiales o sin calcular | No se sabe | Revisar la L.M. del producto |

La tarjeta toma el color del **peor** de sus componentes. Una falta de menos del 1 % (y como máximo 0,5) no cuenta.

### 8.1 Detalle de material (doble clic)

Arriba, por qué se fabrica esa cantidad. Debajo, una fila por componente con **Necesidad** y con qué se cubre: **stock**, **compra**, **planificado** (granel con pedido), **elaborar** y **falta**.

*Ejemplo:* un embotellado de 10.000 botellas.

| Componente | Necesidad | Stock | Compra | Falta | Estado |
|---|---|---|---|---|---|
| Botella | 10.000 | 6.000 | 3.000 | 1.000 | Falta material |
| Tapón | 10.000 | 10.000 | | | Hay material |
| Granel (L) | 7.500 | 7.500 | | | Hay material |

**Conclusión:** la tarjeta sale roja solo por 1.000 botellas. Puede pedirlas, o fabricar 9.000 ahora y el resto más tarde.

El material se reparte entre las fabricaciones **por orden**: las primeras se llevan el stock. Si mueve una tarjeta antes, puede pasar de rojo a verde y otra al revés.

---

## 9. Pestaña Graneles

Una fila por granel y una columna por día de la semana, más **Stock** y **Sobrante**.

| En la celda | Qué es |
|---|---|
| Necesidad | Lo que consumen los embotellados de ese día |
| Abierta | Elaboración que ya tiene pedido de ensamblado |
| Elaborar | Lo que falta por lanzar (juntando los días configurados) |
| Empezar | Fecha en la que hay que empezar |
| Saldo | Lo que quedará |

| Color de la celda | Significa | Qué hacer |
|---|---|---|
| Cubierto | Hay bastante | Nada |
| Hay que elaborar | Aún da tiempo | Crear la elaboración antes de la fecha de empezar |
| Hay que elaborar y el inicio ya ha pasado | Va tarde | Elaborar hoy o retrasar el embotellado |
| Falta granel | La abierta termina tarde o no se cubre | Adelantar la elaboración o mover el embotellado |

Bajo el nombre del granel salen las elaboraciones que hacen falta **después del domingo pero hay que empezar esta semana**. **Sobrante** indica que las elaboraciones abiertas dan más de lo necesario: no se reducen solas, revíselas.

**Botones:** *Crear elaboraciones de la semana*, *Crear la elaboración elegida* (si ya hay una abierta ese día, le suma), *Ver elaboraciones* y *Quién lo consume*. La casilla **Solo los graneles que hay que elaborar** deja la lista de trabajo.

*Ejemplo:* jueves, granel A, «Necesidad 8.000, Elaborar 8.000, Empezar lunes». Conclusión: hay que lanzar la elaboración el lunes; si hoy es martes, la celda sale en «va tarde».

---

## 10. Pestaña Insumos

Botellas, tapones, etiquetas, cajas y demás compras, **semana a semana**.

### 10.1 Qué se tiene en cuenta

- Las fabricaciones del **tablero**: propuestas y pedidos de ensamblado que vencen desde hoy. Los vencidos no cuentan.
- Con **Añadir lo pendiente del plan**, también lo que el plan propone y aún no está en el tablero (repartido de lunes a viernes). **Solo lo del tablero** lo quita.
- Stock de todos los almacenes más el de la distribuidora, y compras pendientes por fecha de recepción. Las compras con fecha pasada cuentan como que llegan.
- Las semanas de **Semanas del cálculo de insumos**.

El cálculo se hace la primera vez que entra y se guarda. **Actualizar** lo rehace.

### 10.2 Cómo se lee

Cabecera: código, descripción, clase, unidad, proveedor, **Stock**, stock de seguridad, directiva y, si falta, **«Falta [fecha] · pedir [fecha]»**.

| Línea | Qué es |
|---|---|
| Necesidad | Lo que consumen las fabricaciones esa semana |
| Recepciones | Compras pendientes que llegan |
| Stock inicio | Stock previsto al empezar la semana |
| Neta | Lo que pide comprar la directiva |
| A pedir | Neta subida al mínimo y múltiplo, con la fecha en que hay que pedirlo |

Casilla rosada = falta; marco rojo = primera falta; importe naranja en recepciones = llega compra; **fecha en rojo = ya debería haberse pedido**.

Las semanas siguientes **dan por hecho que se compra lo propuesto**: su stock inicio incluye el *A pedir* anterior.

### 10.3 Ejemplo

Tapón con directiva Lote a lote, seguridad 1.000, mínimo 5.000, múltiplo 2.000, plazo 2 semanas. Stock 5.000.

| | S1 | S2 | S3 |
|---|---|---|---|
| Necesidad | 3.000 | 5.000 | 2.000 |
| Recepciones | | | |
| Stock inicio | 5.000 | 2.000 | 3.000 |
| Neta | | **4.000** | |
| A pedir | | **6.000** | |

- **S1**: quedan 2.000, por encima de la seguridad → nada.
- **S2**: quedarían −3.000; para volver a 1.000 hacen falta 4.000. El mínimo lo sube a 5.000 y el múltiplo a 6.000.
- **S3**: empieza con 3.000 (2.000 − 5.000 + 6.000).

**Conclusión:** hay que pedir 6.000 para que lleguen en S2; con 2 semanas de plazo, si S2 es la semana que viene la fecha de pedido saldrá en rojo: llame al proveedor o retrase la fabricación.

### 10.4 Botones y conclusiones

| Botón | Para qué |
|---|---|
| Proponer compras en la hoja de demanda | Una línea por insumo y semana. **Borra lo que hubiera en la sección.** Revise y pulse *Realizar mensajes de acción* de BC para crear los pedidos de compra |
| Quién lo consume (o doble clic) | Las fabricaciones que usan ese insumo |
| Compras pendientes | Los pedidos de compra ya lanzados |

La casilla **Solo con falta** está marcada al entrar: desmárquela para ver todos los insumos con movimiento.

| Lo que ve | Conclusión |
|---|---|
| Fecha de pedido en rojo | Urgente: hoy mismo |
| Falta, pero hay recepciones antes | La compra pendiente no basta; amplíela |
| Recepciones con fecha pasada | El proveedor va con retraso: reclamar y corregir la fecha en el pedido (en el tablero sale rojo) |
| A pedir mucho mayor que Neta | El mínimo o múltiplo le está llenando el almacén |
| Muchas compras pequeñas seguidas | Poner cantidad mínima o múltiplo |

---

## 11. Rutina de trabajo

**Cada semana (lunes):**

1. Importar ventas y stock de la distribuidora.
2. Revisar los ajustes de previsión y **Recalcular previsión**.
3. **Recalcular plan**.
4. En **Plan**: stock en rojo de las primeras semanas y «Vencida».
5. En **Tablero**: **Generar propuesta**, revisar *Sin colocar*, ajustar arrastrando.
6. En **Graneles**: crear las elaboraciones de la semana.
7. En **Insumos**: fechas en rojo primero y **Proponer compras**.
8. Con el material resuelto, **Crear pedidos de ensamblado**.

**Cada día:**

- Abrir el **Tablero** y mirar los puntos rojos de hoy y mañana.
- Si avisa de plan desactualizado, **Recalcular plan**.
- **Actualizar** si han cambiado stock, compras o L.M. con el planificador abierto.

---

## 12. «¿Por qué me sale esto?»

| Duda | Causa habitual |
|---|---|
| Un producto no aparece en el plan | Excluido, bloqueado, inactivo, o sin previsión, stock ni pedidos |
| No propone fabricar y el stock es bajo | Es *Se compra* o *Bajo pedido*, semanas a 0, semana cancelada o pedido manual posterior. Doble clic |
| Propone mucho más de lo que falta | Lote mínimo (venta anual / fabricaciones anuales) |
| Dice «Propuesta» y yo ya tengo el pedido en BC | El pedido está en otra semana, otro almacén o vencido |
| No aparece en el tablero | El producto no tiene formato |
| Sábados o domingos laborables | Revisar el calendario base y los minutos de esos días |
| Sale rojo y hay stock | Se lo han llevado fabricaciones anteriores |
| Insumos salen todas las semanas del año | *Semanas del cálculo de insumos* está a 0 |
| Insumos tarda mucho | Reduzca las semanas y deje *Solo lo del tablero*. Al terminar aparece, de momento, un mensaje con los tiempos: envíelo a soporte |
| Falta un insumo en la lista | Desmarque *Solo con falta* |

---

## 13. Glosario

| Término | Significado |
|---|---|
| Cobertura | Semanas de venta para las que se fabrica cada vez |
| Seguridad | Stock mínimo, en semanas (productos) o en unidades (insumos) |
| Lote mínimo | Venta anual / fabricaciones anuales del formato |
| Déficit | El stock previsto queda negativo |
| Ventana | Semanas del plan que se secuencian juntas |
| Bloque | Lo que hace una línea en un día; su formato lo fija la primera fabricación |
| L.M. | Lista de materiales de ensamblado |
| DT | Distribuidora |
| Neta / A pedir | Lo que hace falta / lo que se compra tras mínimo y múltiplo |

---

## 14. Ficheros de apoyo

| Fichero | Qué es |
|---|---|
| `docs/Diseno.md` | Reglas de cálculo y objetos, para desarrollo |
| `docs/Registro-Pruebas.md` | Pruebas hechas y pendientes |
| `docs/Extraer-configuracion-Node.sql` | Saca de Node la configuración que no está en los Excel |
| `docs/Extraer-reaprovisionamiento-Node.py` | Genera `PLN-REAPROV.xlsx` |
| `docs/Comparar-resultados-Node.sql` | Compara resultados de Node y BC |
| `Lineas-Node.json` | Líneas y minutos de Node |
| `PLN-*.xlsx` | Excel de configuración de la extensión anterior y de Node |
