namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Item.Catalog;
using Microsoft.Inventory.Location;

/// <summary>
/// Campos del planificador de fábrica en el producto (formato, acción de bajo pedido y excluir del
/// plan) y lo que el planificador pregunta al producto: si entra en el plan, su clase, su granel,
/// su L.M. en unidad base, sus parámetros de reposición y su referencia en la distribuidora.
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
        field(53003; "PLF Stock DT"; Decimal)
        {
            Caption = 'Stock en la distribuidora';
            ToolTip = 'Especifica las unidades (en unidad base) que tiene la distribuidora según su último Excel importado. El plan de fabricación las suma al stock del almacén.';
            DataClassification = CustomerContent;
            DecimalPlaces = 0 : 5;
            MinValue = 0;
        }
        field(53004; "PLF Fecha Stock DT"; Date)
        {
            Caption = 'Fecha del stock en la distribuidora';
            ToolTip = 'Especifica el día en que se importó el stock en la distribuidora del producto.';
            DataClassification = CustomerContent;
            Editable = false;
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
    /// El resto es insumo y se compra. Necesita «Assembly BOM» calculado (CalcFields o
    /// SetAutoCalcFields, para leer muchos productos de una vez).
    /// </summary>
    procedure PLFFabricable(): Boolean
    begin
        exit((PLFEsProductoPropio() or PLFEsGranel()) and "Assembly BOM");
    end;

    /// <summary>
    /// El granel que embotella el producto: el primer componente de su L.M. de ensamblado que es
    /// granel. Vacío si no tiene.
    /// </summary>
    procedure PLFGranel(): Code[20]
    var
        ComponentesLM: Query "PLF Componentes LM";
    begin
        ComponentesLM.SetRange(Parent_Item_No, "No.");
        ComponentesLM.SetRange(Clase_de_articulo, "Clase de articulo"::Granel);
        ComponentesLM.TopNumberOfRows(1);
        ComponentesLM.Open();
        if ComponentesLM.Read() then
            exit(ComponentesLM.No);
        exit('');
    end;

    /// <summary>
    /// Añade a TempComponente los componentes de producto de la L.M. de ensamblado del producto,
    /// con «Quantity per» pasada a la unidad base del componente, en una sola lectura. Es la única
    /// explosión de L.M. del planificador. Sin producto («No.» vacío), las de todos los productos.
    /// Un componente con una unidad que no tiene dada de alta queda con «Quantity per» 0 y sin
    /// error: lo da PLFComprobarComponenteBase al usarlo, para que una L.M. que no se usa no pare nada.
    /// </summary>
    procedure PLFComponentesBase(var TempComponente: Record "BOM Component" temporary)
    var
        ComponentesLM: Query "PLF Componentes LM";
        UnidadesBase: Decimal;
    begin
        if "No." <> '' then
            ComponentesLM.SetRange(Parent_Item_No, "No.");
        ComponentesLM.SetFilter(Quantity_per, '<>0');
        ComponentesLM.Open();
        while ComponentesLM.Read() do begin
            UnidadesBase := 1;
            if ComponentesLM.Unit_of_Measure_Code <> '' then
                UnidadesBase := ComponentesLM.Qty_per_Unit_of_Measure;
            TempComponente.Init();
            TempComponente."Parent Item No." := ComponentesLM.Parent_Item_No;
            TempComponente."Line No." := ComponentesLM.Line_No;
            TempComponente.Type := TempComponente.Type::Item;
            TempComponente."No." := ComponentesLM.No;
            TempComponente.Description := ComponentesLM.Description;
            TempComponente."Unit of Measure Code" := ComponentesLM.Unit_of_Measure_Code;
            TempComponente."Quantity per" := ComponentesLM.Quantity_per * UnidadesBase;
            TempComponente.Insert();
        end;
    end;

    /// <summary>
    /// Da error si el componente de PLFComponentesBase usa una unidad de medida que no tiene dada de
    /// alta (quedó con «Quantity per» 0).
    /// </summary>
    procedure PLFComprobarComponenteBase(TempComponente: Record "BOM Component" temporary)
    var
        FaltaUdMedidaErr: Label 'El componente %1 de la L.M. de ensamblado de %2 usa la unidad de medida %3, que no está en las unidades de medida del componente.', Comment = '%1 = componente, %2 = producto padre, %3 = unidad de medida';
    begin
        if TempComponente."Quantity per" = 0 then
            Error(FaltaUdMedidaErr, TempComponente."No.", TempComponente."Parent Item No.", TempComponente."Unit of Measure Code");
    end;

    /// <summary>
    /// Stock con que cuenta el cálculo de material: el de todos los almacenes más el de la
    /// distribuidora, como Node (todas las ubicaciones). Usa el producto ya leído.
    /// </summary>
    procedure PLFStockMaterial(): Decimal
    begin
        CalcFields(Inventory);
        exit(Inventory + "PLF Stock DT");
    end;

    /// <summary>
    /// Antelación de una elaboración en días: el plazo de entrega (Lead Time Calculation) de su
    /// ficha de almacén o, si no tiene, el de su ficha; sin plazo, los días por defecto.
    /// </summary>
    procedure PLFDiasAntelacion(CodAlmacen: Code[10]; DiasDefecto: Integer): Integer
    var
        FichaAlmacen: Record "Stockkeeping Unit";
        Producto: Record Item;
        Plazo: DateFormula;
    begin
        FichaAlmacen.SetLoadFields("Lead Time Calculation");
        if FichaAlmacen.Get(CodAlmacen, "No.", '') then
            Plazo := FichaAlmacen."Lead Time Calculation";
        if Format(Plazo) = '' then begin
            Producto.SetLoadFields("Lead Time Calculation");
            if Producto.Get("No.") then
                Plazo := Producto."Lead Time Calculation";
        end;
        exit(PLFDiasPlazo(Plazo, DiasDefecto));
    end;

    /// <summary>
    /// Días de un plazo contados desde la fecha de trabajo; sin plazo, los días por defecto.
    /// </summary>
    procedure PLFDiasPlazo(Plazo: DateFormula; DiasDefecto: Integer): Integer
    begin
        if Format(Plazo) = '' then
            exit(DiasDefecto);
        exit(CalcDate(Plazo, WorkDate()) - WorkDate());
    end;

    /// <summary>
    /// Política de reaprovisionamiento del producto en el almacén (directiva, punto de pedido,
    /// cantidad de pedido, inventario máximo, stock de seguridad, cantidad mínima y múltiplo): de su
    /// ficha de almacén (Stockkeeping Unit) si la tiene; si no, del producto ya leído. La deja en una
    /// ficha de almacén temporal.
    /// </summary>
    procedure PLFPoliticaReposicion(CodAlmacen: Code[10]; var TempReposicion: Record "Stockkeeping Unit" temporary)
    var
        FichaAlmacen: Record "Stockkeeping Unit";
        TempFichaAlmacen: Record "Stockkeeping Unit" temporary;
    begin
        FichaAlmacen.SetLoadFields("Reordering Policy", "Reorder Point", "Reorder Quantity", "Maximum Inventory", "Safety Stock Quantity", "Minimum Order Quantity", "Order Multiple");
        if FichaAlmacen.Get(CodAlmacen, "No.", '') then begin
            TempFichaAlmacen := FichaAlmacen;
            TempFichaAlmacen.Insert();
        end;
        PLFPoliticaReposicion(CodAlmacen, TempFichaAlmacen, TempReposicion);
    end;

    /// <summary>
    /// La misma política con las fichas de almacén ya leídas en TempFichaAlmacen, sin ir a la base
    /// de datos: para quien la pide para muchos productos.
    /// </summary>
    procedure PLFPoliticaReposicion(CodAlmacen: Code[10]; var TempFichaAlmacen: Record "Stockkeeping Unit" temporary; var TempReposicion: Record "Stockkeeping Unit" temporary)
    begin
        Clear(TempReposicion);
        if TempFichaAlmacen.Get(CodAlmacen, "No.", '') then begin
            TempReposicion := TempFichaAlmacen;
            exit;
        end;
        if "No." = '' then
            exit;
        TempReposicion."Item No." := "No.";
        TempReposicion."Location Code" := CodAlmacen;
        TempReposicion."Reordering Policy" := "Reordering Policy";
        TempReposicion."Reorder Point" := "Reorder Point";
        TempReposicion."Reorder Quantity" := "Reorder Quantity";
        TempReposicion."Maximum Inventory" := "Maximum Inventory";
        TempReposicion."Safety Stock Quantity" := "Safety Stock Quantity";
        TempReposicion."Minimum Order Quantity" := "Minimum Order Quantity";
        TempReposicion."Order Multiple" := "Order Multiple";
    end;

    /// <summary>
    /// Si el producto está de alta en la distribuidora: tiene una referencia de producto de tipo
    /// cliente del cliente distribuidora vigente hoy (fecha inicial y final de la referencia). Sin
    /// cliente distribuidora o sin referencia, no lo está.
    /// </summary>
    procedure PLFDeAltaEnDT(ClienteDT: Code[20]): Boolean
    var
        ReferenciaDT: Record "Item Reference";
    begin
        if ClienteDT = '' then
            exit(false);
        PLFFiltrarReferenciasDT(ReferenciaDT, ClienteDT);
        ReferenciaDT.SetFilter("Starting Date", '..%1', WorkDate());
        ReferenciaDT.SetFilter("Ending Date", '%1|%2..', 0D, WorkDate());
        exit(not ReferenciaDT.IsEmpty());
    end;

    /// <summary>
    /// Filtra las referencias de tipo cliente del producto para el cliente distribuidora.
    /// </summary>
    procedure PLFFiltrarReferenciasDT(var ReferenciaDT: Record "Item Reference"; ClienteDT: Code[20])
    begin
        ReferenciaDT.SetRange("Item No.", "No.");
        ReferenciaDT.SetRange("Reference Type", ReferenciaDT."Reference Type"::Customer);
        ReferenciaDT.SetRange("Reference Type No.", ClienteDT);
    end;
}
