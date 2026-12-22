namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;

/// <summary>
/// Previsión de venta por producto y semana, que escribe el motor de previsión: la base de cada
/// lado (venta propia y distribuidora), la previsión de cada lado tras los ajustes y la final.
/// </summary>
table 53003 "PLF Prevision Semanal"
{
    Caption = 'Previsión semanal';
    DataClassification = CustomerContent;
    LookupPageId = "PLF Previsiones Semanales";
    DrillDownPageId = "PLF Previsiones Semanales";

    fields
    {
        field(1; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el producto.';
            TableRelation = Item;
        }
        field(2; Lunes; Date)
        {
            Caption = 'Semana del';
            ToolTip = 'Especifica el lunes de la semana prevista.';
        }
        field(10; "Base Propia"; Decimal)
        {
            Caption = 'Base venta propia';
            ToolTip = 'Especifica la venta propia que calcula el motor para la semana, antes de los ajustes.';
            DecimalPlaces = 0 : 2;
        }
        field(11; "Base DT"; Decimal)
        {
            Caption = 'Base distribuidora';
            ToolTip = 'Especifica la venta de la distribuidora que calcula el motor para la semana, antes de los ajustes.';
            DecimalPlaces = 0 : 2;
        }
        field(12; "Prevision Propia"; Decimal)
        {
            Caption = 'Previsión venta propia';
            ToolTip = 'Especifica la venta propia prevista, con los ajustes aplicados.';
            DecimalPlaces = 0 : 2;
        }
        field(13; "Prevision DT"; Decimal)
        {
            Caption = 'Previsión distribuidora';
            ToolTip = 'Especifica la venta de la distribuidora prevista, con los ajustes aplicados. Es 0 si el producto no está de alta en la distribuidora.';
            DecimalPlaces = 0 : 2;
        }
        field(14; Prevision; Decimal)
        {
            Caption = 'Previsión';
            ToolTip = 'Especifica la previsión de venta de la semana: venta propia más distribuidora. Es la que usa el plan de fabricación.';
            DecimalPlaces = 0 : 2;
        }
        field(15; "Tiene Ajuste"; Boolean)
        {
            Caption = 'Ajustada';
            ToolTip = 'Especifica si algún ajuste de previsión ha cambiado la semana.';
        }
        field(20; "Descripcion Producto"; Text[100])
        {
            Caption = 'Descripción';
            ToolTip = 'Especifica la descripción del producto.';
            FieldClass = FlowField;
            CalcFormula = lookup(Item.Description where("No." = field("No. Producto")));
            Editable = false;
        }
    }

    keys
    {
        key(PK; "No. Producto", Lunes)
        {
            Clustered = true;
            SumIndexFields = Prevision;
        }
        key(Semana; Lunes) { }
    }
}
