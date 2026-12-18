namespace AntonioNadal.Planificador;

/// <summary>
/// Decide en qué línea y día se fabrica cada producto pendiente del MPS: elige el hueco más
/// conveniente de su línea sin cambiar cantidades. Solo calcula; lo llama Gestión secuenciación.
/// </summary>
codeunit 52003 "PLN Secuenciador"
{
    var
        FormatChangeMin: Decimal;
        CleaningMin: Decimal;
        MinimumMinutes: Decimal;

    /// <summary>
    /// Toma de la configuración los minutos de cambio de formato, de limpieza y el
    /// mínimo por fabricación.
    /// </summary>
    procedure SetSetup(SequencingSetup: Record "PLN Config. MPS")
    begin
        FormatChangeMin := SequencingSetup."Sec. Min. Cambio Formato";
        CleaningMin := SequencingSetup."Sec. Min. Limpieza";
        MinimumMinutes := SequencingSetup."Sec. Min. Minimos Fabricacion";
    end;

    procedure Sequence(var TempGroup: Record "PLN Linea Secuenciacion" temporary; var TempSlot: Record "PLN Hueco Secuenciacion" temporary; SequencingSetup: Record "PLN Config. MPS")
    begin
        SetSetup(SequencingSetup);

        TempGroup.Reset();
        if TempGroup.FindSet() then
            repeat
                TempGroup."Prioridad" := CalculateScore(TempGroup, SequencingSetup);
                TempGroup."Orden Prioridad" := -TempGroup."Prioridad";
                TempGroup.Modify();
            until TempGroup.Next() = 0;

        TempGroup.SetCurrentKey("Orden Prioridad", "No. Mov.");
        if TempGroup.FindSet() then
            repeat
                AssignGroup(TempGroup, TempSlot, SequencingSetup);
                TempGroup.Modify();
            until TempGroup.Next() = 0;
        TempGroup.Reset();
    end;

    local procedure CalculateScore(TempGroup: Record "PLN Linea Secuenciacion" temporary; SequencingSetup: Record "PLN Config. MPS") Score: Decimal
    begin
        if TempGroup."Falta Pedido" then
            Score += SequencingSetup."Sec. Peso Falta Pedido";
        if TempGroup."Deficit Semana" then
            Score += SequencingSetup."Sec. Peso Deficit Semana";
        if TempGroup."No. Propuestas" > 1 then
            Score += (TempGroup."No. Propuestas" - 1) * SequencingSetup."Sec. Peso Agregar Producto";
        // Normalizado por las unidades de referencia para que el peso sea comparable.
        Score += TempGroup."Cantidad" / SequencingSetup."Sec. Botellas Lote Grande" * SequencingSetup."Sec. Peso Lote Grande";
    end;

    local procedure AssignGroup(var TempGroup: Record "PLN Linea Secuenciacion" temporary; var TempSlot: Record "PLN Hueco Secuenciacion" temporary; SequencingSetup: Record "PLN Config. MPS")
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
        if TempGroup."Linea Formato" = '' then begin
            TempGroup."Estado" := TempGroup."Estado"::"No Compatible Line";
            exit;
        end;
        if TempGroup."Botellas Hora" <= 0 then begin
            TempGroup."Estado" := TempGroup."Estado"::"No Speed";
            exit;
        end;
        MinutesNeeded := GetMinutesNeeded(TempGroup."Cantidad", TempGroup."Botellas Hora");
        Found := false;
        BestCost := 0;

        TempSlot.Reset();
        TempSlot.SetRange("Linea", TempGroup."Linea Formato");
        if TempSlot.FindSet() then
            repeat
                GetBlockCost(TempSlot, TempGroup, NeedsSplit, ExtraMin);
                if (not NeedsSplit or SequencingSetup."Sec. Permitir Partir Bloque") and
                   (TempSlot."Capacidad Min." - TempSlot."Ocupado Min." >= MinutesNeeded + ExtraMin)
                then begin
                    Cost := GetSlotCost(TempSlot, TempGroup, SequencingSetup, NeedsSplit, ExtraMin);
                    if (not Found) or (Cost < BestCost) then begin
                        Found := true;
                        BestCost := Cost;
                        BestSlotNo := TempSlot."No. Hueco";
                        BestExtraMin := ExtraMin;
                        BestSplit := NeedsSplit;
                    end;
                end;
            until TempSlot.Next() = 0;
        TempSlot.Reset();

        if not Found then begin
            TempGroup."Estado" := TempGroup."Estado"::"No Capacity";
            exit;
        end;

        TempSlot.Get(BestSlotNo);
        TempSlot."Ocupado Min." += MinutesNeeded + BestExtraMin;
        if TempSlot."Formato Bloque" = '' then begin
            TempSlot."Formato Bloque" := TempGroup."Cod. Formato";
            TempSlot."Granel Bloque" := TempGroup."Granel";
        end;
        TempSlot."No. Fabricaciones" += 1;
        TempSlot.Modify();

        TempGroup."Estado" := TempGroup."Estado"::Placed;
        TempGroup."Linea" := TempSlot."Linea";
        TempGroup."Dia" := TempSlot."Dia";
        TempGroup."Orden Dia" := TempSlot."No. Fabricaciones";
        TempGroup."Minutos" := MinutesNeeded;
        TempGroup."Desplazada" := WeeksBetween(TempGroup."Semana Propuesta", TempSlot."Lunes Semana") > 0;
        TempGroup."Agregada" := TempGroup."No. Propuestas" > 1;
        TempGroup."Bloque Partido" := BestSplit;
    end;

    /// <summary>
    /// Partir bloque es meter un formato distinto del que ya tiene el día en la
    /// línea: cuesta un cambio de formato y, si el granel cambia o falta, una
    /// limpieza. El cambio entre días no cuesta: queda fuera de jornada.
    /// </summary>
    local procedure GetBlockCost(TempSlot: Record "PLN Hueco Secuenciacion" temporary; TempGroup: Record "PLN Linea Secuenciacion" temporary; var NeedsSplit: Boolean; var ExtraMin: Decimal)
    begin
        ExtraMin := 0;
        NeedsSplit := (TempSlot."Formato Bloque" <> '') and (TempSlot."Formato Bloque" <> TempGroup."Cod. Formato");
        if not NeedsSplit then
            exit;
        ExtraMin := FormatChangeMin;
        if (TempSlot."Granel Bloque" = '') or (TempGroup."Granel" = '') or (TempSlot."Granel Bloque" <> TempGroup."Granel") then
            ExtraMin += CleaningMin;
    end;

    local procedure GetSlotCost(TempSlot: Record "PLN Hueco Secuenciacion" temporary; TempGroup: Record "PLN Linea Secuenciacion" temporary; SequencingSetup: Record "PLN Config. MPS"; NeedsSplit: Boolean; ExtraMin: Decimal) Cost: Decimal
    var
        WeekShift: Integer;
    begin
        WeekShift := WeeksBetween(TempGroup."Semana Propuesta", TempSlot."Lunes Semana");
        if WeekShift > 0 then
            Cost += WeekShift * SequencingSetup."Sec. Peso Desplazar Semana";
        if (TempSlot."Granel Bloque" <> '') and (TempSlot."Granel Bloque" = TempGroup."Granel") then
            Cost -= SequencingSetup."Sec. Peso Agrupar Granel";
        Cost += (TempSlot."Ocupado Min." + ExtraMin) / TempSlot."Capacidad Min." * SequencingSetup."Sec. Peso Equilibrio Lineas";
        if NeedsSplit then begin
            // Penalización alta pero finita; las fabricaciones sin falta de pedido
            // pagan más, para que partan bloque las urgentes. Anula el premio de granel.
            Cost += SequencingSetup."Sec. Penaliz. Partir Bloque" + ExtraMin / SequencingSetup."Sec. Min. por Punto Partir";
            if not TempGroup."Falta Pedido" then
                Cost += SequencingSetup."Sec. Penaliz. Partir No Urg.";
            Cost += SequencingSetup."Sec. Peso Agrupar Granel";
        end;
    end;

    /// <summary>
    /// Minutos de línea para fabricar la cantidad, redondeados hacia arriba y
    /// con el mínimo de la configuración.
    /// </summary>
    procedure GetMinutesNeeded(Qty: Decimal; BottlesPerHour: Decimal): Integer
    var
        Minutes: Integer;
    begin
        Minutes := Round(Qty / BottlesPerHour * 60, 1, '>');
        if Minutes < MinimumMinutes then
            exit(Round(MinimumMinutes, 1, '>'));
        exit(Minutes);
    end;

    local procedure WeeksBetween(FromWeekStart: Date; ToWeekStart: Date): Integer
    begin
        exit((ToWeekStart - FromWeekStart) div 7);
    end;
}
