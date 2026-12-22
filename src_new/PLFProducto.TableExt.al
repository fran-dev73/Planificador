namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Foundation.UOM;
using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Location;

/// <summary>
/// Campos del planificador de fábrica en el producto (formato, acción de bajo pedido y excluir del
/// plan) y lo que el planificador pregunta al producto: si entra en el plan, su clase, su granel,
/// su L.M. en unidad base y sus parámetros de reposición.
/// </summary>
tableextension 53000 "PLF Producto" extends Item
{
    fields
    {
        field(53000; "PLF Cod. Formato"; Code[20])
        {
            Caption = 'Formato';
            ToolTip = 'Especifica el formato del producto: la línea y la velocidad de embotellado, las semanas de seguridad y cobertura, las fabricaciones al año y el límite de bajo pedido.';
            DataClassification = CustomerContent;
            TableRelation = "PLF Formato";
        }
        field(53001; "PLF Accion Bajo Pedido"; Enum "PLF Accion Bajo Pedido")
        {
            Caption = 'Bajo pedido de venta';
            ToolTip = 'Especifica si el producto se fabrica solo bajo pedido de venta (forzada), nunca (excluida) o según su previsión anual frente al límite del formato (automática).';
            DataClassification = CustomerContent;
        }
        field(53002; "PLF Excluir Plan"; Boolean)
        {
            Caption = 'Excluir del plan de fabricación';
            ToolTip = 'Especifica si el producto propio queda fuera del plan de fabricación. Sin marcar, todo producto propio activo y no bloqueado entra en el plan.';
            DataClassification = CustomerContent;
        }
    }

    /// <summary>
    /// Filtra los productos que entran en el plan: productos propios activos, no bloqueados y no
    /// excluidos. Es la única definición del universo del plan.
    /// </summary>
    procedure PLFFiltrarUniverso()
    begin
        SetRange("Clase de articulo", "Clase de articulo"::"Prod. Propio");
        SetRange("Estado Producto", "Estado Producto"::Activo);
        SetRange(Blocked, false);
        SetRange("PLF Excluir Plan", false);
    end;

    /// <summary>
    /// Si el producto entra en el plan. Solo necesita el «No.».
    /// </summary>
    procedure PLFEnUniverso(): Boolean
    var
        Producto: Record Item;
    begin
        Producto.PLFFiltrarUniverso();
        Producto.SetRange("No.", "No.");
        exit(not Producto.IsEmpty());
    end;

    /// <summary>
    /// Si es un granel (se elabora).
    /// </summary>
    procedure PLFEsGranel(): Boolean
    begin
        exit("Clase de articulo" = "Clase de articulo"::Granel);
    end;

    /// <summary>
    /// Si es un producto propio (se embotella).
    /// </summary>
    procedure PLFEsProductoPropio(): Boolean
    begin
        exit("Clase de articulo" = "Clase de articulo"::"Prod. Propio");
    end;

    /// <summary>
    /// Si se fabrica con pedido de ensamblado: producto propio o granel con L.M. de ensamblado.
    /// El resto es insumo y se compra.
    /// </summary>
    procedure PLFFabricable(): Boolean
    begin
        if not (PLFEsProductoPropio() or PLFEsGranel()) then
            exit(false);
        CalcFields("Assembly BOM");
        exit("Assembly BOM");
    end;

    /// <summary>
    /// El granel que embotella el producto: el primer componente de su L.M. de ensamblado que es
    /// granel. Vacío si no tiene.
    /// </summary>
    procedure PLFGranel(): Code[20]
    var
        ComponenteLM: Record "BOM Component";
        Componente: Record Item;
    begin
        ComponenteLM.SetRange("Parent Item No.", "No.");
        ComponenteLM.SetRange(Type, ComponenteLM.Type::Item);
        ComponenteLM.SetLoadFields("No.");
        Componente.SetLoadFields("Clase de articulo");
        if ComponenteLM.FindSet() then
            repeat
                if Componente.Get(ComponenteLM."No.") then
                    if Componente.PLFEsGranel() then
                        exit(Componente."No.");
            until ComponenteLM.Next() = 0;
        exit('');
    end;

    /// <summary>
    /// Añade a TempComponente los componentes de producto de la L.M. de ensamblado del producto,
    /// con «Quantity per» pasada a la unidad base del componente. Es la única explosión de L.M. del
    /// planificador. Da error si un componente usa una unidad que no tiene dada de alta.
    /// </summary>
    procedure PLFComponentesBase(var TempComponente: Record "BOM Component" temporary)
    var
        ComponenteLM: Record "BOM Component";
        Componente: Record Item;
        UdMedidaProducto: Record "Item Unit of Measure";
        GestionUdMedida: Codeunit "Unit of Measure Management";
        FaltaUdMedidaErr: Label 'El componente %1 de la L.M. de ensamblado de %2 usa la unidad de medida %3, que no está en las unidades de medida del componente.', Comment = '%1 = componente, %2 = producto padre, %3 = unidad de medida';
    begin
        ComponenteLM.SetRange("Parent Item No.", "No.");
        ComponenteLM.SetRange(Type, ComponenteLM.Type::Item);
        ComponenteLM.SetFilter("Quantity per", '<>0');
        ComponenteLM.SetLoadFields("No.", Description, "Unit of Measure Code", "Quantity per");
        Componente.SetLoadFields("Base Unit of Measure");
        UdMedidaProducto.SetLoadFields("Qty. per Unit of Measure");
        if ComponenteLM.FindSet() then
            repeat
                Componente.Get(ComponenteLM."No.");
                if not (ComponenteLM."Unit of Measure Code" in [Componente."Base Unit of Measure", '']) then
                    if not UdMedidaProducto.Get(ComponenteLM."No.", ComponenteLM."Unit of Measure Code") then
                        Error(FaltaUdMedidaErr, ComponenteLM."No.", "No.", ComponenteLM."Unit of Measure Code");
                TempComponente := ComponenteLM;
                TempComponente."Quantity per" := ComponenteLM."Quantity per" * GestionUdMedida.GetQtyPerUnitOfMeasure(Componente, ComponenteLM."Unit of Measure Code");
                TempComponente.Insert();
            until ComponenteLM.Next() = 0;
    end;

    /// <summary>
    /// Stock de seguridad, cantidad mínima y múltiplo del producto en el almacén: de su ficha de
    /// almacén (Stockkeeping Unit) si la tiene; si no, del producto.
    /// </summary>
    procedure PLFParametrosReposicion(CodAlmacen: Code[10]; var StockSeguridad: Decimal; var CantidadMinima: Decimal; var Multiplo: Decimal)
    var
        FichaAlmacen: Record "Stockkeeping Unit";
    begin
        FichaAlmacen.SetLoadFields("Safety Stock Quantity", "Minimum Order Quantity", "Order Multiple");
        if FichaAlmacen.Get(CodAlmacen, "No.", '') then begin
            StockSeguridad := FichaAlmacen."Safety Stock Quantity";
            CantidadMinima := FichaAlmacen."Minimum Order Quantity";
            Multiplo := FichaAlmacen."Order Multiple";
            exit;
        end;
        StockSeguridad := "Safety Stock Quantity";
        CantidadMinima := "Minimum Order Quantity";
        Multiplo := "Order Multiple";
    end;
}
