namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;

/// <summary>
/// Necesidad de un componente (granel o insumo) en una fecha: lo que piden las fabricaciones, lo
/// que entra, el saldo y lo que hay que elaborar o pedir. Por días sale del cálculo de material;
/// el resumen semanal usa la misma tabla con la fecha del lunes.
/// </summary>
table 53008 "PLF Necesidad Material"
{
    Caption = 'Necesidad de material';
    DataClassification = CustomerContent;
    TableType = Temporary;

    fields
    {
        field(1; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el componente.';
            TableRelation = Item;
        }
        field(2; Fecha; Date)
        {
            Caption = 'Fecha';
            ToolTip = 'Especifica el día de la necesidad o, en el resumen semanal, el lunes de la semana.';
        }
        field(10; Nivel; Integer)
        {
            Caption = 'Nivel';
            ToolTip = 'Especifica el nivel del componente en las listas de materiales: 1 si lo consume un embotellado, 2 si lo consume un granel, y así.';
        }
        field(11; "Es Granel"; Boolean)
        {
            Caption = 'Granel';
            ToolTip = 'Especifica si el componente es un granel que se elabora.';
        }
        field(12; Fabricable; Boolean)
        {
            Caption = 'Fabricable';
            ToolTip = 'Especifica si el componente se fabrica con pedido de ensamblado en vez de comprarse.';
        }
        field(20; "Existencias Inicio"; Decimal)
        {
            Caption = 'Stock al empezar';
            ToolTip = 'Especifica el saldo del componente antes de la fecha.';
            DecimalPlaces = 0 : 5;
        }
        field(21; "Necesidad Bruta"; Decimal)
        {
            Caption = 'Necesidad';
            ToolTip = 'Especifica cuánto consumen las fabricaciones en la fecha.';
            DecimalPlaces = 0 : 5;
        }
        field(22; Recepciones; Decimal)
        {
            Caption = 'Compras que llegan';
            ToolTip = 'Especifica lo que llega de pedidos de compra pendientes.';
            DecimalPlaces = 0 : 5;
        }
        field(23; Produccion; Decimal)
        {
            Caption = 'Fabricado';
            ToolTip = 'Especifica lo que producen los pedidos de ensamblado abiertos del componente ese día, menos lo que ya cubrió antes, tarde, una necesidad anterior.';
            DecimalPlaces = 0 : 5;
        }
        field(24; Saldo; Decimal)
        {
            Caption = 'Saldo';
            ToolTip = 'Especifica el saldo del componente al acabar la fecha.';
            DecimalPlaces = 0 : 5;
        }
        field(25; "Stock Seguridad"; Decimal)
        {
            Caption = 'Stock de seguridad';
            ToolTip = 'Especifica el stock de seguridad del componente en el almacén.';
            DecimalPlaces = 0 : 5;
        }
        field(26; Neta; Decimal)
        {
            Caption = 'Necesidad neta';
            ToolTip = 'Especifica lo que falta: necesidad menos stock y entradas. En el resumen semanal de compras suma el stock de seguridad.';
            DecimalPlaces = 0 : 5;
        }
        field(30; "A Elaborar"; Decimal)
        {
            Caption = 'A elaborar';
            ToolTip = 'Especifica cuánto granel se propone elaborar en una elaboración que junta lo que hay que elaborar este día y los siguientes (días que se juntan en una elaboración de la configuración). Va en el primer día.';
            DecimalPlaces = 0 : 5;
        }
        field(31; "A Pedir"; Decimal)
        {
            Caption = 'A pedir';
            ToolTip = 'Especifica cuánto se propone comprar según la directiva de reaprovisionamiento, subido a la cantidad mínima y al múltiplo.';
            DecimalPlaces = 0 : 5;
        }
        field(32; "Fecha Inicio"; Date)
        {
            Caption = 'Fecha de inicio';
            ToolTip = 'Especifica cuándo hay que empezar a elaborar el granel para tenerlo en la fecha.';
        }
        field(33; "Fecha Pedido"; Date)
        {
            Caption = 'Fecha de pedido';
            ToolTip = 'Especifica cuándo hay que pedir el insumo para tenerlo a tiempo, según los plazos de BC.';
        }
        field(34; Sobrante; Decimal)
        {
            Caption = 'Sobrante';
            ToolTip = 'Especifica lo que sobra de las elaboraciones abiertas: nunca se reduce un pedido de ensamblado, solo se avisa.';
            DecimalPlaces = 0 : 5;
        }
        field(35; "Adelantado Orden"; Decimal)
        {
            Caption = 'Cubierto por una elaboración posterior';
            ToolTip = 'Especifica la parte de lo que falta que cubre una elaboración abierta que termina más tarde: no se vuelve a proponer, pero llega tarde.';
            DecimalPlaces = 0 : 5;
        }
        field(36; Fabricar; Decimal)
        {
            Caption = 'Fabricar';
            ToolTip = 'Especifica lo que falta ese día y hay que elaborar o fabricar.';
            DecimalPlaces = 0 : 5;
        }
        field(37; "Fecha Recepcion"; Date)
        {
            Caption = 'Fecha de recepción';
            ToolTip = 'Especifica cuándo tiene que llegar la compra propuesta: el primer día de la semana en que el insumo baja de lo que pide su directiva de reaprovisionamiento.';
        }
        field(38; "Directiva Reaprov."; Enum "Reordering Policy")
        {
            Caption = 'Directiva de reaprovisionamiento';
            ToolTip = 'Especifica con qué directiva de reaprovisionamiento de BC se ha calculado la compra propuesta.';
        }
    }

    keys
    {
        key(PK; "No. Producto", Fecha)
        {
            Clustered = true;
        }
        key(Nivel; Nivel, "No. Producto", Fecha) { }
        key(Fecha; Fecha, "No. Producto") { }
    }
}
