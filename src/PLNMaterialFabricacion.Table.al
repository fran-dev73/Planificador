namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Material de cada fabricación por componente: lo que necesita y lo que queda disponible cuando le
/// toca en la cola de consumo. Solo en memoria.
/// </summary>
table 52017 "PLN Material Fabricacion"
{
    Caption = 'Material de la fabricación';
    TableType = Temporary;
    DataClassification = CustomerContent;
    LookupPageId = "PLN Material Fabricacion";
    DrillDownPageId = "PLN Material Fabricacion";

    fields
    {
        field(1; "No. Linea"; Integer)
        {
            Caption = 'Nº línea';
            ToolTip = 'Especifica el número de la línea.';
        }
        field(2; "No. Componente"; Code[20])
        {
            Caption = 'Nº componente';
            ToolTip = 'Especifica el componente.';
            TableRelation = Item;
        }
        field(3; Descripcion; Text[100])
        {
            Caption = 'Descripción';
            ToolTip = 'Especifica la descripción del componente.';
        }
        field(4; "Fecha Necesidad"; Date)
        {
            Caption = 'Fecha de necesidad';
            ToolTip = 'Especifica el día en que hace falta el componente.';
        }
        field(5; Necesario; Decimal)
        {
            Caption = 'Necesario';
            ToolTip = 'Especifica las unidades (base) del componente que necesita la fabricación.';
            DecimalPlaces = 0 : 5;
        }
        field(6; "A Fecha"; Decimal)
        {
            Caption = 'A fecha';
            ToolTip = 'Especifica el stock del componente que le queda a esta fabricación cuando le llega su turno, después de lo que se llevan las anteriores.';
            DecimalPlaces = 0 : 5;
        }
        field(7; Falta; Decimal)
        {
            Caption = 'Falta';
            ToolTip = 'Especifica las unidades que faltan para cubrir la fabricación contando las recepciones a tiempo.';
            DecimalPlaces = 0 : 5;
        }
        field(8; "Stock Real"; Decimal)
        {
            Caption = 'Real';
            ToolTip = 'Especifica el inventario físico actual del componente en los almacenes del MPS, sin descontar lo comprometido.';
            DecimalPlaces = 0 : 5;
        }
        field(9; "Con Recepciones"; Decimal)
        {
            Caption = 'Con recepciones';
            ToolTip = 'Especifica lo que queda a fecha más las compras que llegan antes del día de la fabricación (no vencidas) y aún no se han llevado las anteriores.';
            DecimalPlaces = 0 : 5;
        }
        field(10; Estado; Enum "PLN Estado Material")
        {
            Caption = 'Estado';
            ToolTip = 'Especifica el semáforo del componente: hay material, llega compra a tiempo, falta elaborar granel o falta material.';
        }
        field(11; "No. Documento"; Code[20])
        {
            Caption = 'Nº pedido de ensamblado';
            ToolTip = 'Especifica el pedido de ensamblado que necesita el componente.';
        }
    }

    keys
    {
        key(PK; "No. Linea")
        {
            Clustered = true;
        }
    }
}
