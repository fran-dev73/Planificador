namespace ProyectoVictor.MPS;

/// <summary>
/// Cálculo puro de la propuesta semanal del MPS para UN producto.
/// No lee ni escribe en la base de datos: recibe las semanas del horizonte en
/// una tabla temporal (previsión, temporada, FI y cancelación ya resueltas) y
/// rellena la propuesta, la fabricación efectiva y el stock proyectado.
/// Réplica de calcularPropuestaProducto (propuesta-calculator.js).
/// Políticas, por orden: se compra, stock fijo, bajo pedido (Capa 5) y Capa 4.
/// </summary>
codeunit 52000 "PVR Calc. Necesidad Produccion"
{
    procedure Calculate(var TempWeeklyPlan: Record "PVR Plan Semanal" temporary; FormatParameters: Record "PVR Formato"; InitialStock: Decimal; MinimumLot: Decimal; MakeToOrder: Boolean; Purchased: Boolean; SalesShortage: Decimal; HasFixedStock: Boolean; FixedStockMinimum: Decimal; FixedStockQty: Decimal)
    var
        TempForecastWeek: Record "PVR Plan Semanal" temporary;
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
                    if (not TempWeeklyPlan."Proposal Cancelled") and (Stock < FixedStockMinimum) then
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
                    if TempWeeklyPlan."Proposal Cancelled" or (TempWeeklyPlan.WeekKey() < LastCancellingWeek) then
                        AutoQty := 0
                    else
                        AutoQty := CalculateCoverageQty(TempWeeklyPlan, TempForecastWeek, FormatParameters, Stock, MinimumLot);
            end;

            TempWeeklyPlan.Purchased := Purchased;
            TempWeeklyPlan."Fixed Stock" := HasFixedStock and not Purchased;
            TempWeeklyPlan."Make-to-Order" := MakeToOrder and not HasFixedStock;
            TempWeeklyPlan."Minimum Lot" := MinimumLot;
            TempWeeklyPlan."Proposed Qty." := AutoQty;
            if TempWeeklyPlan."Has Imputed Production" then
                TempWeeklyPlan."Effective Qty." := TempWeeklyPlan."Imputed Qty."
            else
                TempWeeklyPlan."Effective Qty." := AutoQty;
            TempWeeklyPlan."Projected Start Stock" := Stock;
            TempWeeklyPlan.Modify();

            Stock := Stock + TempWeeklyPlan."Effective Qty." - TempWeeklyPlan.Forecast;
            IsFirstWeek := false;
        until TempWeeklyPlan.Next() = 0;
    end;

    /// <summary>
    /// Capa 4: si la previsión de las semanas de seguridad supera el stock,
    /// se propone cubrir las semanas de cobertura, como mínimo el lote mínimo.
    /// </summary>
    local procedure CalculateCoverageQty(TempWeek: Record "PVR Plan Semanal" temporary; var TempForecastWeek: Record "PVR Plan Semanal" temporary; FormatParameters: Record "PVR Formato"; Stock: Decimal; MinimumLot: Decimal): Decimal
    var
        SafetyForecast: Decimal;
        CoverageForecast: Decimal;
        Deficit: Decimal;
    begin
        if TempWeek.Season = TempWeek.Season::High then begin
            SafetyForecast := SumForecast(TempForecastWeek, TempWeek, FormatParameters."Safety Weeks High");
            CoverageForecast := SumForecast(TempForecastWeek, TempWeek, FormatParameters."Coverage Weeks High");
        end else begin
            SafetyForecast := SumForecast(TempForecastWeek, TempWeek, FormatParameters."Safety Weeks Low");
            CoverageForecast := SumForecast(TempForecastWeek, TempWeek, FormatParameters."Coverage Weeks Low");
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
    local procedure SumForecast(var TempForecastWeek: Record "PVR Plan Semanal" temporary; FromWeek: Record "PVR Plan Semanal" temporary; WeekCount: Decimal) Total: Decimal
    var
        WeeksSummed: Integer;
    begin
        if WeekCount <= 0 then
            exit(0);
        TempForecastWeek.Get(FromWeek."Item No.", FromWeek.Year, FromWeek."Week No.");
        repeat
            Total += TempForecastWeek.Forecast;
            WeeksSummed += 1;
        until (WeeksSummed >= WeekCount) or (TempForecastWeek.Next() = 0);
    end;

    /// <summary>
    /// La última semana con una FI que cancela las propuestas anteriores. Las
    /// semanas anteriores a ella quedan sin propuesta automática. 0 si no hay.
    /// </summary>
    local procedure GetLastCancellingWeek(var TempForecastWeek: Record "PVR Plan Semanal" temporary): Integer
    begin
        TempForecastWeek.SetRange("Has Imputed Production", true);
        TempForecastWeek.SetRange("Imputed Cancels Previous", true);
        if TempForecastWeek.FindLast() then begin
            TempForecastWeek.Reset();
            exit(TempForecastWeek.WeekKey());
        end;
        TempForecastWeek.Reset();
        exit(0);
    end;
}
