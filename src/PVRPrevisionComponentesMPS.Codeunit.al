namespace ProyectoVictor.MPS;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using Microsoft.Manufacturing.Forecast;

/// <summary>
/// Pasa la propuesta del MPS a la hoja de planificación estándar como previsión
/// de componentes. En las semanas sin FI, la fabricación propuesta se explota a
/// un nivel por la L.M. de ensamblado. Las semanas con FI no generan previsión:
/// sus componentes ya son demanda de los pedidos de ensamblado. Es la regla
/// «efectiva» del MRP de la app: la FI si existe y, si no, la propuesta.
/// Cada componente lleva una entrada por semana del horizonte, también con 0,
/// para que el periodo de cada previsión sea una semana y una FI no consuma la
/// previsión de otra semana.
/// </summary>
codeunit 52002 "PVR Prevision Componentes MPS"
{
    var
        SameForecastErr: Label 'La previsión de componentes MPS (%1) tiene que ser distinta de la previsión de ventas que lee el MPS.', Comment = '%1 = nombre de la previsión';
        ItemsWithReorderingPolicyErr: Label 'Hay %1 productos incluidos en el MPS con política de reaprovisionamiento. Déjela en blanco: si no, la hoja de planificación los vuelve a planificar además de la propuesta del MPS.', Comment = '%1 = número de productos';

    procedure Generate()
    var
        MPSSetup: Record "PVR Config. MPS";
        TempHorizonWeek: Record "PVR Plan Semanal" temporary;
        TempComponentWeek: Record "PVR Plan Semanal" temporary;
        MPSPlanMgt: Codeunit "PVR Gestion Plan MPS";
    begin
        MPSSetup.GetSetup();
        MPSSetup.TestField("Component Forecast Name");
        if MPSSetup."Component Forecast Name" = MPSSetup."Forecast Name" then
            Error(SameForecastErr, MPSSetup."Component Forecast Name");
        CheckParentsNotPlanned();

        MPSPlanMgt.BuildHorizon(MPSSetup, TempHorizonWeek);
        ExplodeProposals(TempHorizonWeek, TempComponentWeek);
        ReplaceForecastEntries(MPSSetup."Component Forecast Name", TempHorizonWeek, TempComponentWeek);
    end;

    local procedure CheckParentsNotPlanned()
    var
        Item: Record Item;
        ItemCount: Integer;
    begin
        Item.SetRange("PVR Include in MPS", true);
        Item.SetFilter("Reordering Policy", '<>%1', Item."Reordering Policy"::" ");
        ItemCount := Item.Count();
        if ItemCount <> 0 then
            Error(ItemsWithReorderingPolicyErr, ItemCount);
    end;

    /// <summary>
    /// Acumula por componente y semana la propuesta de las semanas sin FI por
    /// la cantidad por de su L.M. de ensamblado, en unidades base.
    /// </summary>
    local procedure ExplodeProposals(var TempHorizonWeek: Record "PVR Plan Semanal" temporary; var TempComponentWeek: Record "PVR Plan Semanal" temporary)
    var
        WeeklyPlan: Record "PVR Plan Semanal";
        TempBOMComponent: Record "BOM Component" temporary;
        LoadedParentNo: Code[20];
        FromDate: Date;
        ToDate: Date;
    begin
        TempHorizonWeek.FindFirst();
        FromDate := TempHorizonWeek."Week Start Date";
        TempHorizonWeek.FindLast();
        ToDate := TempHorizonWeek."Week Start Date";

        WeeklyPlan.SetRange("Week Start Date", FromDate, ToDate);
        WeeklyPlan.SetRange("Has Imputed Production", false);
        WeeklyPlan.SetFilter("Proposed Qty.", '<>0');
        WeeklyPlan.SetLoadFields("Proposed Qty.");
        if not WeeklyPlan.FindSet() then
            exit;
        LoadedParentNo := '';
        repeat
            if WeeklyPlan."Item No." <> LoadedParentNo then begin
                LoadBaseBOM(WeeklyPlan."Item No.", TempBOMComponent);
                LoadedParentNo := WeeklyPlan."Item No.";
            end;
            if TempBOMComponent.FindSet() then
                repeat
                    AddComponentQty(TempComponentWeek, TempHorizonWeek, TempBOMComponent."No.", WeeklyPlan.Year, WeeklyPlan."Week No.", WeeklyPlan."Proposed Qty." * TempBOMComponent."Quantity per");
                until TempBOMComponent.Next() = 0;
        until WeeklyPlan.Next() = 0;
    end;

    /// <summary>
    /// Las líneas de producto de la L.M. de ensamblado con la cantidad por
    /// pasada a la unidad base del componente. Los recursos no son material.
    /// </summary>
    local procedure LoadBaseBOM(ParentItemNo: Code[20]; var TempBOMComponent: Record "BOM Component" temporary)
    var
        BOMComponent: Record "BOM Component";
        ItemUnitOfMeasure: Record "Item Unit of Measure";
    begin
        TempBOMComponent.Reset();
        TempBOMComponent.DeleteAll();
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

    /// <summary>
    /// Suma la cantidad al componente y la semana. La primera vez que aparece
    /// un componente se le crean todas las semanas del horizonte a 0.
    /// </summary>
    local procedure AddComponentQty(var TempComponentWeek: Record "PVR Plan Semanal" temporary; var TempHorizonWeek: Record "PVR Plan Semanal" temporary; ComponentNo: Code[20]; Year: Integer; WeekNo: Integer; Qty: Decimal)
    begin
        if not TempComponentWeek.Get(ComponentNo, Year, WeekNo) then begin
            TempHorizonWeek.FindSet();
            repeat
                TempComponentWeek.Init();
                TempComponentWeek."Item No." := ComponentNo;
                TempComponentWeek.Year := TempHorizonWeek.Year;
                TempComponentWeek."Week No." := TempHorizonWeek."Week No.";
                TempComponentWeek."Week Start Date" := TempHorizonWeek."Week Start Date";
                TempComponentWeek.Insert();
            until TempHorizonWeek.Next() = 0;
            TempComponentWeek.Get(ComponentNo, Year, WeekNo);
        end;
        TempComponentWeek.Forecast += Qty;
        TempComponentWeek.Modify();
    end;

    /// <summary>
    /// Borra la previsión de componentes desde la semana en curso y la vuelve a
    /// escribir: una entrada por componente y semana, en el lunes, en unidad base.
    /// </summary>
    local procedure ReplaceForecastEntries(ForecastName: Code[10]; var TempHorizonWeek: Record "PVR Plan Semanal" temporary; var TempComponentWeek: Record "PVR Plan Semanal" temporary)
    var
        ProductionForecastEntry: Record "Production Forecast Entry";
        LastForecastEntry: Record "Production Forecast Entry";
        Item: Record Item;
        NextEntryNo: Integer;
    begin
        TempHorizonWeek.FindFirst();
        ProductionForecastEntry.SetRange("Production Forecast Name", ForecastName);
        ProductionForecastEntry.SetFilter("Forecast Date", '>=%1', TempHorizonWeek."Week Start Date");
        ProductionForecastEntry.DeleteAll(true);

        NextEntryNo := LastForecastEntry.GetLastEntryNo();

        TempComponentWeek.Reset();
        if not TempComponentWeek.FindSet() then
            exit;
        Item.SetLoadFields("Base Unit of Measure");
        repeat
            if TempComponentWeek."Item No." <> Item."No." then
                Item.Get(TempComponentWeek."Item No.");
            NextEntryNo += 1;
            ProductionForecastEntry.Init();
            ProductionForecastEntry."Entry No." := NextEntryNo;
            ProductionForecastEntry."Production Forecast Name" := ForecastName;
            ProductionForecastEntry.Validate("Item No.", TempComponentWeek."Item No.");
            ProductionForecastEntry.Validate("Forecast Date", TempComponentWeek."Week Start Date");
            ProductionForecastEntry.Validate("Component Forecast", true);
            // Sin unidad, BC tomaría la unidad de venta: la cantidad va en la base.
            ProductionForecastEntry.Validate("Unit of Measure Code", Item."Base Unit of Measure");
            ProductionForecastEntry.Validate("Forecast Quantity (Base)", Round(TempComponentWeek.Forecast, 0.00001));
            ProductionForecastEntry.Insert(true);
        until TempComponentWeek.Next() = 0;
    end;
}
