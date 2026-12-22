namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;

/// <summary>
/// Código de cada producto en la distribuidora y su estado allí, importados de su Excel. Si el
/// producto no está de alta en la distribuidora, su previsión de la distribuidora es 0.
/// </summary>
table 53010 "PLF Correspondencia DT"
{
    Caption = 'Producto en la distribuidora';
    DataClassification = CustomerContent;
    LookupPageId = "PLF Correspondencias DT";
    DrillDownPageId = "PLF Correspondencias DT";

    fields
    {
        field(1; "No. Producto"; Code[20])
        {
            Caption = 'Nº producto';
            ToolTip = 'Especifica el producto en BC.';
            TableRelation = Item;
        }
        field(2; "Cod. Producto DT"; Code[20])
        {
            Caption = 'Código en la distribuidora';
            ToolTip = 'Especifica el código del producto en la distribuidora, como viene en su Excel.';
        }
        field(3; "De Alta"; Boolean)
        {
            Caption = 'De alta en la distribuidora';
            ToolTip = 'Especifica si el producto está de alta en la distribuidora. Si no, no se prevé venta de la distribuidora.';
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
        key(CodigoDT; "Cod. Producto DT") { }
    }

    /// <summary>
    /// Si el producto está de alta en la distribuidora. Sin correspondencia, no lo está.
    /// </summary>
    procedure DeAltaEnDT(NoProducto: Code[20]): Boolean
    var
        CorrespondenciaDT: Record "PLF Correspondencia DT";
    begin
        CorrespondenciaDT.SetRange("No. Producto", NoProducto);
        CorrespondenciaDT.SetRange("De Alta", true);
        exit(not CorrespondenciaDT.IsEmpty());
    end;

    /// <summary>
    /// Crea o actualiza la correspondencia del producto con su código y su estado en la
    /// distribuidora.
    /// </summary>
    procedure Actualizar(NoProducto: Code[20]; CodProductoDT: Text; EstaDeAlta: Boolean)
    begin
        if not Get(NoProducto) then begin
            Init();
            "No. Producto" := NoProducto;
            Insert();
        end;
        "Cod. Producto DT" := CopyStr(CodProductoDT, 1, MaxStrLen("Cod. Producto DT"));
        "De Alta" := EstaDeAlta;
        "Importado El" := CurrentDateTime();
        Modify();
    end;
}
