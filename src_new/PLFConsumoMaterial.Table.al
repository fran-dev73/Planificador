namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;

/// <summary>
/// Consumo de un componente por una fabricación: cuánto necesita y con qué se cubre (stock, compra
/// que llega, granel por elaborar o nada). Da el semáforo de material y el detalle de material.
/// </summary>
table 53009 "PLF Consumo Material"
{
    Caption = 'Consumo de material';
    DataClassification = CustomerContent;
    TableType = Temporary;

    fields
    {
        field(1; "No. Mov. Fabricacion"; Integer)
        {
            Caption = 'Nº fabricación';
            ToolTip = 'Especifica la fabricación que consume.';
        }
        field(2; "No. Componente"; Code[20])
        {
            Caption = 'Componente';
            ToolTip = 'Especifica el componente consumido.';
            TableRelation = Item;
        }
        field(3; "No. Mov. Origen"; Integer)
        {
            Caption = 'Nº elaboración que cubre';
            ToolTip = 'Especifica, en la relación entre fabricaciones y elaboraciones, la elaboración que cubre esta parte del consumo: 0 = stock, -1 = no la cubre nada. En el consumo es 0.';
        }
        field(10; Fecha; Date)
        {
            Caption = 'Fecha';
            ToolTip = 'Especifica cuándo se consume el componente.';
        }
        field(11; Nivel; Integer)
        {
            Caption = 'Nivel';
            ToolTip = 'Especifica el nivel del componente en las listas de materiales.';
        }
        field(12; "Orden Cola"; Integer)
        {
            Caption = 'Orden en la cola';
            ToolTip = 'Especifica el orden de la fabricación en la cola de consumo de su día.';
        }
        field(13; "No. Documento"; Code[20])
        {
            Caption = 'Nº documento';
            ToolTip = 'Especifica el pedido de ensamblado de la fabricación, si lo tiene.';
        }
        field(20; Necesidad; Decimal)
        {
            Caption = 'Necesidad';
            ToolTip = 'Especifica cuánto consume la fabricación, en la unidad base del componente.';
            DecimalPlaces = 0 : 5;
        }
        field(21; "Cubierto Stock"; Decimal)
        {
            Caption = 'Con stock';
            ToolTip = 'Especifica la parte que se cubre con el stock del almacén.';
            DecimalPlaces = 0 : 5;
        }
        field(22; "Cubierto Compra"; Decimal)
        {
            Caption = 'Con compra que llega';
            ToolTip = 'Especifica la parte que se cubre con pedidos de compra que llegan antes.';
            DecimalPlaces = 0 : 5;
        }
        field(23; "Cubierto Elaborar"; Decimal)
        {
            Caption = 'Con granel por elaborar';
            ToolTip = 'Especifica la parte que se cubre con el granel que se propone elaborar.';
            DecimalPlaces = 0 : 5;
        }
        field(25; "Cubierto Planificado"; Decimal)
        {
            Caption = 'Con granel planificado';
            ToolTip = 'Especifica la parte que se cubre con un pedido de ensamblado abierto del componente que termina ese día o que se adelanta de uno posterior: se cumple si ese pedido se termina a tiempo.';
            DecimalPlaces = 0 : 5;
        }
        field(24; Falta; Decimal)
        {
            Caption = 'Falta';
            ToolTip = 'Especifica la parte que no se cubre con nada.';
            DecimalPlaces = 0 : 5;
        }
        field(30; Estado; Enum "PLF Estado Material")
        {
            Caption = 'Estado';
            ToolTip = 'Especifica el peor tramo con que se cubre el consumo.';
        }
        field(40; "Descripcion Componente"; Text[100])
        {
            Caption = 'Descripción';
            ToolTip = 'Especifica la descripción del componente.';
            FieldClass = FlowField;
            CalcFormula = lookup(Item.Description where("No." = field("No. Componente")));
            Editable = false;
        }
    }

    keys
    {
        key(PK; "No. Mov. Fabricacion", "No. Componente", "No. Mov. Origen")
        {
            Clustered = true;
        }
        key(Componente; "No. Componente", Fecha) { }
        key(Cola; "No. Componente", Fecha, "Orden Cola", "No. Documento") { }
    }
}
