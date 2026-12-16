namespace ProyectoVictor.MPS;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;
using Microsoft.Manufacturing.Forecast;
using Microsoft.Sales.Document;

/// <summary>
/// Propuesta MPS: prepara los datos de BC de cada producto (previsión con
/// fallback cíclico, temporadas, pedidos de ensamblado abiertos como FI,
/// stock, falta de pedidos de venta, bajo pedido, lote mínimo y stock fijo),
/// llama al cálculo puro y guarda el plan semanal.
/// Al ejecutarse desde la cola de proyectos recalcula todo el plan.
/// </summary>
codeunit 52001 "PVR Gestion Plan MPS"
{
    trigger OnRun()
    begin
        RecalculateAll();
    end;

    procedure RecalculateAll()
    var
        MPSSetup: Record "PVR Config. MPS";
        Item: Record Item;
        WeeklyPlan: Record "PVR Plan Semanal";
        TempHorizonWeek: Record "PVR Plan Semanal" temporary;
        MPSComponentForecast: Codeunit "PVR Prevision Componentes MPS";
        RunDateTime: DateTime;
    begin
        GetCheckedSetup(MPSSetup);
        // Al segundo: SQL redondea los milisegundos y el filtro "<" de la
        // retirada daría por no recalculadas filas que sí lo están.
        RunDateTime := RoundDateTime(CurrentDateTime(), 1000, '<');
        BuildHorizon(MPSSetup, TempHorizonWeek);

        Item.SetRange("PVR Include in MPS", true);
        Item.SetRange(Blocked, false);
        Item.SetLoadFields("No.");
        if Item.FindSet() then
            repeat
                CalculateItem(MPSSetup, Item."No.", TempHorizonWeek, RunDateTime);
            until Item.Next() = 0;

        // Lo que no se ha recalculado en esta pasada (producto fuera del MPS)
        // se queda sin propuesta desde la semana en curso.
        TempHorizonWeek.FindFirst();
        WeeklyPlan.SetCurrentKey("Week Start Date");
        WeeklyPlan.SetFilter("Week Start Date", '>=%1', TempHorizonWeek."Week Start Date");
        WeeklyPlan.SetFilter("Last Calculated", '<%1', RunDateTime);
        WeeklyPlan.SetFilter("Proposed Qty.", '<>0');
        WeeklyPlan.ModifyAll("Proposed Qty.", 0);

        MPSComponentForecast.Generate();
    end;

    procedure RecalculateItem(ItemNo: Code[20])
    var
        MPSSetup: Record "PVR Config. MPS";
        Item: Record Item;
        WeeklyPlan: Record "PVR Plan Semanal";
        TempHorizonWeek: Record "PVR Plan Semanal" temporary;
    begin
        GetCheckedSetup(MPSSetup);
        BuildHorizon(MPSSetup, TempHorizonWeek);

        Item.SetLoadFields("PVR Include in MPS", Blocked);
        Item.Get(ItemNo);
        if Item."PVR Include in MPS" and not Item.Blocked then begin
            CalculateItem(MPSSetup, ItemNo, TempHorizonWeek, RoundDateTime(CurrentDateTime(), 1000, '<'));
            exit;
        end;

        TempHorizonWeek.FindFirst();
        WeeklyPlan.SetRange("Item No.", ItemNo);
        WeeklyPlan.SetFilter("Week Start Date", '>=%1', TempHorizonWeek."Week Start Date");
        WeeklyPlan.ModifyAll("Proposed Qty.", 0);
    end;

    /// <summary>
    /// Cancela la propuesta de la semana, o la restaura si ya estaba cancelada,
    /// y recalcula el producto.
    /// </summary>
    procedure ToggleProposalCancelled(var WeeklyPlan: Record "PVR Plan Semanal")
    begin
        WeeklyPlan."Proposal Cancelled" := not WeeklyPlan."Proposal Cancelled";
        WeeklyPlan.Modify();
        RecalculateItem(WeeklyPlan."Item No.");
        WeeklyPlan.Find();
    end;

    local procedure CalculateItem(MPSSetup: Record "PVR Config. MPS"; ItemNo: Code[20]; var TempHorizonWeek: Record "PVR Plan Semanal" temporary; CalculatedAt: DateTime)
    var
        Item: Record Item;
        TempFormatParameters: Record "PVR Formato" temporary;
        TempItemWeek: Record "PVR Plan Semanal" temporary;
        ProductionNeedCalculator: Codeunit "PVR Calc. Necesidad Produccion";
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
        Item.SetLoadFields("Replenishment System", "PVR Format Code", "PVR Accion Bajo Pedido", "PVR Fixed Stock", "PVR Fixed Stock Min. Pallets", "PVR Fixed Stock Prod. Pallets");
        Item.Get(ItemNo);

        LoadForecast(MPSSetup, ItemNo, TempHorizonWeek, ForecastByWeek);
        LoadImputedProduction(ItemNo, TempHorizonWeek, ImputedByWeek, CancellingWeeks);
        LoadCancelledProposals(ItemNo, CancelledWeeks);
        FillItemWeeks(ItemNo, TempHorizonWeek, ForecastByWeek, ImputedByWeek, CancellingWeeks, CancelledWeeks, TempItemWeek, AnnualForecast);

        GetFormatParameters(MPSSetup, Item."PVR Format Code", TempFormatParameters);
        MakeToOrder := IsMakeToOrder(Item."PVR Accion Bajo Pedido", AnnualForecast, TempFormatParameters."Make-to-Order Limit");
        if TempFormatParameters."Annual Productions" = 0 then
            MinimumLot := AnnualForecast
        else
            MinimumLot := AnnualForecast / TempFormatParameters."Annual Productions";
        HasFixedStock := GetFixedStock(MPSSetup, Item, FixedStockMinimum, FixedStockQty);
        InitialStock := GetInventory(MPSSetup, Item);
        if MakeToOrder then
            SalesShortage := GetSalesShortage(ItemNo, InitialStock);

        ProductionNeedCalculator.Calculate(
            TempItemWeek, TempFormatParameters, InitialStock, MinimumLot, MakeToOrder,
            Item."Replenishment System" = Item."Replenishment System"::Purchase,
            SalesShortage, HasFixedStock, FixedStockMinimum, FixedStockQty);

        SaveItemWeeks(TempItemWeek, CalculatedAt);
    end;

    /// <summary>
    /// Las semanas del horizonte del MPS, desde la semana de la fecha de trabajo,
    /// con su temporada.
    /// </summary>
    internal procedure BuildHorizon(MPSSetup: Record "PVR Config. MPS"; var TempHorizonWeek: Record "PVR Plan Semanal" temporary)
    var
        SeasonWeek: Record "PVR Semana Temporada";
        WeekStart: Date;
        WeekCount: Integer;
        i: Integer;
    begin
        TempHorizonWeek.Reset();
        TempHorizonWeek.DeleteAll();
        WeekStart := DWY2Date(1, Date2DWY(WorkDate(), 2), Date2DWY(WorkDate(), 3));
        WeekCount := MPSSetup."Horizon Weeks";
        if WeekCount = 0 then
            WeekCount := WeeksInIsoYear(Date2DWY(WeekStart, 3));

        for i := 1 to WeekCount do begin
            TempHorizonWeek.Init();
            TempHorizonWeek.Year := Date2DWY(WeekStart, 3);
            TempHorizonWeek."Week No." := Date2DWY(WeekStart, 2);
            TempHorizonWeek."Week Start Date" := WeekStart;
            if SeasonWeek.Get(TempHorizonWeek."Week No.") then
                TempHorizonWeek.Season := SeasonWeek.Season;
            TempHorizonWeek.Insert();
            WeekStart += 7;
        end;
    end;

    /// <summary>
    /// Previsión por semana ISO del horizonte y de los tres años anteriores,
    /// para poder aplicar el fallback cíclico. Una semana sin movimientos no
    /// tiene clave, que es distinto de una previsión 0.
    /// </summary>
    local procedure LoadForecast(MPSSetup: Record "PVR Config. MPS"; ItemNo: Code[20]; var TempHorizonWeek: Record "PVR Plan Semanal" temporary; var ForecastByWeek: Dictionary of [Integer, Decimal])
    var
        ProductionForecastEntry: Record "Production Forecast Entry";
        FromDate: Date;
        ToDate: Date;
        YearWeek: Integer;
        WeekForecast: Decimal;
    begin
        TempHorizonWeek.FindFirst();
        FromDate := DWY2Date(1, 1, TempHorizonWeek.Year - GetMaxPreviousForecastYears());
        TempHorizonWeek.FindLast();
        ToDate := TempHorizonWeek."Week Start Date" + 6;

        ProductionForecastEntry.SetCurrentKey("Production Forecast Name", "Item No.", "Component Forecast", "Forecast Date");
        ProductionForecastEntry.SetRange("Production Forecast Name", MPSSetup."Forecast Name");
        ProductionForecastEntry.SetRange("Item No.", ItemNo);
        ProductionForecastEntry.SetRange("Component Forecast", false);
        ProductionForecastEntry.SetRange("Forecast Date", FromDate, ToDate);
        ProductionForecastEntry.SetLoadFields("Forecast Date", "Forecast Quantity (Base)");
        if ProductionForecastEntry.FindSet() then
            repeat
                YearWeek := Date2DWY(ProductionForecastEntry."Forecast Date", 3) * 100 + Date2DWY(ProductionForecastEntry."Forecast Date", 2);
                if ForecastByWeek.Get(YearWeek, WeekForecast) then
                    ForecastByWeek.Set(YearWeek, WeekForecast + ProductionForecastEntry."Forecast Quantity (Base)")
                else
                    ForecastByWeek.Add(YearWeek, ProductionForecastEntry."Forecast Quantity (Base)");
            until ProductionForecastEntry.Next() = 0;
    end;

    /// <summary>
    /// FI = pedidos de ensamblado abiertos, por semana ISO de su fecha inicial,
    /// con su cantidad pendiente. Lo ya registrado está en el inventario.
    /// </summary>
    local procedure LoadImputedProduction(ItemNo: Code[20]; var TempHorizonWeek: Record "PVR Plan Semanal" temporary; var ImputedByWeek: Dictionary of [Integer, Decimal]; var CancellingWeeks: List of [Integer])
    var
        AssemblyHeader: Record "Assembly Header";
        FromDate: Date;
        ToDate: Date;
        YearWeek: Integer;
        WeekQty: Decimal;
    begin
        TempHorizonWeek.FindFirst();
        FromDate := TempHorizonWeek."Week Start Date";
        TempHorizonWeek.FindLast();
        ToDate := TempHorizonWeek."Week Start Date" + 6;

        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetRange("Item No.", ItemNo);
        AssemblyHeader.SetRange("Starting Date", FromDate, ToDate);
        AssemblyHeader.SetLoadFields("Starting Date", "Remaining Quantity (Base)", "PVR Respects Prev. Proposals");
        if AssemblyHeader.FindSet() then
            repeat
                YearWeek := Date2DWY(AssemblyHeader."Starting Date", 3) * 100 + Date2DWY(AssemblyHeader."Starting Date", 2);
                if ImputedByWeek.Get(YearWeek, WeekQty) then
                    ImputedByWeek.Set(YearWeek, WeekQty + AssemblyHeader."Remaining Quantity (Base)")
                else
                    ImputedByWeek.Add(YearWeek, AssemblyHeader."Remaining Quantity (Base)");
                if (not AssemblyHeader."PVR Respects Prev. Proposals") and (not CancellingWeeks.Contains(YearWeek)) then
                    CancellingWeeks.Add(YearWeek);
            until AssemblyHeader.Next() = 0;
    end;

    /// <summary>
    /// Semanas con la propuesta cancelada por el planificador.
    /// </summary>
    local procedure LoadCancelledProposals(ItemNo: Code[20]; var CancelledWeeks: List of [Integer])
    var
        WeeklyPlan: Record "PVR Plan Semanal";
    begin
        WeeklyPlan.SetRange("Item No.", ItemNo);
        WeeklyPlan.SetRange("Proposal Cancelled", true);
        WeeklyPlan.SetLoadFields(Year, "Week No.");
        if WeeklyPlan.FindSet() then
            repeat
                CancelledWeeks.Add(WeeklyPlan.WeekKey());
            until WeeklyPlan.Next() = 0;
    end;

    local procedure FillItemWeeks(ItemNo: Code[20]; var TempHorizonWeek: Record "PVR Plan Semanal" temporary; ForecastByWeek: Dictionary of [Integer, Decimal]; ImputedByWeek: Dictionary of [Integer, Decimal]; CancellingWeeks: List of [Integer]; CancelledWeeks: List of [Integer]; var TempItemWeek: Record "PVR Plan Semanal" temporary; var AnnualForecast: Decimal)
    var
        ImputedQty: Decimal;
    begin
        TempItemWeek.Reset();
        TempItemWeek.DeleteAll();
        AnnualForecast := 0;
        TempHorizonWeek.FindSet();
        repeat
            TempItemWeek := TempHorizonWeek;
            TempItemWeek."Item No." := ItemNo;
            TempItemWeek.Forecast := GetCyclicForecast(ForecastByWeek, TempHorizonWeek.Year, TempHorizonWeek."Week No.");
            TempItemWeek."Has Imputed Production" := ImputedByWeek.Get(TempHorizonWeek.WeekKey(), ImputedQty);
            TempItemWeek."Imputed Qty." := ImputedQty;
            TempItemWeek."Imputed Cancels Previous" := CancellingWeeks.Contains(TempHorizonWeek.WeekKey());
            TempItemWeek."Proposal Cancelled" := CancelledWeeks.Contains(TempHorizonWeek.WeekKey());
            TempItemWeek.Insert();
            AnnualForecast += TempItemWeek.Forecast;
            ImputedQty := 0;
        until TempHorizonWeek.Next() = 0;
    end;

    /// <summary>
    /// La previsión de la semana; si la semana no tiene ninguna, la de la misma
    /// semana del año anterior, y así hasta tres años atrás. Si no hay, 0.
    /// </summary>
    local procedure GetCyclicForecast(ForecastByWeek: Dictionary of [Integer, Decimal]; Year: Integer; WeekNo: Integer): Decimal
    var
        WeekForecast: Decimal;
        YearOffset: Integer;
    begin
        for YearOffset := 0 to GetMaxPreviousForecastYears() do
            if ForecastByWeek.Get((Year - YearOffset) * 100 + WeekNo, WeekForecast) then
                exit(WeekForecast);
        exit(0);
    end;

    /// <summary>
    /// Parámetros del formato; los que valen 0 (o no hay formato) toman el
    /// valor por defecto de la configuración MPS.
    /// </summary>
    local procedure GetFormatParameters(MPSSetup: Record "PVR Config. MPS"; FormatCode: Code[20]; var TempFormatParameters: Record "PVR Formato" temporary)
    var
        Format: Record "PVR Formato";
    begin
        if (FormatCode <> '') and Format.Get(FormatCode) then
            TempFormatParameters := Format
        else
            TempFormatParameters.Init();
        if TempFormatParameters."Safety Weeks High" = 0 then
            TempFormatParameters."Safety Weeks High" := MPSSetup."Def. Safety Weeks High";
        if TempFormatParameters."Coverage Weeks High" = 0 then
            TempFormatParameters."Coverage Weeks High" := MPSSetup."Def. Coverage Weeks High";
        if TempFormatParameters."Safety Weeks Low" = 0 then
            TempFormatParameters."Safety Weeks Low" := MPSSetup."Def. Safety Weeks Low";
        if TempFormatParameters."Coverage Weeks Low" = 0 then
            TempFormatParameters."Coverage Weeks Low" := MPSSetup."Def. Coverage Weeks Low";
    end;

    local procedure IsMakeToOrder(MakeToOrderAction: Enum "PVR Accion Bajo Pedido"; AnnualForecast: Decimal; MakeToOrderLimit: Decimal): Boolean
    begin
        case MakeToOrderAction of
            MakeToOrderAction::Force:
                exit(true);
            MakeToOrderAction::Exclude:
                exit(false);
        end;
        exit((MakeToOrderLimit > 0) and (AnnualForecast < MakeToOrderLimit));
    end;

    local procedure GetFixedStock(MPSSetup: Record "PVR Config. MPS"; Item: Record Item; var FixedStockMinimum: Decimal; var FixedStockQty: Decimal): Boolean
    var
        ItemUnitOfMeasure: Record "Item Unit of Measure";
    begin
        if not Item."PVR Fixed Stock" then
            exit(false);
        MPSSetup.TestField("Pallet Unit of Measure");
        ItemUnitOfMeasure.SetLoadFields("Qty. per Unit of Measure");
        if not ItemUnitOfMeasure.Get(Item."No.", MPSSetup."Pallet Unit of Measure") then
            exit(false);
        if ItemUnitOfMeasure."Qty. per Unit of Measure" = 0 then
            exit(false);
        FixedStockMinimum := Round(Item."PVR Fixed Stock Min. Pallets" * ItemUnitOfMeasure."Qty. per Unit of Measure", 1);
        FixedStockQty := Round(Item."PVR Fixed Stock Prod. Pallets" * ItemUnitOfMeasure."Qty. per Unit of Measure", 1);
        exit(true);
    end;

    internal procedure GetInventory(MPSSetup: Record "PVR Config. MPS"; var Item: Record Item): Decimal
    begin
        Item.SetFilter("Location Filter", MPSSetup."Stock Location Filter");
        Item.CalcFields(Inventory);
        exit(Item.Inventory);
    end;

    /// <summary>
    /// Capa 5: lo pendiente de servir de los pedidos de venta con fecha de envío
    /// que el stock no cubre.
    /// </summary>
    internal procedure GetSalesShortage(ItemNo: Code[20]; InitialStock: Decimal): Decimal
    var
        SalesLine: Record "Sales Line";
        CoveredQty: Decimal;
    begin
        SalesLine.SetRange("Document Type", SalesLine."Document Type"::Order);
        SalesLine.SetRange(Type, SalesLine.Type::Item);
        SalesLine.SetRange("No.", ItemNo);
        SalesLine.SetFilter("Shipment Date", '<>%1', 0D);
        SalesLine.CalcSums("Outstanding Qty. (Base)");
        CoveredQty := InitialStock;
        if CoveredQty < 0 then
            CoveredQty := 0;
        if SalesLine."Outstanding Qty. (Base)" <= CoveredQty then
            exit(0);
        exit(SalesLine."Outstanding Qty. (Base)" - CoveredQty);
    end;

    local procedure SaveItemWeeks(var TempItemWeek: Record "PVR Plan Semanal" temporary; CalculatedAt: DateTime)
    var
        WeeklyPlan: Record "PVR Plan Semanal";
    begin
        TempItemWeek.Reset();
        if not TempItemWeek.FindSet() then
            exit;
        repeat
            TempItemWeek.Forecast := Round(TempItemWeek.Forecast, 0.01);
            TempItemWeek."Imputed Qty." := Round(TempItemWeek."Imputed Qty.", 0.01);
            TempItemWeek."Proposed Qty." := Round(TempItemWeek."Proposed Qty.", 0.01);
            TempItemWeek."Effective Qty." := Round(TempItemWeek."Effective Qty.", 0.01);
            TempItemWeek."Projected Start Stock" := Round(TempItemWeek."Projected Start Stock", 0.01);
            TempItemWeek."Minimum Lot" := Round(TempItemWeek."Minimum Lot", 0.01);
            TempItemWeek."Last Calculated" := CalculatedAt;
            if WeeklyPlan.Get(TempItemWeek."Item No.", TempItemWeek.Year, TempItemWeek."Week No.") then begin
                WeeklyPlan.TransferFields(TempItemWeek, false);
                WeeklyPlan.Modify();
            end else begin
                WeeklyPlan := TempItemWeek;
                WeeklyPlan.Insert();
            end;
        until TempItemWeek.Next() = 0;
    end;

    internal procedure GetCheckedSetup(var MPSSetup: Record "PVR Config. MPS")
    begin
        MPSSetup.GetSetup();
        MPSSetup.TestField("Forecast Name");
    end;

    local procedure WeeksInIsoYear(Year: Integer): Integer
    begin
        // El 28 de diciembre siempre cae en la última semana ISO del año.
        exit(Date2DWY(DMY2Date(28, 12, Year), 2));
    end;

    local procedure GetMaxPreviousForecastYears(): Integer
    begin
        exit(3);
    end;
}
