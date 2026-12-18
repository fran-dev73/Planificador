namespace ProyectoVictor.MPS;

/// <summary>
/// Motor de secuenciación, puro: coloca cada grupo (las propuestas pendientes
/// de un producto) en el hueco línea × día de menor coste, sin cambiar
/// cantidades. Réplica de secuenciar (modules/planning/secuenciador.js).
/// Los grupos se colocan de mayor a menor prioridad; en empate, por orden de
/// entrada. En empate de coste gana el primer hueco (semana, día, línea).
/// </summary>
codeunit 52003 "PVR Secuenciador"
{
    var
        FormatChangeMin: Decimal;
        CleaningMin: Decimal;

    procedure Sequence(var TempGroup: Record "PVR Linea Secuenciacion" temporary; var TempSlot: Record "PVR Hueco Secuenciacion" temporary; SequencingSetup: Record "PVR Config. MPS")
    begin
        FormatChangeMin := SequencingSetup."Seq. Format Change Min.";
        if FormatChangeMin = 0 then
            FormatChangeMin := 120;
        CleaningMin := SequencingSetup."Seq. Cleaning Min.";
        if CleaningMin = 0 then
            CleaningMin := 30;

        TempGroup.Reset();
        if TempGroup.FindSet() then
            repeat
                TempGroup.Score := CalculateScore(TempGroup, SequencingSetup);
                TempGroup."Sort Score" := -TempGroup.Score;
                TempGroup.Modify();
            until TempGroup.Next() = 0;

        TempGroup.SetCurrentKey("Sort Score", "Entry No.");
        if TempGroup.FindSet() then
            repeat
                AssignGroup(TempGroup, TempSlot, SequencingSetup);
                TempGroup.Modify();
            until TempGroup.Next() = 0;
        TempGroup.Reset();
    end;

    local procedure CalculateScore(TempGroup: Record "PVR Linea Secuenciacion" temporary; SequencingSetup: Record "PVR Config. MPS") Score: Decimal
    begin
        if TempGroup."Sales Shortage" then
            Score += SequencingSetup."Seq. Weight Sales Shortage";
        if TempGroup."Week Deficit" then
            Score += SequencingSetup."Seq. Weight Week Deficit";
        if TempGroup."Proposal Count" > 1 then
            Score += (TempGroup."Proposal Count" - 1) * SequencingSetup."Seq. Weight Aggregate";
        // Normalizado por 10.000 unidades para que el peso sea comparable.
        Score += TempGroup.Quantity / 10000 * SequencingSetup."Seq. Weight Large Lot";
    end;

    local procedure AssignGroup(var TempGroup: Record "PVR Linea Secuenciacion" temporary; var TempSlot: Record "PVR Hueco Secuenciacion" temporary; SequencingSetup: Record "PVR Config. MPS")
    var
        BestSlotNo: Integer;
        BestCost: Decimal;
        BestExtraMin: Decimal;
        BestSplit: Boolean;
        Cost: Decimal;
        ExtraMin: Decimal;
        NeedsSplit: Boolean;
        MinutesNeeded: Integer;
        Found: Boolean;
    begin
        if TempGroup."Compatible Line No." = '' then begin
            TempGroup.Status := TempGroup.Status::"No Compatible Line";
            exit;
        end;
        if TempGroup."Bottles per Hour" <= 0 then begin
            TempGroup.Status := TempGroup.Status::"No Speed";
            exit;
        end;
        MinutesNeeded := GetMinutesNeeded(TempGroup.Quantity, TempGroup."Bottles per Hour");
        Found := false;
        BestCost := 0;

        TempSlot.Reset();
        TempSlot.SetRange("Line No.", TempGroup."Compatible Line No.");
        if TempSlot.FindSet() then
            repeat
                GetBlockCost(TempSlot, TempGroup, NeedsSplit, ExtraMin);
                if (not NeedsSplit or SequencingSetup."Seq. Allow Block Split") and
                   (TempSlot."Capacity Min." - TempSlot."Used Min." >= MinutesNeeded + ExtraMin)
                then begin
                    Cost := GetSlotCost(TempSlot, TempGroup, SequencingSetup, NeedsSplit, ExtraMin);
                    if (not Found) or (Cost < BestCost) then begin
                        Found := true;
                        BestCost := Cost;
                        BestSlotNo := TempSlot."Slot No.";
                        BestExtraMin := ExtraMin;
                        BestSplit := NeedsSplit;
                    end;
                end;
            until TempSlot.Next() = 0;
        TempSlot.Reset();

        if not Found then begin
            TempGroup.Status := TempGroup.Status::"No Capacity";
            exit;
        end;

        TempSlot.Get(BestSlotNo);
        TempSlot."Used Min." += MinutesNeeded + BestExtraMin;
        if TempSlot."Format Code" = '' then begin
            TempSlot."Format Code" := TempGroup."Format Code";
            TempSlot."Bulk Item No." := TempGroup."Bulk Item No.";
        end;
        TempSlot."Item Count" += 1;
        TempSlot.Modify();

        TempGroup.Status := TempGroup.Status::Placed;
        TempGroup."Line No." := TempSlot."Line No.";
        TempGroup."Assigned Date" := TempSlot."Slot Date";
        TempGroup.Sequence := TempSlot."Item Count";
        TempGroup.Minutes := MinutesNeeded;
        TempGroup.Displaced := WeeksBetween(TempGroup."Origin Week Start Date", TempSlot."Week Start Date") > 0;
        TempGroup.Aggregated := TempGroup."Proposal Count" > 1;
        TempGroup."Block Split" := BestSplit;
    end;

    /// <summary>
    /// Partir bloque es meter un formato distinto del que ya tiene el día en la
    /// línea: cuesta un cambio de formato y, si el granel cambia o falta, una
    /// limpieza. El cambio entre días no cuesta: queda fuera de jornada.
    /// </summary>
    local procedure GetBlockCost(TempSlot: Record "PVR Hueco Secuenciacion" temporary; TempGroup: Record "PVR Linea Secuenciacion" temporary; var NeedsSplit: Boolean; var ExtraMin: Decimal)
    begin
        ExtraMin := 0;
        NeedsSplit := (TempSlot."Format Code" <> '') and (TempSlot."Format Code" <> TempGroup."Format Code");
        if not NeedsSplit then
            exit;
        ExtraMin := FormatChangeMin;
        if (TempSlot."Bulk Item No." = '') or (TempGroup."Bulk Item No." = '') or (TempSlot."Bulk Item No." <> TempGroup."Bulk Item No.") then
            ExtraMin += CleaningMin;
    end;

    local procedure GetSlotCost(TempSlot: Record "PVR Hueco Secuenciacion" temporary; TempGroup: Record "PVR Linea Secuenciacion" temporary; SequencingSetup: Record "PVR Config. MPS"; NeedsSplit: Boolean; ExtraMin: Decimal) Cost: Decimal
    var
        WeekShift: Integer;
    begin
        WeekShift := WeeksBetween(TempGroup."Origin Week Start Date", TempSlot."Week Start Date");
        if WeekShift > 0 then
            Cost += WeekShift * SequencingSetup."Seq. Weight Week Shift";
        if (TempSlot."Bulk Item No." <> '') and (TempSlot."Bulk Item No." = TempGroup."Bulk Item No.") then
            Cost -= SequencingSetup."Seq. Weight Same Bulk";
        Cost += (TempSlot."Used Min." + ExtraMin) / TempSlot."Capacity Min." * SequencingSetup."Seq. Weight Line Balance";
        if NeedsSplit then begin
            // Penalización alta pero finita; las fabricaciones sin falta de pedido
            // pagan más, para que partan bloque las urgentes. Anula el premio de granel.
            Cost += 50 + ExtraMin / 10;
            if not TempGroup."Sales Shortage" then
                Cost += 30;
            Cost += SequencingSetup."Seq. Weight Same Bulk";
        end;
    end;

    /// <summary>
    /// Minutos de línea para fabricar la cantidad, redondeados hacia arriba y
    /// con un mínimo de 30.
    /// </summary>
    procedure GetMinutesNeeded(Qty: Decimal; BottlesPerHour: Decimal): Integer
    var
        Minutes: Integer;
    begin
        Minutes := Round(Qty / BottlesPerHour * 60, 1, '>');
        if Minutes < 30 then
            exit(30);
        exit(Minutes);
    end;

    local procedure WeeksBetween(FromWeekStart: Date; ToWeekStart: Date): Integer
    begin
        exit((ToWeekStart - FromWeekStart) div 7);
    end;
}
