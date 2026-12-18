namespace AntonioNadal.Planificador;

using Microsoft.Assembly.Document;
using Microsoft.Foundation.UOM;
using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using Microsoft.Purchases.Document;

/// <summary>
/// MRP: por componente y semana, en el almacén MRP, el material que piden las fabricaciones del plan
/// semanal y las elaboraciones abiertas, lo que llega (compras y elaboraciones), el stock previsto, lo
/// que falta (necesidad neta) y lo que hay que pedir según el stock de seguridad, la cantidad mínima,
/// el múltiplo y el plazo del producto. Si el componente se fabrica (granel o producto propio con
/// L.M.), lo que se pide se explota a sus componentes. Solo en memoria: se calcula al abrir la página.
/// </summary>
table 52019 "PLN Necesidad Material"
{
    Caption = 'Necesidad de material';
    TableType = Temporary;
    DataClassification = CustomerContent;
    LookupPageId = "PLN Necesidades Material";
    DrillDownPageId = "PLN Necesidades Material";

    fields
    {
        field(1; "No. Producto"; Code[20])
        {
            Caption = 'Nº componente';
            ToolTip = 'Especifica el componente.';
            TableRelation = Item;
        }
        field(2; Anio; Integer)
        {
            Caption = 'Año';
            ToolTip = 'Especifica el año ISO.';
        }
        field(3; Semana; Integer)
        {
            Caption = 'Semana';
            ToolTip = 'Especifica la semana ISO.';
        }
        field(4; "Lunes Semana"; Date)
        {
            Caption = 'Lunes de la semana';
            ToolTip = 'Especifica el lunes de la semana ISO.';
        }
        field(5; Descripcion; Text[100])
        {
            Caption = 'Descripción';
            ToolTip = 'Especifica la descripción del componente.';
        }
        field(10; "Necesidad Bruta"; Decimal)
        {
            Caption = 'Necesidad bruta';
            ToolTip = 'Especifica lo que piden del componente en la semana las fabricaciones del plan y la necesidad neta de los fabricables de los que forma parte, en unidad base.';
            DecimalPlaces = 0 : 2;
        }
        field(11; Recepciones; Decimal)
        {
            Caption = 'Recepciones';
            ToolTip = 'Especifica lo pendiente de recibir de los pedidos de compra con fecha de recepción esperada en la semana.';
            DecimalPlaces = 0 : 2;
        }
        field(12; "Stock Inicio"; Decimal)
        {
            Caption = 'Stock proyectado inicio';
            ToolTip = 'Especifica el stock proyectado al empezar la semana, antes de las recepciones.';
            DecimalPlaces = 0 : 2;
        }
        field(13; "Stock Cierre"; Decimal)
        {
            Caption = 'Stock proyectado cierre';
            ToolTip = 'Especifica el stock proyectado al cerrar la semana: el de inicio más las recepciones menos la necesidad bruta, sin bajar de 0.';
            DecimalPlaces = 0 : 2;
        }
        field(14; "Necesidad Neta"; Decimal)
        {
            Caption = 'Necesidad neta';
            ToolTip = 'Especifica lo que falta para cubrir la necesidad bruta y dejar el stock de seguridad del producto, después del stock y las recepciones.';
            DecimalPlaces = 0 : 2;
        }
        field(15; "Cantidad Pedido"; Decimal)
        {
            Caption = 'Cantidad a pedir';
            ToolTip = 'Especifica lo que hay que comprar o fabricar: la necesidad neta subida a la cantidad mínima y al múltiplo de pedido del producto. En un fabricable pasa a sus componentes.';
            DecimalPlaces = 0 : 2;
        }
        field(16; "Fecha Pedido"; Date)
        {
            Caption = 'Fecha de pedido';
            ToolTip = 'Especifica cuándo hay que lanzar el pedido para tenerlo el lunes de la semana, según el plazo de entrega del producto.';
        }
        field(20; Nivel; Integer)
        {
            Caption = 'Nivel';
            ToolTip = 'Especifica el nivel del componente en las L.M.: 1 para los componentes directos del producto acabado. Si aparece en varios niveles, el más bajo.';
        }
        field(21; Fabricable; Boolean)
        {
            Caption = 'Fabricable';
            ToolTip = 'Especifica si el componente se fabrica aquí: un granel o un producto propio con L.M. de ensamblado. Su necesidad neta es lo que hay que elaborar o fabricar y pasa a sus propios componentes.';
        }
    }

    keys
    {
        key(PK; "No. Producto", Anio, Semana)
        {
            Clustered = true;
        }
        key(Orden; Nivel, "No. Producto", Anio, Semana) { }
    }

    var
        TempBOMComponent: Record "BOM Component" temporary;
        Niveles: Dictionary of [Code[20], Integer];
        Acabados: Dictionary of [Code[20], Boolean];
        LMCargadas: List of [Code[20]];

    /// <summary>
    /// Calcula las necesidades de material del horizonte del MPS con las fabricaciones del
    /// origen indicado. Solo sobre un registro temporal.
    /// </summary>
    procedure Calcular(Origen: Enum "PLN Origen MRP")
    var
        MPSSetup: Record "PLN Config. MPS";
        TempHorizonWeek: Record "PLN Plan Semanal" temporary;
        MPSPlanMgt: Codeunit "PLN Gestion Plan MPS";
        ItemNo: Code[20];
        NivelMaximo: Integer;
        NivelActual: Integer;
    begin
        Reset();
        DeleteAll();
        TempBOMComponent.Reset();
        TempBOMComponent.DeleteAll();
        Clear(Niveles);
        Clear(Acabados);
        Clear(LMCargadas);

        MPSSetup.GetSetup();
        MPSSetup.TestField("Almacen MRP");
        MPSPlanMgt.BuildHorizon(MPSSetup, TempHorizonWeek);
        CargarFabricaciones(Origen, TempHorizonWeek);
        CargarElaboraciones(MPSSetup, TempHorizonWeek);

        NivelMaximo := 0;

        // Orden topológico: un componente siempre tiene más nivel que quien lo usa, así
        // cuando se procesa ya le ha llegado toda su necesidad bruta.
        foreach ItemNo in Niveles.Keys() do
            if Niveles.Get(ItemNo) > NivelMaximo then
                NivelMaximo := Niveles.Get(ItemNo);
        for NivelActual := 1 to NivelMaximo do
            foreach ItemNo in Niveles.Keys() do
                if Niveles.Get(ItemNo) = NivelActual then
                    ProcesarComponente(MPSSetup, ItemNo, TempHorizonWeek);
        Reset();
    end;

    /// <summary>
    /// Explota a su L.M. directa las fabricaciones del plan semanal de los productos del MPS,
    /// por semana, y calcula los niveles desde esos productos.
    /// </summary>
    local procedure CargarFabricaciones(Origen: Enum "PLN Origen MRP"; var TempHorizonWeek: Record "PLN Plan Semanal" temporary)
    var
        WeeklyPlan: Record "PLN Plan Semanal";
        Item: Record Item;
        Path: List of [Code[20]];
        Hijos: List of [Code[20]];
        Cantidades: List of [Decimal];
        FromDate: Date;
        Cantidad: Decimal;
        EnUniverso: Boolean;
        i: Integer;
    begin
        TempHorizonWeek.FindFirst();
        FromDate := TempHorizonWeek."Lunes Semana";
        TempHorizonWeek.FindLast();
        WeeklyPlan.SetRange("Lunes Semana", FromDate, TempHorizonWeek."Lunes Semana");
        WeeklyPlan.SetLoadFields("No. Producto", Anio, Semana, "Fab. Imputada", "Fab. Propuesta", "Fab. Efectiva");
        if not WeeklyPlan.FindSet() then
            exit;
        repeat
            // Universo del plan: solo los productos que siguen en el MPS.
            if WeeklyPlan."No. Producto" <> Item."No." then begin
                Item."No." := WeeklyPlan."No. Producto";
                EnUniverso := Item.PLNEnUniversoMPS();
            end;
            case Origen of
                Origen::Imputed:
                    Cantidad := WeeklyPlan."Fab. Imputada";
                Origen::Proposal:
                    Cantidad := WeeklyPlan."Fab. Propuesta";
                else
                    Cantidad := WeeklyPlan."Fab. Efectiva";
            end;
            if (Cantidad > 0) and EnUniverso then begin
                Visitar(WeeklyPlan."No. Producto", 0, Path);
                GetHijos(WeeklyPlan."No. Producto", Hijos, Cantidades);
                for i := 1 to Hijos.Count() do
                    SumarBruta(Hijos.Get(i), WeeklyPlan.Anio, WeeklyPlan.Semana, Cantidad * Cantidades.Get(i), TempHorizonWeek);
            end;
        until WeeklyPlan.Next() = 0;
    end;

    /// <summary>
    /// Componentes pendientes de los pedidos de ensamblado abiertos de productos que no son del MPS
    /// (elaboraciones de granel), por la semana de su fecha de vencimiento. Los de los productos del MPS
    /// ya entran por el plan semanal.
    /// </summary>
    local procedure CargarElaboraciones(MPSSetup: Record "PLN Config. MPS"; var TempHorizonWeek: Record "PLN Plan Semanal" temporary)
    var
        AssemblyHeader: Record "Assembly Header";
        AssemblyLine: Record "Assembly Line";
        Item: Record Item;
        Path: List of [Code[20]];
        FromDate: Date;
        ToDate: Date;
    begin
        TempHorizonWeek.FindFirst();
        FromDate := TempHorizonWeek."Lunes Semana";
        TempHorizonWeek.FindLast();
        ToDate := TempHorizonWeek."Lunes Semana" + 6;
        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetRange("Location Code", MPSSetup."Almacen MRP");
        AssemblyHeader.SetFilter("Remaining Quantity (Base)", '>0');
        AssemblyHeader.SetLoadFields("No.", "Item No.");
        AssemblyLine.SetRange("Document Type", AssemblyLine."Document Type"::Order);
        AssemblyLine.SetRange(Type, AssemblyLine.Type::Item);
        AssemblyLine.SetRange("Due Date", FromDate, ToDate);
        AssemblyLine.SetFilter("Remaining Quantity (Base)", '>0');
        AssemblyLine.SetLoadFields("No.", "Due Date", "Remaining Quantity (Base)");
        if AssemblyHeader.FindSet() then
            repeat
                Item."No." := AssemblyHeader."Item No.";
                if not Item.PLNEnUniversoMPS() then begin
                    Visitar(AssemblyHeader."Item No.", 0, Path);
                    AssemblyLine.SetRange("Document No.", AssemblyHeader."No.");
                    if AssemblyLine.FindSet() then
                        repeat
                            SumarBruta(AssemblyLine."No.", Date2DWY(AssemblyLine."Due Date", 3), Date2DWY(AssemblyLine."Due Date", 2), AssemblyLine."Remaining Quantity (Base)", TempHorizonWeek);
                        until AssemblyLine.Next() = 0;
                end;
            until AssemblyHeader.Next() = 0;
    end;

    /// <summary>
    /// Nivel de cada producto alcanzable por las L.M.: el mayor con que se llega a él.
    /// Protegido contra ciclos.
    /// </summary>
    local procedure Visitar(ItemNo: Code[20]; NivelNuevo: Integer; var Path: List of [Code[20]])
    var
        Hijos: List of [Code[20]];
        Cantidades: List of [Decimal];
        Hijo: Code[20];
    begin
        if Path.Contains(ItemNo) then
            exit;
        if Niveles.ContainsKey(ItemNo) then
            if Niveles.Get(ItemNo) >= NivelNuevo then
                exit;
        Niveles.Set(ItemNo, NivelNuevo);
        GetHijos(ItemNo, Hijos, Cantidades);
        Path.Add(ItemNo);
        foreach Hijo in Hijos do
            Visitar(Hijo, NivelNuevo + 1, Path);
        Path.Remove(ItemNo);
    end;

    /// <summary>
    /// Recorre las semanas del componente: recepciones, stock proyectado, necesidad neta (lo que falta
    /// para la bruta y el stock de seguridad) y cantidad a pedir (con la cantidad mínima y el múltiplo).
    /// Si es fabricable, lo que se pide pasa a sus componentes en la misma semana.
    /// </summary>
    local procedure ProcesarComponente(MPSSetup: Record "PLN Config. MPS"; ItemNo: Code[20]; var TempHorizonWeek: Record "PLN Plan Semanal" temporary)
    var
        Item: Record Item;
        RecepcionesSemana: Dictionary of [Integer, Decimal];
        Hijos: List of [Code[20]];
        Cantidades: List of [Decimal];
        PedidoAnio: List of [Integer];
        PedidoSemana: List of [Integer];
        PedidoCantidad: List of [Decimal];
        Stock: Decimal;
        StockDisponible: Decimal;
        Recepcion: Decimal;
        Neta: Decimal;
        Pedido: Decimal;
        i: Integer;
        j: Integer;
    begin
        Reset();
        SetRange("No. Producto", ItemNo);
        if not FindSet() then
            exit;
        Item.SetLoadFields("No.", "Safety Stock Quantity", "Minimum Order Quantity", "Order Multiple", "Lead Time Calculation");
        Item.Get(ItemNo);
        Item.SetRange("Location Filter", MPSSetup."Almacen MRP");
        Item.CalcFields(Inventory);
        Stock := Item.Inventory;
        CargarRecepciones(ItemNo, MPSSetup."Almacen MRP", TempHorizonWeek, RecepcionesSemana);
        if Fabricable then
            GetHijos(ItemNo, Hijos, Cantidades);
        repeat
            Recepcion := 0;
            if RecepcionesSemana.ContainsKey(Anio * 100 + Semana) then
                Recepcion := RecepcionesSemana.Get(Anio * 100 + Semana);
            StockDisponible := Stock + Recepcion;
            Neta := 0;
            if "Necesidad Bruta" + Item."Safety Stock Quantity" > StockDisponible then
                Neta := "Necesidad Bruta" + Item."Safety Stock Quantity" - StockDisponible;
            Pedido := CantidadAPedir(Item, Neta);
            "Stock Inicio" := Round(Stock, 0.01);
            Stock := StockDisponible + Pedido - "Necesidad Bruta";
            Recepciones := Round(Recepcion, 0.01);
            "Stock Cierre" := Round(Stock, 0.01);
            "Necesidad Neta" := Round(Neta, 0.01);
            "Cantidad Pedido" := Round(Pedido, 0.01);
            if Pedido > 0 then
                "Fecha Pedido" := FechaPedido(Item, "Lunes Semana");
            "Necesidad Bruta" := Round("Necesidad Bruta", 0.01);
            Nivel := Niveles.Get(ItemNo);
            Modify();
            if (Pedido > 0) and (Hijos.Count() > 0) then begin
                PedidoAnio.Add(Anio);
                PedidoSemana.Add(Semana);
                PedidoCantidad.Add(Pedido);
            end;
        until Next() = 0;
        Reset();

        // Cascada: lo que se fabrica del componente pasa a sus componentes en la misma semana.
        for j := 1 to PedidoCantidad.Count() do
            for i := 1 to Hijos.Count() do
                SumarBruta(Hijos.Get(i), PedidoAnio.Get(j), PedidoSemana.Get(j), PedidoCantidad.Get(j) * Cantidades.Get(i), TempHorizonWeek);
    end;

    /// <summary>
    /// La necesidad neta subida a la cantidad mínima de pedido y al múltiplo de pedido del producto.
    /// </summary>
    local procedure CantidadAPedir(Item: Record Item; Neta: Decimal): Decimal
    begin
        if Neta <= 0 then
            exit(0);
        if Neta < Item."Minimum Order Quantity" then
            Neta := Item."Minimum Order Quantity";
        if Item."Order Multiple" > 0 then
            Neta := Round(Neta / Item."Order Multiple", 1, '>') * Item."Order Multiple";
        exit(Neta);
    end;

    /// <summary>
    /// El lunes de la semana menos el plazo de entrega del producto.
    /// </summary>
    local procedure FechaPedido(Item: Record Item; Lunes: Date): Date
    begin
        exit(Lunes - (CalcDate(Item."Lead Time Calculation", Lunes) - Lunes));
    end;

    /// <summary>
    /// Suma necesidad bruta al componente y la semana. La primera vez que aparece un
    /// componente se le crean todas las semanas del horizonte. Los productos del MPS no
    /// entran: el MRP es de insumos.
    /// </summary>
    local procedure SumarBruta(ItemNo: Code[20]; Year: Integer; WeekNo: Integer; Qty: Decimal; var TempHorizonWeek: Record "PLN Plan Semanal" temporary)
    var
        Item: Record Item;
    begin
        if (Qty <= 0) or EsAcabado(ItemNo) then
            exit;
        if not Get(ItemNo, Year, WeekNo) then begin
            Item.SetLoadFields(Description, "Clase de articulo");
            Item.Get(ItemNo);
            TempHorizonWeek.FindSet();
            repeat
                Init();
                "No. Producto" := ItemNo;
                Anio := TempHorizonWeek."Anio";
                Semana := TempHorizonWeek."Semana";
                "Lunes Semana" := TempHorizonWeek."Lunes Semana";
                Descripcion := Item.Description;
                // Se fabrican los productos propios (embotellado) y los graneles (elaboración) con L.M.
                Fabricable := (Item."Clase de articulo" in [Item."Clase de articulo"::"Prod. Propio", Item."Clase de articulo"::Granel]) and TieneLM(ItemNo);
                Insert();
            until TempHorizonWeek.Next() = 0;
            if not Get(ItemNo, Year, WeekNo) then
                exit;
        end;
        "Necesidad Bruta" += Qty;
        Modify();
    end;

    /// <summary>
    /// Pendiente de recibir en el almacén del MRP, por semana ISO y solo dentro del horizonte: los
    /// pedidos de compra por su fecha de recepción esperada y los pedidos de ensamblado abiertos del
    /// componente (elaboraciones) por su fecha de vencimiento.
    /// </summary>
    local procedure CargarRecepciones(ItemNo: Code[20]; LocationCode: Code[10]; var TempHorizonWeek: Record "PLN Plan Semanal" temporary; var RecepcionesSemana: Dictionary of [Integer, Decimal])
    var
        PurchaseLine: Record "Purchase Line";
        AssemblyHeader: Record "Assembly Header";
        FromDate: Date;
        WeekKey: Integer;
        Qty: Decimal;
    begin
        TempHorizonWeek.FindFirst();
        FromDate := TempHorizonWeek."Lunes Semana";
        TempHorizonWeek.FindLast();
        PurchaseLine.SetRange("Document Type", PurchaseLine."Document Type"::Order);
        PurchaseLine.SetRange(Type, PurchaseLine.Type::Item);
        PurchaseLine.SetRange("No.", ItemNo);
        PurchaseLine.SetRange("Location Code", LocationCode);
        PurchaseLine.SetRange("Expected Receipt Date", FromDate, TempHorizonWeek."Lunes Semana" + 6);
        PurchaseLine.SetFilter("Outstanding Qty. (Base)", '>0');
        PurchaseLine.SetLoadFields("Expected Receipt Date", "Outstanding Qty. (Base)");
        if PurchaseLine.FindSet() then
            repeat
                WeekKey := Date2DWY(PurchaseLine."Expected Receipt Date", 3) * 100 + Date2DWY(PurchaseLine."Expected Receipt Date", 2);
                Qty := 0;
                if RecepcionesSemana.ContainsKey(WeekKey) then
                    Qty := RecepcionesSemana.Get(WeekKey);
                RecepcionesSemana.Set(WeekKey, Qty + PurchaseLine."Outstanding Qty. (Base)");
            until PurchaseLine.Next() = 0;

        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetRange("Item No.", ItemNo);
        AssemblyHeader.SetRange("Location Code", LocationCode);
        AssemblyHeader.SetRange("Due Date", FromDate, TempHorizonWeek."Lunes Semana" + 6);
        AssemblyHeader.SetFilter("Remaining Quantity (Base)", '>0');
        AssemblyHeader.SetLoadFields("Due Date", "Remaining Quantity (Base)");
        if AssemblyHeader.FindSet() then
            repeat
                WeekKey := Date2DWY(AssemblyHeader."Due Date", 3) * 100 + Date2DWY(AssemblyHeader."Due Date", 2);
                Qty := 0;
                if RecepcionesSemana.ContainsKey(WeekKey) then
                    Qty := RecepcionesSemana.Get(WeekKey);
                RecepcionesSemana.Set(WeekKey, Qty + AssemblyHeader."Remaining Quantity (Base)");
            until AssemblyHeader.Next() = 0;
    end;

    /// <summary>
    /// Producto acabado = producto propio, como el tipo «producto_acabado» de Node. No sale en
    /// el MRP aunque sea componente de otro (el MRP es de insumos): su demanda es su fabricación.
    /// </summary>
    local procedure EsAcabado(ItemNo: Code[20]): Boolean
    var
        Item: Record Item;
        Acabado: Boolean;
    begin
        if Acabados.Get(ItemNo, Acabado) then
            exit(Acabado);
        Item.SetLoadFields("Clase de articulo");
        if Item.Get(ItemNo) then
            Acabado := Item."Clase de articulo" = Item."Clase de articulo"::"Prod. Propio";
        Acabados.Add(ItemNo, Acabado);
        exit(Acabado);
    end;

    local procedure TieneLM(ItemNo: Code[20]): Boolean
    var
        Hijos: List of [Code[20]];
        Cantidades: List of [Decimal];
    begin
        GetHijos(ItemNo, Hijos, Cantidades);
        exit(Hijos.Count() > 0);
    end;

    /// <summary>
    /// Componentes de producto de la L.M. de ensamblado con la cantidad por en la unidad
    /// base del componente. Cada L.M. se lee una sola vez.
    /// </summary>
    local procedure GetHijos(ParentItemNo: Code[20]; var Hijos: List of [Code[20]]; var Cantidades: List of [Decimal])
    begin
        Clear(Hijos);
        Clear(Cantidades);
        CargarLM(ParentItemNo);
        TempBOMComponent.SetRange("Parent Item No.", ParentItemNo);
        if TempBOMComponent.FindSet() then
            repeat
                Hijos.Add(TempBOMComponent."No.");
                Cantidades.Add(TempBOMComponent."Quantity per");
            until TempBOMComponent.Next() = 0;
        TempBOMComponent.Reset();
    end;

    local procedure CargarLM(ParentItemNo: Code[20])
    var
        BOMComponent: Record "BOM Component";
        ItemUnitOfMeasure: Record "Item Unit of Measure";
    begin
        if LMCargadas.Contains(ParentItemNo) then
            exit;
        LMCargadas.Add(ParentItemNo);
        BOMComponent.SetRange("Parent Item No.", ParentItemNo);
        BOMComponent.SetRange(Type, BOMComponent.Type::Item);
        BOMComponent.SetFilter("Quantity per", '<>0');
        BOMComponent.SetLoadFields("No.", "Unit of Measure Code", "Quantity per");
        ItemUnitOfMeasure.SetLoadFields("Qty. per Unit of Measure");
        if BOMComponent.FindSet() then
            repeat
                TempBOMComponent := BOMComponent;
                if (BOMComponent."Unit of Measure Code" <> '') and ItemUnitOfMeasure.Get(BOMComponent."No.", BOMComponent."Unit of Measure Code") then
                    TempBOMComponent."Quantity per" := BOMComponent."Quantity per" * ItemUnitOfMeasure."Qty. per Unit of Measure";
                TempBOMComponent.Insert();
            until BOMComponent.Next() = 0;
    end;
}
