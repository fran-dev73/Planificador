namespace AntonioNadal.Planificador;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using System.Utilities;

/// <summary>
/// Calcula el plan semanal del MPS: por producto, junta previsión, stock, pedidos de venta y
/// pedidos de ensamblado abiertos y propone cuánto fabricar cada semana. Recalcula un producto cada
/// vez que cambia uno de sus pedidos de ensamblado, y todo desde la cola de proyectos.
/// </summary>
codeunit 52001 "PLN Gestion Plan MPS"
{
    trigger OnRun()
    begin
        RecalculateAll();
    end;

    [EventSubscriber(ObjectType::Table, Database::"Assembly Header", OnAfterInsertEvent, '', false, false)]
    local procedure OnAfterInsertAssemblyHeader(var Rec: Record "Assembly Header")
    begin
        RecalculateAssemblyItem(Rec);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Assembly Header", OnAfterModifyEvent, '', false, false)]
    local procedure OnAfterModifyAssemblyHeader(var Rec: Record "Assembly Header"; var xRec: Record "Assembly Header")
    begin
        RecalculateAssemblyItem(Rec);
        // Si el pedido cambia de producto, el anterior pierde su FI.
        if xRec."Item No." <> Rec."Item No." then
            RecalculateAssemblyItem(xRec);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Assembly Header", OnAfterDeleteEvent, '', false, false)]
    local procedure OnAfterDeleteAssemblyHeader(var Rec: Record "Assembly Header")
    begin
        // También al registrar: el pedido se borra y su cantidad pasa al inventario.
        RecalculateAssemblyItem(Rec);
    end;

    [EventSubscriber(ObjectType::Table, Database::"BOM Component", OnAfterInsertEvent, '', false, false)]
    local procedure OnAfterInsertBOMComponent(var Rec: Record "BOM Component")
    begin
        ReassignFormat(Rec);
    end;

    [EventSubscriber(ObjectType::Table, Database::"BOM Component", OnAfterModifyEvent, '', false, false)]
    local procedure OnAfterModifyBOMComponent(var Rec: Record "BOM Component")
    begin
        ReassignFormat(Rec);
    end;

    [EventSubscriber(ObjectType::Table, Database::"BOM Component", OnAfterDeleteEvent, '', false, false)]
    local procedure OnAfterDeleteBOMComponent(var Rec: Record "BOM Component")
    begin
        ReassignFormat(Rec);
    end;

    /// <summary>
    /// Un cambio en la L.M. de ensamblado puede cambiar la botella o la caja del producto y con ellas su formato.
    /// Si el formato cambia, se recalcula su MPS.
    /// </summary>
    local procedure ReassignFormat(BOMComponent: Record "BOM Component")
    var
        Formato: Record "PLN Formato";
    begin
        if BOMComponent.IsTemporary() or (BOMComponent.Type <> BOMComponent.Type::Item) then
            exit;
        if Formato.AsignarFormatos(BOMComponent."Parent Item No.", true) then
            RecalculatePlannedItem(BOMComponent."Parent Item No.");
    end;

    local procedure RecalculateAssemblyItem(AssemblyHeader: Record "Assembly Header")
    begin
        if AssemblyHeader.IsTemporary() then
            exit;
        if (AssemblyHeader."Document Type" <> AssemblyHeader."Document Type"::Order) or (AssemblyHeader."Item No." = '') then
            exit;
        RecalculatePlannedItem(AssemblyHeader."Item No.");
    end;

    /// <summary>
    /// Recalcula el producto si está en el MPS y el MPS tiene almacén MRP. Sin él no hace nada,
    /// para no bloquear el ensamblado de las empresas que no usan el MPS.
    /// </summary>
    local procedure RecalculatePlannedItem(ItemNo: Code[20])
    var
        MPSSetup: Record "PLN Config. MPS";
        Item: Record Item;
    begin
        Item."No." := ItemNo;
        if not Item.PLNEnUniversoMPS() then
            exit;
        MPSSetup.SetLoadFields("Almacen MRP");
        if not MPSSetup.Get() then
            exit;
        if MPSSetup."Almacen MRP" = '' then
            exit;
        RecalculateItem(ItemNo);
    end;

    procedure RecalculateAll()
    var
        MPSSetup: Record "PLN Config. MPS";
        Item: Record Item;
        WeeklyPlan: Record "PLN Plan Semanal";
        TempHorizonWeek: Record "PLN Plan Semanal" temporary;
        RunDateTime: DateTime;
    begin
        MPSSetup.GetSetup();
        MPSSetup.TestField("Almacen MRP");
        // Al segundo: SQL redondea los milisegundos y el filtro "<" de la
        // retirada daría por no recalculadas filas que sí lo están.
        RunDateTime := RoundDateTime(CurrentDateTime(), 1000, '<');
        BuildHorizon(MPSSetup, TempHorizonWeek);

        Item.PLNFiltrarUniversoMPS();
        Item.SetLoadFields("No.");
        if Item.FindSet() then
            repeat
                CalculateItem(MPSSetup, Item."No.", TempHorizonWeek, RunDateTime);
            until Item.Next() = 0;

        // Lo que no se ha recalculado en esta pasada (producto fuera del MPS)
        // se queda sin propuesta desde la semana en curso.
        TempHorizonWeek.FindFirst();
        WeeklyPlan.SetCurrentKey("Lunes Semana");
        WeeklyPlan.SetFilter("Lunes Semana", '>=%1', TempHorizonWeek."Lunes Semana");
        WeeklyPlan.SetFilter("Calculado El", '<%1', RunDateTime);
        WeeklyPlan.SetFilter("Fab. Propuesta", '<>0');
        WeeklyPlan.ModifyAll("Fab. Propuesta", 0);
    end;

    procedure RecalculateItem(ItemNo: Code[20])
    var
        MPSSetup: Record "PLN Config. MPS";
        Item: Record Item;
        WeeklyPlan: Record "PLN Plan Semanal";
        TempHorizonWeek: Record "PLN Plan Semanal" temporary;
    begin
        MPSSetup.GetSetup();
        MPSSetup.TestField("Almacen MRP");
        BuildHorizon(MPSSetup, TempHorizonWeek);

        Item."No." := ItemNo;
        if Item.PLNEnUniversoMPS() then begin
            CalculateItem(MPSSetup, ItemNo, TempHorizonWeek, RoundDateTime(CurrentDateTime(), 1000, '<'));
            exit;
        end;

        TempHorizonWeek.FindFirst();
        WeeklyPlan.SetRange("No. Producto", ItemNo);
        WeeklyPlan.SetFilter("Lunes Semana", '>=%1', TempHorizonWeek."Lunes Semana");
        WeeklyPlan.ModifyAll("Fab. Propuesta", 0);
    end;

    /// <summary>
    /// Cancela la propuesta de la semana, o la restaura si ya estaba cancelada,
    /// y recalcula el producto.
    /// </summary>
    procedure ToggleProposalCancelled(var WeeklyPlan: Record "PLN Plan Semanal")
    begin
        WeeklyPlan."Propuesta Cancelada" := not WeeklyPlan."Propuesta Cancelada";
        WeeklyPlan.Modify();
        RecalculateItem(WeeklyPlan."No. Producto");
        WeeklyPlan.Find();
    end;

    local procedure CalculateItem(MPSSetup: Record "PLN Config. MPS"; ItemNo: Code[20]; var TempHorizonWeek: Record "PLN Plan Semanal" temporary; CalculatedAt: DateTime)
    var
        Item: Record Item;
        TempFormatParameters: Record "PLN Formato" temporary;
        TempItemWeek: Record "PLN Plan Semanal" temporary;
        ForecastByWeek: Dictionary of [Integer, Decimal];
        ImputedByWeek: Dictionary of [Integer, Decimal];
        CancellingWeeks: List of [Integer];
        CancelledWeeks: List of [Integer];
        AnnualForecast: Decimal;
        InitialStock: Decimal;
        MinimumLot: Decimal;
        MakeToOrder: Boolean;
        HasFixedStock: Boolean;
        FixedStockMinimum: Decimal;
        FixedStockQty: Decimal;
        SalesShortage: Decimal;
    begin
        Item.SetLoadFields("Replenishment System", "PLN Cod. Formato", "PLN Accion Bajo Pedido", "Reordering Policy", "Reorder Point", "Reorder Quantity");
        Item.Get(ItemNo);

        LoadForecast(MPSSetup, ItemNo, TempHorizonWeek, ForecastByWeek);
        LoadImputedProduction(MPSSetup, ItemNo, TempHorizonWeek, ImputedByWeek, CancellingWeeks);
        LoadCancelledProposals(ItemNo, CancelledWeeks);
        FillItemWeeks(ItemNo, TempHorizonWeek, ForecastByWeek, MPSSetup."Anios Fallback Prevision", ImputedByWeek, CancellingWeeks, CancelledWeeks, TempItemWeek, AnnualForecast);

        GetFormatParameters(MPSSetup, Item."PLN Cod. Formato", TempFormatParameters);
        MakeToOrder := IsMakeToOrder(Item."PLN Accion Bajo Pedido", AnnualForecast, TempFormatParameters."Limite Bajo Pedido");
        if TempFormatParameters."Fabricaciones Anuales" = 0 then
            MinimumLot := AnnualForecast
        else
            MinimumLot := AnnualForecast / TempFormatParameters."Fabricaciones Anuales";
        HasFixedStock := GetFixedStock(Item, FixedStockMinimum, FixedStockQty);
        InitialStock := GetInventory(MPSSetup, Item);
        if MakeToOrder then
            SalesShortage := GetSalesShortage(MPSSetup, ItemNo, InitialStock);

        CalculateProposal(
            TempItemWeek, TempFormatParameters, InitialStock, MinimumLot, MakeToOrder,
            Item."Replenishment System" = Item."Replenishment System"::Purchase,
            SalesShortage, HasFixedStock, FixedStockMinimum, FixedStockQty);

        SaveItemWeeks(TempItemWeek, CalculatedAt);
    end;

    /// <summary>
    /// Las semanas del horizonte del MPS, desde la semana de la fecha de trabajo,
    /// con su temporada.
    /// </summary>
    internal procedure BuildHorizon(MPSSetup: Record "PLN Config. MPS"; var TempHorizonWeek: Record "PLN Plan Semanal" temporary)
    var
        SeasonWeek: Record "PLN Semana Temporada";
        WeekStart: Date;
        WeekCount: Integer;
        i: Integer;
    begin
        TempHorizonWeek.Reset();
        TempHorizonWeek.DeleteAll();
        WeekStart := DWY2Date(1, Date2DWY(WorkDate(), 2), Date2DWY(WorkDate(), 3));
        WeekCount := MPSSetup."Semanas Horizonte";
        if WeekCount = 0 then
            WeekCount := WeeksInIsoYear(Date2DWY(WeekStart, 3));

        for i := 1 to WeekCount do begin
            TempHorizonWeek.Init();
            TempHorizonWeek."Anio" := Date2DWY(WeekStart, 3);
            TempHorizonWeek."Semana" := Date2DWY(WeekStart, 2);
            TempHorizonWeek."Lunes Semana" := WeekStart;
            if SeasonWeek.Get(TempHorizonWeek."Semana") then
                TempHorizonWeek."Temporada" := SeasonWeek."Temporada";
            TempHorizonWeek.Insert();
            WeekStart += 7;
        end;
    end;

    /// <summary>
    /// Previsión total (AND + DT) de la previsión semanal propia, por semana ISO del
    /// horizonte y de los años anteriores para el fallback cíclico, como Node
    /// (cargarPrevisiones). Una semana sin fila no tiene clave, que es distinto de una
    /// previsión 0.
    /// </summary>
    local procedure LoadForecast(MPSSetup: Record "PLN Config. MPS"; ItemNo: Code[20]; var TempHorizonWeek: Record "PLN Plan Semanal" temporary; var ForecastByWeek: Dictionary of [Integer, Decimal])
    var
        PrevisionSemanal: Record "PLN Prevision Semanal";
        LastWeekKey: Integer;
    begin
        TempHorizonWeek.FindLast();
        LastWeekKey := TempHorizonWeek.WeekKey();
        TempHorizonWeek.FindFirst();
        PrevisionSemanal.SetRange("No. Producto", ItemNo);
        PrevisionSemanal.SetRange(Anio, TempHorizonWeek."Anio" - MPSSetup."Anios Fallback Prevision", LastWeekKey div 100);
        PrevisionSemanal.SetLoadFields(Anio, Semana, "Final Total");
        if PrevisionSemanal.FindSet() then
            repeat
                if PrevisionSemanal.Anio * 100 + PrevisionSemanal.Semana <= LastWeekKey then
                    ForecastByWeek.Add(PrevisionSemanal.Anio * 100 + PrevisionSemanal.Semana, PrevisionSemanal."Final Total");
            until PrevisionSemanal.Next() = 0;
    end;

    /// <summary>
    /// FI = pedidos de ensamblado abiertos del almacén MRP, por semana ISO de su fecha de
    /// vencimiento (el día que se fabrica), con su cantidad pendiente. Lo registrado ya es stock.
    /// </summary>
    local procedure LoadImputedProduction(MPSSetup: Record "PLN Config. MPS"; ItemNo: Code[20]; var TempHorizonWeek: Record "PLN Plan Semanal" temporary; var ImputedByWeek: Dictionary of [Integer, Decimal]; var CancellingWeeks: List of [Integer])
    var
        AssemblyHeader: Record "Assembly Header";
        FromDate: Date;
        ToDate: Date;
        YearWeek: Integer;
        WeekQty: Decimal;
    begin
        TempHorizonWeek.FindFirst();
        FromDate := TempHorizonWeek."Lunes Semana";
        TempHorizonWeek.FindLast();
        ToDate := TempHorizonWeek."Lunes Semana" + 6;

        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetRange("Item No.", ItemNo);
        AssemblyHeader.SetRange("Location Code", MPSSetup."Almacen MRP");
        AssemblyHeader.SetRange("Due Date", FromDate, ToDate);
        // Un embotellado vencido deja de contar como fabricación imputada (Node: «no realizada»).
        AssemblyHeader.PLNFiltrarNoVencidos();
        AssemblyHeader.SetLoadFields("Due Date", "Remaining Quantity (Base)", "PLN Respeta Prop. Anteriores");
        if AssemblyHeader.FindSet() then
            repeat
                YearWeek := Date2DWY(AssemblyHeader."Due Date", 3) * 100 + Date2DWY(AssemblyHeader."Due Date", 2);
                if ImputedByWeek.Get(YearWeek, WeekQty) then
                    ImputedByWeek.Set(YearWeek, WeekQty + AssemblyHeader."Remaining Quantity (Base)")
                else
                    ImputedByWeek.Add(YearWeek, AssemblyHeader."Remaining Quantity (Base)");
                if (not AssemblyHeader."PLN Respeta Prop. Anteriores") and (not CancellingWeeks.Contains(YearWeek)) then
                    CancellingWeeks.Add(YearWeek);
            until AssemblyHeader.Next() = 0;
    end;

    /// <summary>
    /// Semanas con la propuesta cancelada por el planificador.
    /// </summary>
    local procedure LoadCancelledProposals(ItemNo: Code[20]; var CancelledWeeks: List of [Integer])
    var
        WeeklyPlan: Record "PLN Plan Semanal";
    begin
        WeeklyPlan.SetRange("No. Producto", ItemNo);
        WeeklyPlan.SetRange("Propuesta Cancelada", true);
        WeeklyPlan.SetLoadFields("Anio", "Semana");
        if WeeklyPlan.FindSet() then
            repeat
                CancelledWeeks.Add(WeeklyPlan.WeekKey());
            until WeeklyPlan.Next() = 0;
    end;

    local procedure FillItemWeeks(ItemNo: Code[20]; var TempHorizonWeek: Record "PLN Plan Semanal" temporary; ForecastByWeek: Dictionary of [Integer, Decimal]; FallbackYears: Integer; ImputedByWeek: Dictionary of [Integer, Decimal]; CancellingWeeks: List of [Integer]; CancelledWeeks: List of [Integer]; var TempItemWeek: Record "PLN Plan Semanal" temporary; var AnnualForecast: Decimal)
    var
        ImputedQty: Decimal;
    begin
        TempItemWeek.Reset();
        TempItemWeek.DeleteAll();
        AnnualForecast := 0;
        TempHorizonWeek.FindSet();
        repeat
            TempItemWeek := TempHorizonWeek;
            TempItemWeek."No. Producto" := ItemNo;
            TempItemWeek."Prevision" := GetCyclicForecast(ForecastByWeek, FallbackYears, TempHorizonWeek."Anio", TempHorizonWeek."Semana");
            TempItemWeek."Tiene FI" := ImputedByWeek.Get(TempHorizonWeek.WeekKey(), ImputedQty);
            TempItemWeek."Fab. Imputada" := ImputedQty;
            TempItemWeek."FI Cancela Anteriores" := CancellingWeeks.Contains(TempHorizonWeek.WeekKey());
            TempItemWeek."Propuesta Cancelada" := CancelledWeeks.Contains(TempHorizonWeek.WeekKey());
            TempItemWeek.Insert();
            AnnualForecast += TempItemWeek."Prevision";
            ImputedQty := 0;
        until TempHorizonWeek.Next() = 0;
    end;

    /// <summary>
    /// La previsión de la semana; si la semana no tiene ninguna, la de la misma
    /// semana del año anterior, y así hasta los años atrás de la configuración. Si no hay, 0.
    /// </summary>
    local procedure GetCyclicForecast(ForecastByWeek: Dictionary of [Integer, Decimal]; FallbackYears: Integer; Year: Integer; WeekNo: Integer): Decimal
    var
        WeekForecast: Decimal;
        YearOffset: Integer;
    begin
        for YearOffset := 0 to FallbackYears do
            if ForecastByWeek.Get((Year - YearOffset) * 100 + WeekNo, WeekForecast) then
                exit(WeekForecast);
        exit(0);
    end;

    /// <summary>
    /// Parámetros del formato; los que valen 0 (o no hay formato) toman el
    /// valor por defecto de la configuración MPS.
    /// </summary>
    local procedure GetFormatParameters(MPSSetup: Record "PLN Config. MPS"; FormatCode: Code[20]; var TempFormatParameters: Record "PLN Formato" temporary)
    var
        Format: Record "PLN Formato";
    begin
        if (FormatCode <> '') and Format.Get(FormatCode) then
            TempFormatParameters := Format
        else
            TempFormatParameters.Init();
        if TempFormatParameters."Semanas Seguridad Alta" = 0 then
            TempFormatParameters."Semanas Seguridad Alta" := MPSSetup."Sem. Seguridad Alta Def.";
        if TempFormatParameters."Semanas Cobertura Alta" = 0 then
            TempFormatParameters."Semanas Cobertura Alta" := MPSSetup."Sem. Cobertura Alta Def.";
        if TempFormatParameters."Semanas Seguridad Baja" = 0 then
            TempFormatParameters."Semanas Seguridad Baja" := MPSSetup."Sem. Seguridad Baja Def.";
        if TempFormatParameters."Semanas Cobertura Baja" = 0 then
            TempFormatParameters."Semanas Cobertura Baja" := MPSSetup."Sem. Cobertura Baja Def.";
    end;

    local procedure IsMakeToOrder(MakeToOrderAction: Enum "PLN Accion Bajo Pedido"; AnnualForecast: Decimal; MakeToOrderLimit: Decimal): Boolean
    begin
        case MakeToOrderAction of
            MakeToOrderAction::Forzado:
                exit(true);
            MakeToOrderAction::Excluido:
                exit(false);
        end;
        exit((MakeToOrderLimit > 0) and (AnnualForecast < MakeToOrderLimit));
    end;

    /// <summary>
    /// Stock fijo = política de reposición estándar «Cantidad fija» del producto: si el stock baja del
    /// punto de pedido se propone la cantidad de pedido, en unidad base.
    /// </summary>
    local procedure GetFixedStock(Item: Record Item; var FixedStockMinimum: Decimal; var FixedStockQty: Decimal): Boolean
    begin
        if (Item."Reordering Policy" <> Item."Reordering Policy"::"Fixed Reorder Qty.") or (Item."Reorder Quantity" <= 0) then
            exit(false);
        FixedStockMinimum := Item."Reorder Point";
        FixedStockQty := Item."Reorder Quantity";
        exit(true);
    end;

    /// <summary>
    /// Stock del producto en el almacén MRP.
    /// </summary>
    internal procedure GetInventory(MPSSetup: Record "PLN Config. MPS"; var Item: Record Item): Decimal
    begin
        Item.SetRange("Location Filter", MPSSetup."Almacen MRP");
        Item.CalcFields(Inventory);
        exit(Item.Inventory);
    end;

    /// <summary>
    /// Capa 5: lo pendiente de servir de los pedidos de venta del almacén MRP que el stock no cubre.
    /// </summary>
    internal procedure GetSalesShortage(MPSSetup: Record "PLN Config. MPS"; ItemNo: Code[20]; InitialStock: Decimal): Decimal
    var
        Item: Record Item;
        CoveredQty: Decimal;
    begin
        Item.SetLoadFields("No.");
        Item.Get(ItemNo);
        Item.SetRange("Location Filter", MPSSetup."Almacen MRP");
        Item.CalcFields("Qty. on Sales Order");
        CoveredQty := InitialStock;
        if CoveredQty < 0 then
            CoveredQty := 0;
        if Item."Qty. on Sales Order" <= CoveredQty then
            exit(0);
        exit(Item."Qty. on Sales Order" - CoveredQty);
    end;

    local procedure SaveItemWeeks(var TempItemWeek: Record "PLN Plan Semanal" temporary; CalculatedAt: DateTime)
    var
        WeeklyPlan: Record "PLN Plan Semanal";
    begin
        TempItemWeek.Reset();
        if not TempItemWeek.FindSet() then
            exit;
        repeat
            TempItemWeek."Prevision" := Round(TempItemWeek."Prevision", 0.01);
            TempItemWeek."Fab. Imputada" := Round(TempItemWeek."Fab. Imputada", 0.01);
            TempItemWeek."Fab. Propuesta" := Round(TempItemWeek."Fab. Propuesta", 0.01);
            TempItemWeek."Fab. Efectiva" := Round(TempItemWeek."Fab. Efectiva", 0.01);
            TempItemWeek."Stock Proyectado Inicio" := Round(TempItemWeek."Stock Proyectado Inicio", 0.01);
            TempItemWeek."Lote Minimo" := Round(TempItemWeek."Lote Minimo", 0.01);
            TempItemWeek."Calculado El" := CalculatedAt;
            if WeeklyPlan.Get(TempItemWeek."No. Producto", TempItemWeek."Anio", TempItemWeek."Semana") then begin
                WeeklyPlan.TransferFields(TempItemWeek, false);
                WeeklyPlan.Modify();
            end else begin
                WeeklyPlan := TempItemWeek;
                WeeklyPlan.Insert();
            end;
        until TempItemWeek.Next() = 0;
    end;

    /// <summary>
    /// Semanas del año ISO según el calendario de BC: las semanas que empiezan
    /// entre el lunes de su semana 1 y el de la semana 1 del año siguiente.
    /// </summary>
    local procedure WeeksInIsoYear(Year: Integer): Integer
    var
        CalendarWeek: Record Date;
    begin
        CalendarWeek.SetRange("Period Type", CalendarWeek."Period Type"::Week);
        CalendarWeek.SetRange("Period Start", DWY2Date(1, 1, Year), DWY2Date(1, 1, Year + 1) - 1);
        exit(CalendarWeek.Count());
    end;

    internal procedure CalculateProposal(var TempWeeklyPlan: Record "PLN Plan Semanal" temporary; FormatParameters: Record "PLN Formato"; InitialStock: Decimal; MinimumLot: Decimal; MakeToOrder: Boolean; Purchased: Boolean; SalesShortage: Decimal; HasFixedStock: Boolean; FixedStockMinimum: Decimal; FixedStockQty: Decimal)
    var
        TempForecastWeek: Record "PLN Plan Semanal" temporary;
        LastCancellingWeek: Integer;
        Stock: Decimal;
        AutoQty: Decimal;
        IsFirstWeek: Boolean;
    begin
        TempWeeklyPlan.Reset();
        TempForecastWeek.Copy(TempWeeklyPlan, true);
        LastCancellingWeek := GetLastCancellingWeek(TempForecastWeek);
        Stock := InitialStock;
        IsFirstWeek := true;
        if not TempWeeklyPlan.FindSet() then
            exit;
        repeat
            case true of
                Purchased:
                    AutoQty := 0;
                HasFixedStock:
                    // Stock fijo: no mira las FI posteriores, sí las canceladas.
                    if (not TempWeeklyPlan."Propuesta Cancelada") and (Stock < FixedStockMinimum) then
                        AutoQty := FixedStockQty
                    else
                        AutoQty := 0;
                MakeToOrder:
                    // Capa 5: solo la primera semana y por la falta exacta. No mira las canceladas.
                    if IsFirstWeek and (SalesShortage > 0) and (TempWeeklyPlan.WeekKey() >= LastCancellingWeek) then
                        AutoQty := SalesShortage
                    else
                        AutoQty := 0;
                else
                    if TempWeeklyPlan."Propuesta Cancelada" or (TempWeeklyPlan.WeekKey() < LastCancellingWeek) then
                        AutoQty := 0
                    else
                        AutoQty := CalculateCoverageQty(TempWeeklyPlan, TempForecastWeek, FormatParameters, Stock, MinimumLot);
            end;

            TempWeeklyPlan."Se Compra" := Purchased;
            TempWeeklyPlan."Stock Fijo" := HasFixedStock and not Purchased;
            TempWeeklyPlan."Bajo Pedido" := MakeToOrder and not HasFixedStock;
            TempWeeklyPlan."Lote Minimo" := MinimumLot;
            TempWeeklyPlan."Fab. Propuesta" := AutoQty;
            if TempWeeklyPlan."Tiene FI" then
                TempWeeklyPlan."Fab. Efectiva" := TempWeeklyPlan."Fab. Imputada"
            else
                TempWeeklyPlan."Fab. Efectiva" := AutoQty;
            TempWeeklyPlan."Stock Proyectado Inicio" := Stock;
            TempWeeklyPlan.Modify();

            Stock := Stock + TempWeeklyPlan."Fab. Efectiva" - TempWeeklyPlan."Prevision";
            IsFirstWeek := false;
        until TempWeeklyPlan.Next() = 0;
    end;

    /// <summary>
    /// Capa 4: si la previsión de las semanas de seguridad supera el stock,
    /// se propone cubrir las semanas de cobertura, como mínimo el lote mínimo.
    /// </summary>
    local procedure CalculateCoverageQty(TempWeek: Record "PLN Plan Semanal" temporary; var TempForecastWeek: Record "PLN Plan Semanal" temporary; FormatParameters: Record "PLN Formato"; Stock: Decimal; MinimumLot: Decimal): Decimal
    var
        SafetyForecast: Decimal;
        CoverageForecast: Decimal;
        Deficit: Decimal;
    begin
        if TempWeek."Temporada" = TempWeek."Temporada"::High then begin
            SafetyForecast := SumForecast(TempForecastWeek, TempWeek, FormatParameters."Semanas Seguridad Alta");
            CoverageForecast := SumForecast(TempForecastWeek, TempWeek, FormatParameters."Semanas Cobertura Alta");
        end else begin
            SafetyForecast := SumForecast(TempForecastWeek, TempWeek, FormatParameters."Semanas Seguridad Baja");
            CoverageForecast := SumForecast(TempForecastWeek, TempWeek, FormatParameters."Semanas Cobertura Baja");
        end;

        if (SafetyForecast <= 0) or (SafetyForecast <= Stock) then
            exit(0);
        Deficit := CoverageForecast - Stock;
        if Deficit < MinimumLot then
            exit(MinimumLot);
        exit(Deficit);
    end;

    /// <summary>
    /// Suma la previsión desde la semana dada hacia adelante, WeekCount semanas
    /// (una fracción cuenta como semana entera) sin pasar del horizonte.
    /// </summary>
    local procedure SumForecast(var TempForecastWeek: Record "PLN Plan Semanal" temporary; FromWeek: Record "PLN Plan Semanal" temporary; WeekCount: Decimal) Total: Decimal
    var
        WeeksSummed: Integer;
    begin
        if WeekCount <= 0 then
            exit(0);
        TempForecastWeek.Get(FromWeek."No. Producto", FromWeek."Anio", FromWeek."Semana");
        repeat
            Total += TempForecastWeek."Prevision";
            WeeksSummed += 1;
        until (WeeksSummed >= WeekCount) or (TempForecastWeek.Next() = 0);
    end;

    /// <summary>
    /// La última semana con una FI que cancela las propuestas anteriores. Las
    /// semanas anteriores a ella quedan sin propuesta automática. 0 si no hay.
    /// </summary>
    local procedure GetLastCancellingWeek(var TempForecastWeek: Record "PLN Plan Semanal" temporary): Integer
    begin
        TempForecastWeek.SetRange("Tiene FI", true);
        TempForecastWeek.SetRange("FI Cancela Anteriores", true);
        if TempForecastWeek.FindLast() then begin
            TempForecastWeek.Reset();
            exit(TempForecastWeek.WeekKey());
        end;
        TempForecastWeek.Reset();
        exit(0);
    end;
}
