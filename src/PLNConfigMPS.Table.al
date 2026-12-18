namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Location;

/// <summary>
/// Configuración del MPS, la secuenciación y el MRP (un único registro): valores por defecto de
/// seguridad y cobertura, tiempos de la secuenciación y almacén del MRP.
/// </summary>
table 52000 "PLN Config. MPS"
{
    Caption = 'Configuración MPS';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Clave Primaria"; Code[10])
        {
            Caption = 'Clave primaria';
            ToolTip = 'Especifica la clave primaria del registro de configuración.';
        }
        field(15; "Anios Fallback Prevision"; Integer)
        {
            Caption = 'Años atrás sin previsión';
            ToolTip = 'Especifica cuántos años atrás se busca la misma semana cuando una semana no tiene previsión. Si ninguno la tiene, la previsión es 0.';
            MinValue = 0;
            InitValue = 3;
        }
        field(11; "Semanas Horizonte"; Integer)
        {
            Caption = 'Semanas horizonte';
            ToolTip = 'Especifica cuántas semanas abarca la propuesta. Con 0 se usan las semanas del año ISO en curso.';
            MinValue = 0;
            MaxValue = 53;
        }
        field(20; "Sem. Seguridad Alta Def."; Decimal)
        {
            Caption = 'Semanas seguridad T. alta (def.)';
            ToolTip = 'Especifica las semanas de seguridad en temporada alta para los formatos que no las indican.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(21; "Sem. Cobertura Alta Def."; Decimal)
        {
            Caption = 'Semanas cobertura T. alta (def.)';
            ToolTip = 'Especifica las semanas de cobertura en temporada alta para los formatos que no las indican.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(22; "Sem. Seguridad Baja Def."; Decimal)
        {
            Caption = 'Semanas seguridad T. baja (def.)';
            ToolTip = 'Especifica las semanas de seguridad en temporada baja para los formatos que no las indican.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(23; "Sem. Cobertura Baja Def."; Decimal)
        {
            Caption = 'Semanas cobertura T. baja (def.)';
            ToolTip = 'Especifica las semanas de cobertura en temporada baja para los formatos que no las indican.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(31; "Sec. Semanas Ventana"; Integer)
        {
            Caption = 'Ventana secuenciación (semanas)';
            ToolTip = 'Especifica cuántas semanas busca hueco el secuenciador, contadas desde la semana del siguiente día laborable.';
            MinValue = 1;
            MaxValue = 13;
            InitValue = 1;
        }
        field(32; "Sec. % Capacidad Util"; Decimal)
        {
            Caption = '% capacidad útil';
            ToolTip = 'Especifica qué parte de la jornada se considera productiva.';
            DecimalPlaces = 0 : 2;
            MinValue = 1;
            MaxValue = 100;
            InitValue = 90;
        }
        field(33; "Sec. Permitir Partir Bloque"; Boolean)
        {
            Caption = 'Permitir partir bloque';
            ToolTip = 'Especifica si el secuenciador puede meter en un día un formato distinto del que ya tiene la línea, pagando el cambio y la limpieza.';
            InitValue = true;
        }
        field(34; "Sec. Min. Cambio Formato"; Decimal)
        {
            Caption = 'Cambio de formato (min)';
            ToolTip = 'Especifica los minutos de un cambio de formato dentro del día.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 120;
        }
        field(35; "Sec. Min. Limpieza"; Decimal)
        {
            Caption = 'Limpieza (min)';
            ToolTip = 'Especifica los minutos de una limpieza por cambio de granel dentro del día.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 30;
        }
        field(36; "Sec. Min. Minimos Fabricacion"; Decimal)
        {
            Caption = 'Minutos mínimos por fabricación';
            ToolTip = 'Especifica los minutos de línea que ocupa como mínimo una fabricación, aunque su cantidad necesite menos.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 30;
        }
        field(37; "Sec. Botellas Lote Grande"; Decimal)
        {
            Caption = 'Unidades de referencia lote grande';
            ToolTip = 'Especifica las unidades que valen un punto en la prioridad por lote grande: la prioridad suma la cantidad dividida por este valor y multiplicada por su peso.';
            DecimalPlaces = 0 : 0;
            MinValue = 1;
            InitValue = 10000;
        }
        field(38; "Sec. Penaliz. Partir Bloque"; Decimal)
        {
            Caption = 'Penalización partir bloque';
            ToolTip = 'Especifica el coste fijo que suma un hueco cuando colocar la fabricación obliga a partir el bloque de formato o granel del día.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 50;
        }
        field(39; "Sec. Min. por Punto Partir"; Decimal)
        {
            Caption = 'Minutos por punto al partir';
            ToolTip = 'Especifica cuántos minutos de cambio y limpieza suman un punto de coste al partir un bloque.';
            DecimalPlaces = 0 : 2;
            MinValue = 1;
            InitValue = 10;
        }
        field(47; "Sec. Penaliz. Partir No Urg."; Decimal)
        {
            Caption = 'Penalización partir sin falta';
            ToolTip = 'Especifica el coste extra de partir un bloque para una fabricación sin pedidos de venta en falta, para que partan bloque antes las urgentes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 30;
        }
        field(40; "Sec. Peso Falta Pedido"; Decimal)
        {
            Caption = 'Peso falta de pedidos de venta';
            ToolTip = 'Especifica cuánto sube la prioridad de un producto con pedidos de venta en falta.';
            DecimalPlaces = 0 : 2;
            InitValue = 100;
        }
        field(41; "Sec. Peso Deficit Semana"; Decimal)
        {
            Caption = 'Peso déficit de semana';
            ToolTip = 'Especifica cuánto sube la prioridad de un producto con stock proyectado negativo.';
            DecimalPlaces = 0 : 2;
            InitValue = 80;
        }
        field(42; "Sec. Peso Agrupar Granel"; Decimal)
        {
            Caption = 'Peso agrupar granel';
            ToolTip = 'Especifica el premio por colocar un producto en un día de la línea con el mismo granel.';
            DecimalPlaces = 0 : 2;
            InitValue = 30;
        }
        field(43; "Sec. Peso Equilibrio Lineas"; Decimal)
        {
            Caption = 'Peso equilibrio de líneas';
            ToolTip = 'Especifica cuánto penaliza colocar en un día de línea ya cargado.';
            DecimalPlaces = 0 : 2;
            InitValue = 20;
        }
        field(44; "Sec. Peso Lote Grande"; Decimal)
        {
            Caption = 'Peso lote grande';
            ToolTip = 'Especifica cuánto sube la prioridad por cada 10.000 unidades del lote.';
            DecimalPlaces = 0 : 2;
            InitValue = 10;
        }
        field(45; "Sec. Peso Desplazar Semana"; Decimal)
        {
            Caption = 'Peso desplazar semana';
            ToolTip = 'Especifica cuánto penaliza cada semana que se retrasa la fabricación respecto a la propuesta.';
            DecimalPlaces = 0 : 2;
            InitValue = 15;
        }
        field(46; "Sec. Peso Agregar Producto"; Decimal)
        {
            Caption = 'Peso agregar mismo producto';
            ToolTip = 'Especifica cuánto sube la prioridad por cada propuesta del mismo producto que se junta en una sola fabricación.';
            DecimalPlaces = 0 : 2;
            InitValue = 25;
        }
        field(50; "Sec. Min. Capacidad Lunes"; Decimal)
        {
            Caption = 'Capacidad lunes (min)';
            ToolTip = 'Especifica los minutos de jornada del lunes. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 480;
        }
        field(51; "Sec. Min. Capacidad Martes"; Decimal)
        {
            Caption = 'Capacidad martes (min)';
            ToolTip = 'Especifica los minutos de jornada del martes. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 480;
        }
        field(52; "Sec. Min. Capacidad Miercoles"; Decimal)
        {
            Caption = 'Capacidad miércoles (min)';
            ToolTip = 'Especifica los minutos de jornada del miércoles. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 480;
        }
        field(53; "Sec. Min. Capacidad Jueves"; Decimal)
        {
            Caption = 'Capacidad jueves (min)';
            ToolTip = 'Especifica los minutos de jornada del jueves. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 480;
        }
        field(54; "Sec. Min. Capacidad Viernes"; Decimal)
        {
            Caption = 'Capacidad viernes (min)';
            ToolTip = 'Especifica los minutos de jornada del viernes. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 480;
        }
        field(55; "Sec. Min. Capacidad Sabado"; Decimal)
        {
            Caption = 'Capacidad sábado (min)';
            ToolTip = 'Especifica los minutos de jornada del sábado. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 0;
        }
        field(56; "Sec. Min. Capacidad Domingo"; Decimal)
        {
            Caption = 'Capacidad domingo (min)';
            ToolTip = 'Especifica los minutos de jornada del domingo. Un día laborable extra del calendario con 0 minutos toma la media de lunes a viernes.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
            InitValue = 0;
        }
        field(60; "Categoria Botella"; Code[20])
        {
            Caption = 'Categoría botella';
            ToolTip = 'Especifica la categoría de producto de las botellas. La asignación de formatos toma el atributo de envase de los componentes de la L.M. de ensamblado con esta categoría.';
            TableRelation = "Item Category";
        }
        field(61; "Categoria Caja"; Code[20])
        {
            Caption = 'Categoría caja';
            ToolTip = 'Especifica la categoría de producto de las cajas. La asignación de formatos toma el atributo de envase de los componentes de la L.M. de ensamblado con esta categoría.';
            TableRelation = "Item Category";
        }
        field(62; "Formato Sin Asignar"; Code[20])
        {
            Caption = 'Formato sin asignar';
            ToolTip = 'Especifica el formato comodín, sin línea, que recibe el producto acabado al que la asignación no le encuentra formato (sin botella, sin caja o con una pareja de atributos que no existe).';
            TableRelation = "PLN Formato";
        }
        field(70; "Almacen MRP"; Code[10])
        {
            Caption = 'Almacén MRP';
            ToolTip = 'Especifica el almacén de los componentes para el MRP: su inventario es el stock inicial y sus pedidos de compra son las recepciones.';
            TableRelation = Location;
        }
    }

    keys
    {
        key(PK; "Clave Primaria")
        {
            Clustered = true;
        }
    }

    procedure GetSetup()
    begin
        if not Get() then begin
            Init();
            Insert();
        end;
    end;
}
