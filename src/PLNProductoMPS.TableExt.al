namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Campos del planificador en el producto (formato, excluir del MPS, bajo pedido) y el
/// filtro de qué productos entran en el MPS: productos propios activos, no bloqueados y no
/// excluidos.
/// </summary>
tableextension 52000 "PLN Producto MPS" extends Item
{
    fields
    {
        field(52007; "PLN Excluir MPS"; Boolean)
        {
            Caption = 'Excluir de MPS';
            ToolTip = 'Especifica si el producto propio queda fuera del MPS. Sin marcar, todo producto propio activo y no bloqueado entra en el MPS.';
            DataClassification = CustomerContent;
        }
        field(52001; "PLN Cod. Formato"; Code[20])
        {
            Caption = 'Cód. formato';
            ToolTip = 'Especifica el formato del producto, que da las semanas de seguridad y cobertura, las fabricaciones anuales y el límite de bajo pedido.';
            DataClassification = CustomerContent;
            TableRelation = "PLN Formato";
        }
        field(52002; "PLN Accion Bajo Pedido"; Enum "PLN Accion Bajo Pedido")
        {
            Caption = 'Acción bajo pedido';
            ToolTip = 'Especifica si el producto se fuerza a bajo pedido, se excluye o lo decide la previsión anual frente al límite del formato.';
            DataClassification = CustomerContent;
        }
        field(52006; "PLN Atributo Envase"; Code[20])
        {
            Caption = 'Atributo envase';
            ToolTip = 'Especifica el atributo de la botella o la caja: agrupa los envases equivalentes. La pareja de atributos de botella y caja de la L.M. de ensamblado da el formato del producto propio.';
            DataClassification = CustomerContent;
            TableRelation = "PLN Atributo Envase".Codigo;
        }
    }

    /// <summary>
    /// Filtra el universo del MPS: productos propios activos, no bloqueados y sin «Excluir de MPS».
    /// Es la única definición del universo (en Node, universoPlanSql).
    /// </summary>
    procedure PLNFiltrarUniversoMPS()
    begin
        SetRange("Clase de articulo", "Clase de articulo"::"Prod. Propio");
        SetRange("Estado Producto", "Estado Producto"::Activo);
        SetRange(Blocked, false);
        SetRange("PLN Excluir MPS", false);
    end;

    /// <summary>
    /// Si el producto está en el universo del MPS. Solo necesita el «No.» cargado.
    /// </summary>
    procedure PLNEnUniversoMPS(): Boolean
    var
        Item: Record Item;
    begin
        Item.PLNFiltrarUniversoMPS();
        Item.SetRange("No.", "No.");
        exit(not Item.IsEmpty());
    end;
}
