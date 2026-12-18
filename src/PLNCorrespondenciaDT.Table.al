namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Código de cada producto en la distribuidora (DT) y su estado allí, importados del Excel de DT.
/// Si el estado no es «Alta», la previsión de DT del producto es 0.
/// </summary>
table 52008 "PLN Correspondencia DT"
{
    Caption = 'Correspondencia DT';
    DataClassification = CustomerContent;
    LookupPageId = "PLN Correspondencias DT";
    DrillDownPageId = "PLN Correspondencias DT";

    fields
    {
        field(1; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el producto de AND.';
            TableRelation = Item;
        }
        field(2; "Cod. Producto DT"; Code[20])
        {
            Caption = 'Cód. producto DT';
            ToolTip = 'Especifica el código del producto en la distribuidora.';
        }
        field(3; "Estado DT"; Text[30])
        {
            Caption = 'Estado DT';
            ToolTip = 'Especifica el estado del producto en la distribuidora. Solo «Alta» lo mantiene vivo en la previsión de DT.';
        }
        field(10; "Importado El"; DateTime)
        {
            Caption = 'Importado el';
            ToolTip = 'Especifica cuándo se importó la línea por última vez.';
            Editable = false;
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
        key(PK; "No. Producto")
        {
            Clustered = true;
        }
    }

    var
        AltaTok: Label 'Alta', Locked = true;

    /// <summary>
    /// Indica si el lado DT del producto está activo (estado «Alta» en la distribuidora).
    /// </summary>
    procedure DTActivo(): Boolean
    begin
        exit("Estado DT".Trim().ToUpper() = AltaTok.ToUpper());
    end;
}
