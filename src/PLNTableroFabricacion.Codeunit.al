namespace AntonioNadal.Planificador;

using Microsoft.Assembly.Document;
using Microsoft.Foundation.UOM;
using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;

/// <summary>
/// Datos y acciones del tablero de fabricación: carga las tarjetas de la semana con su semáforo de
/// material y, al mover una a otro día, cambia el pedido de ensamblado, recalcula el MPS y devuelve
/// los avisos.
/// </summary>
codeunit 52013 "PLN Tablero Fabricacion"
{
    var
        MPSSetup: Record "PLN Config. MPS";
        TempCola: Record "PLN Tarjeta Fabricacion" temporary;
        TempColaMaterial: Record "PLN Material Fabricacion" temporary;
        GestionSecuenciacion: Codeunit "PLN Gestion Secuenciacion";
        Secuenciador: Codeunit "PLN Secuenciador";
        SetupLeido: Boolean;
        ColaCalculada: Boolean;
        AsmTok: Label 'ASM', Locked = true;
        SecTok: Label 'SEC', Locked = true;
        MpsTok: Label 'MPS', Locked = true;
        LineaNoCompatibleErr: Label 'El producto %1 es del formato %2, que se fabrica en la línea %3. Solo se puede mover dentro de esa línea.', Comment = '%1 = producto, %2 = formato, %3 = línea';
        SinFormatoErr: Label 'El producto %1 no tiene formato con línea y no se puede colocar en el tablero.', Comment = '%1 = producto';
        TarjetaNoEncontradaErr: Label 'La fabricación ya no existe. Actualice el tablero.';
        CapacidadAvisoTxt: Label 'La línea %1 el %2 pasa de su capacidad: %3 de %4 minutos.', Comment = '%1 = línea, %2 = día, %3 = minutos ocupados, %4 = minutos útiles';
        DiaNoLaborableAvisoTxt: Label 'El %1 no es laborable en la línea %2.', Comment = '%1 = día, %2 = línea';
        CambioFormatoAvisoTxt: Label 'La línea %1 el %2 tiene %3 formatos: hay cambios de formato.', Comment = '%1 = línea, %2 = día, %3 = número de formatos';
        LimpiezaAvisoTxt: Label 'La línea %1 el %2 tiene %3 graneles: hay limpiezas.', Comment = '%1 = línea, %2 = día, %3 = número de graneles';
        DiaPasadoAvisoTxt: Label '%1 queda en un día pasado (%2).', Comment = '%1 = producto, %2 = día';
        TardeAvisoTxt: Label '%1 se fabrica después de la semana en que el MPS lo necesita (%2).', Comment = '%1 = producto, %2 = lunes de la semana';
        SemanaEtiquetaLbl: Label '%1-S%2', Comment = '%1 = año, %2 = semana ISO';
        FaltaMaterialAvisoTxt: Label 'Falta material para %1 el %2.', Comment = '%1 = producto, %2 = día';
        DetalleTituloLbl: Label '%1 · %2 uds · %3 · se pueden fabricar %4 a fecha y %5 con recepciones', Comment = '%1 = producto, %2 = cantidad, %3 = fecha, %4 = fabricable a fecha, %5 = fabricable con recepciones';

    local procedure GetSetup()
    begin
        if SetupLeido then
            exit;
        MPSSetup.GetSetup();
        Secuenciador.SetSetup(MPSSetup);
        SetupLeido := true;
    end;

    #region Tarjetas

    /// <summary>
    /// Carga las fabricaciones de la semana que empieza en WeekStart.
    /// </summary>
    procedure LoadCards(WeekStart: Date; var TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary)
    var
        AssemblyHeader: Record "Assembly Header";
        SequencingLine: Record "PLN Linea Secuenciacion";
        WeeklyPlan: Record "PLN Plan Semanal";
        ConPropuesta: List of [Code[20]];
    begin
        GetSetup();
        TempTarjeta.Reset();
        TempTarjeta.DeleteAll();

        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetRange("Due Date", WeekStart, WeekStart + 6);
        if AssemblyHeader.FindSet() then
            repeat
                AddAssemblyCard(AssemblyHeader, TempTarjeta);
            until AssemblyHeader.Next() = 0;

        SequencingLine.SetRange("Id. Usuario", UserId());
        if SequencingLine.FindSet() then
            repeat
                if not ConPropuesta.Contains(SequencingLine."No. Producto") then
                    ConPropuesta.Add(SequencingLine."No. Producto");
                if SequencingLine."Estado" = SequencingLine."Estado"::Placed then begin
                    if (SequencingLine."Dia" >= WeekStart) and (SequencingLine."Dia" <= WeekStart + 6) then
                        AddProposalCard(SequencingLine, TempTarjeta);
                end else
                    if (SequencingLine."Semana Propuesta" >= WeekStart) and (SequencingLine."Semana Propuesta" <= WeekStart + 6) then
                        AddProposalCard(SequencingLine, TempTarjeta);
            until SequencingLine.Next() = 0;

        WeeklyPlan.SetCurrentKey("Lunes Semana");
        WeeklyPlan.SetRange("Lunes Semana", WeekStart);
        WeeklyPlan.SetRange("Propuesta Cancelada", false);
        WeeklyPlan.SetFilter("Fab. Propuesta", '>0');
        WeeklyPlan.SetLoadFields("No. Producto", "Lunes Semana", "Fab. Propuesta", "Fab. Imputada");
        if WeeklyPlan.FindSet() then
            repeat
                if (WeeklyPlan."Fab. Propuesta" > WeeklyPlan."Fab. Imputada") and not ConPropuesta.Contains(WeeklyPlan."No. Producto") then
                    AddNeedCard(WeeklyPlan, TempTarjeta);
            until WeeklyPlan.Next() = 0;
        TempTarjeta.Reset();
    end;

    local procedure AddAssemblyCard(AssemblyHeader: Record "Assembly Header"; var TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary)
    var
        BottlesPerHour: Decimal;
    begin
        if not InitCard(TempTarjeta, AsmTok + '|' + AssemblyHeader."No.", AssemblyHeader."Item No.", BottlesPerHour) then
            exit;
        TempTarjeta.Tipo := TempTarjeta.Tipo::AssemblyOrder;
        TempTarjeta.Origen := AssemblyHeader."PLN Origen";
        TempTarjeta."No. Documento" := AssemblyHeader."No.";
        TempTarjeta.Cantidad := AssemblyHeader."Remaining Quantity (Base)";
        if AssemblyHeader."Linea Fabricacion" <> '' then
            TempTarjeta.Linea := AssemblyHeader."Linea Fabricacion";
        if AssemblyHeader."PLN Con Dia" then
            TempTarjeta.Dia := AssemblyHeader."Due Date";
        TempTarjeta."Orden Dia" := AssemblyHeader."PLN Orden Dia";
        TempTarjeta."Semana Necesidad" := WeekStartOf(AssemblyHeader."Due Date");
        if BottlesPerHour > 0 then
            TempTarjeta.Minutos := Round(TempTarjeta.Cantidad / BottlesPerHour * 60, 1, '>');
        EnsureCola();
        if TempCola.Get(TempTarjeta.Clave) then begin
            TempTarjeta.Material := TempCola.Material;
            TempTarjeta."Fabricable A Fecha" := TempCola."Fabricable A Fecha";
            TempTarjeta."Fabricable Con Recep." := TempCola."Fabricable Con Recep.";
            TempTarjeta."Componente Bloquea" := TempCola."Componente Bloquea";
        end;
        TempTarjeta.Insert();
    end;

    local procedure AddProposalCard(SequencingLine: Record "PLN Linea Secuenciacion"; var TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary)
    var
        TempMaterial: Record "PLN Material Fabricacion" temporary;
        BottlesPerHour: Decimal;
    begin
        if not InitCard(TempTarjeta, SecTok + '|' + Format(SequencingLine."No. Mov."), SequencingLine."No. Producto", BottlesPerHour) then
            exit;
        TempTarjeta.Tipo := TempTarjeta.Tipo::Proposal;
        TempTarjeta.Origen := TempTarjeta.Origen::Planner;
        TempTarjeta."No. Mov. Origen" := SequencingLine."No. Mov.";
        TempTarjeta.Cantidad := SequencingLine."Cantidad";
        if SequencingLine."Estado" = SequencingLine."Estado"::Placed then begin
            TempTarjeta.Dia := SequencingLine."Dia";
            TempTarjeta."Orden Dia" := SequencingLine."Orden Dia";
        end;
        TempTarjeta."Semana Necesidad" := SequencingLine."Semana Propuesta";
        if BottlesPerHour > 0 then
            TempTarjeta.Minutos := Secuenciador.GetMinutesNeeded(TempTarjeta.Cantidad, BottlesPerHour);
        CheckItemProduction(TempTarjeta, TempMaterial);
        TempTarjeta.Insert();
    end;

    local procedure AddNeedCard(WeeklyPlan: Record "PLN Plan Semanal"; var TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary)
    var
        TempMaterial: Record "PLN Material Fabricacion" temporary;
        BottlesPerHour: Decimal;
    begin
        if not InitCard(TempTarjeta, MpsTok + '|' + WeeklyPlan."No. Producto" + '|' + Format(WeeklyPlan."Lunes Semana", 0, 9), WeeklyPlan."No. Producto", BottlesPerHour) then
            exit;
        TempTarjeta.Tipo := TempTarjeta.Tipo::Need;
        TempTarjeta.Origen := TempTarjeta.Origen::Planner;
        TempTarjeta.Cantidad := WeeklyPlan."Fab. Propuesta" - WeeklyPlan."Fab. Imputada";
        TempTarjeta."Semana Necesidad" := WeeklyPlan."Lunes Semana";
        if BottlesPerHour > 0 then
            TempTarjeta.Minutos := Secuenciador.GetMinutesNeeded(TempTarjeta.Cantidad, BottlesPerHour);
        CheckItemProduction(TempTarjeta, TempMaterial);
        TempTarjeta.Insert();
    end;

    local procedure InitCard(var TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary; CardKey: Text; ItemNo: Code[20]; var BottlesPerHour: Decimal): Boolean
    var
        Item: Record Item;
        FormatCode: Code[20];
        LineNo: Code[20];
        BulkItemNo: Code[20];
    begin
        if not GestionSecuenciacion.GetItemLineData(MPSSetup, ItemNo, FormatCode, LineNo, BottlesPerHour, BulkItemNo) then
            exit(false);
        if LineNo = '' then
            exit(false);
        TempTarjeta.Init();
        TempTarjeta.Clave := CopyStr(CardKey, 1, MaxStrLen(TempTarjeta.Clave));
        TempTarjeta."No. Producto" := ItemNo;
        Item.SetLoadFields(Description);
        if Item.Get(ItemNo) then
            TempTarjeta.Descripcion := Item.Description;
        TempTarjeta."Cod. Formato" := FormatCode;
        TempTarjeta.Linea := LineNo;
        TempTarjeta.Granel := BulkItemNo;
        exit(true);
    end;

    local procedure DateOrWeek(TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary): Date
    begin
        if TempTarjeta.Dia <> 0D then
            exit(TempTarjeta.Dia);
        exit(TempTarjeta."Semana Necesidad");
    end;

    local procedure WeekStartOf(AnyDate: Date): Date
    begin
        exit(AnyDate - Date2DWY(AnyDate, 1) + 1);
    end;

    #endregion

    #region Tablero en JSON

    /// <summary>
    /// Datos del tablero de la semana para el control visual: líneas, días con su
    /// capacidad, fabricaciones y avisos por celda.
    /// </summary>
    procedure BuildBoard(WeekStart: Date) Board: JsonObject
    var
        TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary;
        Lines: List of [Code[20]];
        LineNo: Code[20];
        LinesArray: JsonArray;
        DaysArray: JsonArray;
        CardsArray: JsonArray;
        WarningsArray: JsonArray;
        LineObject: JsonObject;
        DayObject: JsonObject;
        Warning: Text;
        Day: Date;
    begin
        GetSetup();
        WeekStart := WeekStartOf(WeekStart);
        LoadCards(WeekStart, TempTarjeta);
        GestionSecuenciacion.GetBottlingLines(Lines);
        foreach LineNo in Lines do begin
            Clear(LineObject);
            LineObject.Add('code', LineNo);
            LineObject.Add('name', LineNo);
            LinesArray.Add(LineObject);
        end;
        for Day := WeekStart to WeekStart + 6 do begin
            Clear(DayObject);
            DayObject.Add('date', Format(Day, 0, 9));
            DayObject.Add('label', Format(Day, 0, '<Weekday Text,3> <Day,2>/<Month,2>'));
            DayObject.Add('capacity', GestionSecuenciacion.GetUsefulCapacityMin(MPSSetup, Day));
            DayObject.Add('past', Day <= WorkDate());
            DaysArray.Add(DayObject);
        end;
        TempTarjeta.SetCurrentKey(Linea, Dia, Tipo, "Orden Dia");
        if TempTarjeta.FindSet() then
            repeat
                CardsArray.Add(CardToJson(TempTarjeta));
            until TempTarjeta.Next() = 0;
        foreach LineNo in Lines do
            for Day := WeekStart to WeekStart + 6 do
                foreach Warning in CellWarnings(TempTarjeta, LineNo, Day) do
                    WarningsArray.Add(CellWarningJson(LineNo, Day, Warning));

        Board.Add('weekStart', Format(WeekStart, 0, 9));
        Board.Add('weekLabel', StrSubstNo(SemanaEtiquetaLbl, Date2DWY(WeekStart, 3), Date2DWY(WeekStart, 2)));
        Board.Add('lines', LinesArray);
        Board.Add('days', DaysArray);
        Board.Add('cards', CardsArray);
        Board.Add('cellWarnings', WarningsArray);
    end;

    local procedure CardToJson(TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary) Card: JsonObject
    begin
        Card.Add('key', TempTarjeta.Clave);
        case TempTarjeta.Tipo of
            TempTarjeta.Tipo::AssemblyOrder:
                Card.Add('kind', 'order');
            TempTarjeta.Tipo::Proposal:
                Card.Add('kind', 'proposal');
            TempTarjeta.Tipo::Need:
                Card.Add('kind', 'need');
        end;
        if TempTarjeta.Origen = TempTarjeta.Origen::Manual then
            Card.Add('origin', 'manual')
        else
            Card.Add('origin', 'planner');
        Card.Add('doc', TempTarjeta."No. Documento");
        Card.Add('item', TempTarjeta."No. Producto");
        Card.Add('description', TempTarjeta.Descripcion);
        Card.Add('qty', TempTarjeta.Cantidad);
        Card.Add('minutes', TempTarjeta.Minutos);
        Card.Add('line', TempTarjeta.Linea);
        if TempTarjeta.Dia = 0D then
            Card.Add('day', '')
        else
            Card.Add('day', Format(TempTarjeta.Dia, 0, 9));
        Card.Add('format', TempTarjeta."Cod. Formato");
        Card.Add('bulk', TempTarjeta.Granel);
        case TempTarjeta.Material of
            TempTarjeta.Material::Available:
                Card.Add('material', 'ok');
            TempTarjeta.Material::Incoming:
                Card.Add('material', 'incoming');
            TempTarjeta.Material::ToElaborate:
                Card.Add('material', 'elaborate');
            TempTarjeta.Material::Short:
                Card.Add('material', 'short');
            else
                Card.Add('material', 'none');
        end;
        Card.Add('canAtDate', TempTarjeta."Fabricable A Fecha");
        Card.Add('canWithReceipts', TempTarjeta."Fabricable Con Recep.");
        Card.Add('late', (TempTarjeta.Dia <> 0D) and (WeekStartOf(TempTarjeta.Dia) > TempTarjeta."Semana Necesidad") and (TempTarjeta.Tipo <> TempTarjeta.Tipo::AssemblyOrder));
    end;

    local procedure CellWarningJson(LineNo: Code[20]; Day: Date; Warning: Text) WarningObject: JsonObject
    begin
        WarningObject.Add('line', LineNo);
        WarningObject.Add('day', Format(Day, 0, 9));
        WarningObject.Add('text', Warning);
    end;

    /// <summary>
    /// Avisos de una celda línea × día: capacidad superada, día no laborable con
    /// fabricaciones, y cambios de formato o de granel dentro del día.
    /// </summary>
    local procedure CellWarnings(var TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary; LineNo: Code[20]; Day: Date) Warnings: List of [Text]
    var
        Formats: List of [Code[20]];
        Bulks: List of [Code[20]];
        UsedMin: Integer;
        CapacityMin: Integer;
    begin
        TempTarjeta.Reset();
        TempTarjeta.SetRange(Linea, LineNo);
        TempTarjeta.SetRange(Dia, Day);
        if not TempTarjeta.FindSet() then begin
            TempTarjeta.Reset();
            exit;
        end;
        repeat
            UsedMin += TempTarjeta.Minutos;
            if not Formats.Contains(TempTarjeta."Cod. Formato") then
                Formats.Add(TempTarjeta."Cod. Formato");
            if not Bulks.Contains(TempTarjeta.Granel) then
                Bulks.Add(TempTarjeta.Granel);
        until TempTarjeta.Next() = 0;
        TempTarjeta.Reset();
        CapacityMin := GestionSecuenciacion.GetUsefulCapacityMin(MPSSetup, Day);
        if CapacityMin <= 0 then
            Warnings.Add(StrSubstNo(DiaNoLaborableAvisoTxt, Day, LineNo))
        else
            if UsedMin > CapacityMin then
                Warnings.Add(StrSubstNo(CapacidadAvisoTxt, LineNo, Day, UsedMin, CapacityMin));
        if Formats.Count() > 1 then
            Warnings.Add(StrSubstNo(CambioFormatoAvisoTxt, LineNo, Day, Formats.Count()));
        if Bulks.Count() > 1 then
            Warnings.Add(StrSubstNo(LimpiezaAvisoTxt, LineNo, Day, Bulks.Count()));
    end;

    #endregion

    #region Mover

    /// <summary>
    /// Mueve una fabricación a una línea y día, en la posición Index de la celda.
    /// Solo dentro de la línea de su formato. Un pedido de ensamblado cambia de
    /// fecha (y el MPS del producto se recalcula); una propuesta cambia de día;
    /// una necesidad del MPS se convierte en pedido de ensamblado del planificador.
    /// Devuelve los avisos de la fabricación y de la celda de destino.
    /// </summary>
    procedure MoveCard(CardKey: Text; LineNo: Code[20]; Day: Date; Index: Integer) Warnings: List of [Text]
    var
        TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary;
        SequencingLine: Record "PLN Linea Secuenciacion";
        Partes: List of [Text];
        NewDocNo: Code[20];
        AvisosGranel: List of [Text];
        ResultKey: Text;
        NoMov: Integer;
        OrderCount: Integer;
    begin
        GetSetup();
        if not FindCard(CardKey, TempTarjeta) then
            Error(TarjetaNoEncontradaErr);
        if TempTarjeta.Linea <> LineNo then
            Error(LineaNoCompatibleErr, TempTarjeta."No. Producto", TempTarjeta."Cod. Formato", TempTarjeta.Linea);
        if Index < 0 then
            Index := 0;
        OrderCount := CountOrdersInCell(LineNo, Day, TempTarjeta."No. Documento");
        Partes := CardKey.Split('|');
        ResultKey := CardKey;
        case TempTarjeta.Tipo of
            TempTarjeta.Tipo::AssemblyOrder:
                begin
                    AvisosGranel := GranelSinUsar(TempTarjeta."No. Documento", Day);
                    MoveAssemblyOrder(TempTarjeta."No. Documento", LineNo, Day, Index);
                end;
            TempTarjeta.Tipo::Proposal:
                begin
                    Evaluate(NoMov, Partes.Get(2));
                    SequencingLine.Get(NoMov);
                    SequencingLine."Linea" := LineNo;
                    SequencingLine."Dia" := Day;
                    SequencingLine."Estado" := SequencingLine."Estado"::Placed;
                    SequencingLine."Minutos" := TempTarjeta.Minutos;
                    SequencingLine.Modify();
                    ReorderProposals(LineNo, Day, NoMov, Index - OrderCount);
                end;
            TempTarjeta.Tipo::Need:
                begin
                    NewDocNo := GestionSecuenciacion.CreatePlannerAssemblyOrder(TempTarjeta."No. Producto", TempTarjeta.Cantidad, Day, LineNo, 0);
                    MoveAssemblyOrder(NewDocNo, LineNo, Day, Index);
                    ResultKey := AsmTok + '|' + NewDocNo;
                end;
        end;
        ColaCalculada := false;
        Warnings := MoveWarnings(TempTarjeta, ResultKey, LineNo, Day);
        Warnings.AddRange(AvisosGranel);
    end;

    /// <summary>
    /// Avisos de granel elaborado que queda sin usar si el embotellado cambia de fecha de vencimiento.
    /// </summary>
    local procedure GranelSinUsar(DocNo: Code[20]; NewDueDate: Date) Avisos: List of [Text]
    var
        AssemblyHeader: Record "Assembly Header";
        ElaboracionGranel: Codeunit "PLN Elaboracion Granel";
    begin
        AssemblyHeader.SetLoadFields("Due Date");
        AssemblyHeader.Get(AssemblyHeader."Document Type"::Order, DocNo);
        if AssemblyHeader."Due Date" <> NewDueDate then
            Avisos := ElaboracionGranel.AvisosGranelSinUsar(DocNo, AssemblyHeader."Due Date");
    end;

    local procedure MoveWarnings(TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary; ResultKey: Text; LineNo: Code[20]; Day: Date) Warnings: List of [Text]
    var
        TempCelda: Record "PLN Tarjeta Fabricacion" temporary;
        Warning: Text;
    begin
        if Day <= WorkDate() then
            Warnings.Add(StrSubstNo(DiaPasadoAvisoTxt, TempTarjeta."No. Producto", Day));
        if (TempTarjeta.Tipo <> TempTarjeta.Tipo::AssemblyOrder) and (WeekStartOf(Day) > TempTarjeta."Semana Necesidad") then
            Warnings.Add(StrSubstNo(TardeAvisoTxt, TempTarjeta."No. Producto", TempTarjeta."Semana Necesidad"));
        LoadCards(WeekStartOf(Day), TempCelda);
        if TempCelda.Get(CopyStr(ResultKey, 1, MaxStrLen(TempCelda.Clave))) then
            if TempCelda.Material in [TempCelda.Material::ToElaborate, TempCelda.Material::Short] then
                Warnings.Add(StrSubstNo(FaltaMaterialAvisoTxt, TempTarjeta."No. Producto", Day));
        foreach Warning in CellWarnings(TempCelda, LineNo, Day) do
            Warnings.Add(Warning);
    end;

    local procedure FindCard(CardKey: Text; var TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary): Boolean
    var
        AssemblyHeader: Record "Assembly Header";
        SequencingLine: Record "PLN Linea Secuenciacion";
        WeeklyPlan: Record "PLN Plan Semanal";
        Partes: List of [Text];
        NoMov: Integer;
        WeekStart: Date;
        DocNo: Code[20];
        ItemNo: Code[20];
    begin
        Partes := CardKey.Split('|');
        case Partes.Get(1) of
            AsmTok:
                begin
                    DocNo := CopyStr(Partes.Get(2), 1, MaxStrLen(DocNo));
                    if not AssemblyHeader.Get(AssemblyHeader."Document Type"::Order, DocNo) then
                        exit(false);
                    AddAssemblyCard(AssemblyHeader, TempTarjeta);
                end;
            SecTok:
                begin
                    Evaluate(NoMov, Partes.Get(2));
                    if not SequencingLine.Get(NoMov) then
                        exit(false);
                    AddProposalCard(SequencingLine, TempTarjeta);
                end;
            MpsTok:
                begin
                    ItemNo := CopyStr(Partes.Get(2), 1, MaxStrLen(ItemNo));
                    Evaluate(WeekStart, Partes.Get(3), 9);
                    WeeklyPlan.SetRange("No. Producto", ItemNo);
                    WeeklyPlan.SetRange("Lunes Semana", WeekStart);
                    if not WeeklyPlan.FindFirst() then
                        exit(false);
                    if WeeklyPlan."Fab. Propuesta" <= WeeklyPlan."Fab. Imputada" then
                        exit(false);
                    AddNeedCard(WeeklyPlan, TempTarjeta);
                end;
        end;
        if not TempTarjeta.Get(CopyStr(CardKey, 1, MaxStrLen(TempTarjeta.Clave))) then
            Error(SinFormatoErr, Partes.Get(2));
        exit(true);
    end;

    local procedure CountOrdersInCell(LineNo: Code[20]; Day: Date; ExcludeDocNo: Code[20]): Integer
    var
        AssemblyHeader: Record "Assembly Header";
    begin
        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetRange("Linea Fabricacion", LineNo);
        AssemblyHeader.SetRange("Due Date", Day);
        AssemblyHeader.SetRange("PLN Con Dia", true);
        AssemblyHeader.SetFilter("No.", '<>%1', ExcludeDocNo);
        exit(AssemblyHeader.Count());
    end;

    /// <summary>
    /// Pone el pedido en la línea y día, en la posición Index, y renumera el orden
    /// de los pedidos de la celda.
    /// </summary>
    local procedure MoveAssemblyOrder(DocNo: Code[20]; LineNo: Code[20]; Day: Date; Index: Integer)
    var
        AssemblyHeader: Record "Assembly Header";
        MovedHeader: Record "Assembly Header";
        CellOrders: List of [Code[20]];
        OrderNo: Code[20];
        Position: Integer;
    begin
        AssemblyHeader.SetCurrentKey("Linea Fabricacion", "PLN Orden Dia");
        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetRange("Linea Fabricacion", LineNo);
        AssemblyHeader.SetRange("Due Date", Day);
        AssemblyHeader.SetRange("PLN Con Dia", true);
        AssemblyHeader.SetFilter("No.", '<>%1', DocNo);
        AssemblyHeader.SetLoadFields("No.");
        if AssemblyHeader.FindSet() then
            repeat
                CellOrders.Add(AssemblyHeader."No.");
            until AssemblyHeader.Next() = 0;
        if Index >= CellOrders.Count() then
            CellOrders.Add(DocNo)
        else
            CellOrders.Insert(Index + 1, DocNo);

        MovedHeader.Get(MovedHeader."Document Type"::Order, DocNo);
        if MovedHeader."Due Date" <> Day then
            MovedHeader.Validate("Due Date", Day);
        MovedHeader."Linea Fabricacion" := CopyStr(LineNo, 1, MaxStrLen(MovedHeader."Linea Fabricacion"));
        MovedHeader."PLN Con Dia" := true;
        MovedHeader."PLN Orden Dia" := CellOrders.IndexOf(DocNo);
        MovedHeader.Modify(true);

        foreach OrderNo in CellOrders do begin
            Position += 1;
            if OrderNo <> DocNo then begin
                MovedHeader.Get(MovedHeader."Document Type"::Order, OrderNo);
                if MovedHeader."PLN Orden Dia" <> Position then begin
                    MovedHeader."PLN Orden Dia" := Position;
                    MovedHeader.Modify();
                end;
            end;
        end;
    end;

    local procedure ReorderProposals(LineNo: Code[20]; Day: Date; NoMov: Integer; Index: Integer)
    var
        SequencingLine: Record "PLN Linea Secuenciacion";
        CellLines: List of [Integer];
        LineMov: Integer;
        Position: Integer;
    begin
        SequencingLine.SetCurrentKey("Id. Usuario", "Dia", "Linea", "Orden Dia");
        SequencingLine.SetRange("Id. Usuario", UserId());
        SequencingLine.SetRange("Dia", Day);
        SequencingLine.SetRange("Linea", LineNo);
        SequencingLine.SetRange("Estado", SequencingLine."Estado"::Placed);
        SequencingLine.SetFilter("No. Mov.", '<>%1', NoMov);
        if SequencingLine.FindSet() then
            repeat
                CellLines.Add(SequencingLine."No. Mov.");
            until SequencingLine.Next() = 0;
        if Index < 0 then
            Index := 0;
        if Index >= CellLines.Count() then
            CellLines.Add(NoMov)
        else
            CellLines.Insert(Index + 1, NoMov);
        foreach LineMov in CellLines do begin
            Position += 1;
            SequencingLine.Get(LineMov);
            if SequencingLine."Orden Dia" <> Position then begin
                SequencingLine."Orden Dia" := Position;
                SequencingLine.Modify();
            end;
        end;
    end;

    #endregion

    #region Abrir

    /// <summary>
    /// Abre el documento de la fabricación: el pedido de ensamblado, la propuesta
    /// de secuenciación o el plan semanal del producto.
    /// </summary>
    procedure OpenCard(CardKey: Text)
    var
        TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary;
        AssemblyHeader: Record "Assembly Header";
        WeeklyPlan: Record "PLN Plan Semanal";
    begin
        GetSetup();
        if not FindCard(CardKey, TempTarjeta) then
            Error(TarjetaNoEncontradaErr);
        case TempTarjeta.Tipo of
            TempTarjeta.Tipo::AssemblyOrder:
                begin
                    AssemblyHeader.Get(AssemblyHeader."Document Type"::Order, TempTarjeta."No. Documento");
                    Page.Run(Page::"Assembly Order", AssemblyHeader);
                end;
            TempTarjeta.Tipo::Proposal:
                Page.Run(Page::"PLN Propuesta Secuenciacion");
            TempTarjeta.Tipo::Need:
                begin
                    WeeklyPlan.SetRange("No. Producto", TempTarjeta."No. Producto");
                    Page.Run(Page::"PLN Plan Semanal", WeeklyPlan);
                end;
        end;
    end;

    /// <summary>
    /// Abre el detalle de material de la fabricación.
    /// </summary>
    procedure OpenMaterial(CardKey: Text)
    var
        TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary;
        TempMaterial: Record "PLN Material Fabricacion" temporary;
    begin
        GetSetup();
        if not FindCard(CardKey, TempTarjeta) then
            Error(TarjetaNoEncontradaErr);
        if TempTarjeta.Tipo = TempTarjeta.Tipo::AssemblyOrder then begin
            TempColaMaterial.SetRange("No. Documento", TempTarjeta."No. Documento");
            ShowDetail(TempColaMaterial, TempTarjeta);
            TempColaMaterial.Reset();
        end else begin
            CheckItemProduction(TempTarjeta, TempMaterial);
            ShowDetail(TempMaterial, TempTarjeta);
        end;
    end;

    #endregion

    #region Semáforo de material

    /// <summary>
    /// Semáforo de material de los pedidos de ensamblado abiertos de elaboración y embotellado
    /// (réplica simplificada de Node, disponibilidad-lm.js). Recorre la cola de consumo: por día,
    /// las elaboraciones antes que los embotellados y luego por orden del día. Cada pedido se lleva
    /// el stock que le dejan los anteriores; lo que falta lo tapan las compras que llegan antes del
    /// día y no están vencidas. El granel no se compra: lo aportan las elaboraciones de ese día o
    /// anteriores y, si no llega, falta elaborar.
    /// </summary>
    procedure CalcularColaMaterial(var TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary; var TempMaterial: Record "PLN Material Fabricacion" temporary)
    var
        AssemblyHeader: Record "Assembly Header";
        AssemblyLine: Record "Assembly Line";
        Stock: Dictionary of [Code[20], Decimal];
        StockReal: Dictionary of [Code[20], Decimal];
        ComprasUsadas: Dictionary of [Code[20], Decimal];
        Graneles: List of [Code[20]];
        AFecha: Decimal;
        Compras: Decimal;
        DeCompras: Decimal;
        Necesario: Decimal;
        EstadoLinea: Enum "PLN Estado Material";
    begin
        GetSetup();
        TempTarjeta.Reset();
        TempTarjeta.DeleteAll();
        TempMaterial.Reset();
        TempMaterial.DeleteAll();
        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetFilter("Tipo documento", '%1|%2', AssemblyHeader."Tipo documento"::Elaboracion, AssemblyHeader."Tipo documento"::Embotellado);
        AssemblyHeader.SetFilter("Remaining Quantity (Base)", '>0');
        AssemblyHeader.SetLoadFields("No.", "Item No.", Description, "Due Date", "Remaining Quantity (Base)", "Tipo documento", "PLN Orden Dia", "PLN Origen", "Linea Fabricacion");
        if AssemblyHeader.FindSet() then
            repeat
                if not AssemblyHeader.PLNEsEmbotelladoVencido() then begin
                    TempTarjeta.Init();
                    TempTarjeta.Clave := CopyStr(AsmTok + '|' + AssemblyHeader."No.", 1, MaxStrLen(TempTarjeta.Clave));
                    TempTarjeta.Tipo := TempTarjeta.Tipo::AssemblyOrder;
                    TempTarjeta.Origen := AssemblyHeader."PLN Origen";
                    TempTarjeta."No. Documento" := AssemblyHeader."No.";
                    TempTarjeta."No. Producto" := AssemblyHeader."Item No.";
                    TempTarjeta.Descripcion := AssemblyHeader.Description;
                    TempTarjeta.Cantidad := AssemblyHeader."Remaining Quantity (Base)";
                    TempTarjeta.Dia := AssemblyHeader."Due Date";
                    TempTarjeta."Orden Dia" := AssemblyHeader."PLN Orden Dia";
                    TempTarjeta.Linea := AssemblyHeader."Linea Fabricacion";
                    TempTarjeta.Embotellado := AssemblyHeader."Tipo documento" = AssemblyHeader."Tipo documento"::Embotellado;
                    TempTarjeta.Insert();
                end;
            until AssemblyHeader.Next() = 0;

        AssemblyLine.SetRange("Document Type", AssemblyLine."Document Type"::Order);
        AssemblyLine.SetRange(Type, AssemblyLine.Type::Item);
        AssemblyLine.SetFilter("Remaining Quantity (Base)", '>0');
        AssemblyLine.SetLoadFields("No.", Description, "Remaining Quantity (Base)");
        TempTarjeta.SetCurrentKey(Dia, Embotellado, "Orden Dia");
        if TempTarjeta.FindSet() then
            repeat
                AssemblyLine.SetRange("Document No.", TempTarjeta."No. Documento");
                if AssemblyLine.FindSet() then
                    repeat
                        Necesario := AssemblyLine."Remaining Quantity (Base)";
                        AFecha := LeerStock(AssemblyLine."No.", Stock, StockReal, Graneles);
                        if not ComprasUsadas.ContainsKey(AssemblyLine."No.") then
                            ComprasUsadas.Add(AssemblyLine."No.", 0);
                        if Graneles.Contains(AssemblyLine."No.") then
                            Compras := 0
                        else
                            Compras := ComprasAntesDe(AssemblyLine."No.", TempTarjeta.Dia) - ComprasUsadas.Get(AssemblyLine."No.");
                        if Compras < 0 then
                            Compras := 0;
                        case true of
                            AFecha >= Necesario:
                                EstadoLinea := EstadoLinea::Available;
                            Graneles.Contains(AssemblyLine."No."):
                                EstadoLinea := EstadoLinea::ToElaborate;
                            AFecha + Compras >= Necesario:
                                EstadoLinea := EstadoLinea::Incoming;
                            else
                                EstadoLinea := EstadoLinea::Short;
                        end;
                        AddLine(TempMaterial, TempTarjeta, AssemblyLine."No.", AssemblyLine.Description, Necesario, StockReal.Get(AssemblyLine."No."), AFecha, AFecha + Compras, EstadoLinea);
                        // Consumo: primero el stock y lo que falte, de las compras a tiempo.
                        DeCompras := Necesario - AFecha;
                        if DeCompras > Compras then
                            DeCompras := Compras;
                        if DeCompras > 0 then
                            ComprasUsadas.Set(AssemblyLine."No.", ComprasUsadas.Get(AssemblyLine."No.") + DeCompras);
                        if AFecha > Necesario then
                            Stock.Set(AssemblyLine."No.", AFecha - Necesario)
                        else
                            Stock.Set(AssemblyLine."No.", 0);
                    until AssemblyLine.Next() = 0;
                ResumenMaterial(TempTarjeta, TempMaterial);
                TempTarjeta.Modify();
                // La elaboración aporta su granel a los embotellados que vienen detrás.
                if not TempTarjeta.Embotellado then
                    Stock.Set(TempTarjeta."No. Producto", LeerStock(TempTarjeta."No. Producto", Stock, StockReal, Graneles) + TempTarjeta.Cantidad);
            until TempTarjeta.Next() = 0;
        TempTarjeta.Reset();
        TempMaterial.Reset();
    end;

    local procedure EnsureCola()
    begin
        if ColaCalculada then
            exit;
        CalcularColaMaterial(TempCola, TempColaMaterial);
        ColaCalculada := true;
    end;

    /// <summary>
    /// Stock que queda del componente en la cola. La primera vez lee su inventario en el almacén
    /// MRP (que también es su stock real) y si es granel.
    /// </summary>
    local procedure LeerStock(ItemNo: Code[20]; var Stock: Dictionary of [Code[20], Decimal]; var StockReal: Dictionary of [Code[20], Decimal]; var Graneles: List of [Code[20]]): Decimal
    var
        Item: Record Item;
    begin
        if Stock.ContainsKey(ItemNo) then
            exit(Stock.Get(ItemNo));
        Item.SetLoadFields("Clase de articulo");
        if Item.Get(ItemNo) then begin
            Item.SetRange("Location Filter", MPSSetup."Almacen MRP");
            Item.CalcFields(Inventory);
            if Item."Clase de articulo" = Item."Clase de articulo"::Granel then
                Graneles.Add(ItemNo);
        end;
        Stock.Add(ItemNo, Item.Inventory);
        StockReal.Add(ItemNo, Item.Inventory);
        exit(Item.Inventory);
    end;

    /// <summary>
    /// Compras pendientes que llegan antes del día (lo del mismo día ya no sirve) y no están vencidas.
    /// </summary>
    local procedure ComprasAntesDe(ItemNo: Code[20]; Day: Date): Decimal
    var
        Item: Record Item;
    begin
        if Day - 1 < WorkDate() then
            exit(0);
        Item.SetLoadFields("No.");
        if not Item.Get(ItemNo) then
            exit(0);
        Item.SetRange("Date Filter", WorkDate(), Day - 1);
        Item.SetRange("Location Filter", MPSSetup."Almacen MRP");
        Item.CalcFields("Qty. on Purch. Order");
        exit(Item."Qty. on Purch. Order");
    end;

    /// <summary>
    /// Material de una fabricación que aún no es pedido (propuesta o necesidad del MPS), fuera de la
    /// cola: sus componentes por la L.M. de ensamblado contra el disponible proyectado a su fecha.
    /// </summary>
    local procedure CheckItemProduction(var TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary; var TempMaterial: Record "PLN Material Fabricacion" temporary)
    var
        BOMComponent: Record "BOM Component";
        Item: Record Item;
        UnitOfMeasureManagement: Codeunit "Unit of Measure Management";
        Necesario: Decimal;
        Disponible: Decimal;
    begin
        TempMaterial.Reset();
        TempMaterial.DeleteAll();
        BOMComponent.SetRange("Parent Item No.", TempTarjeta."No. Producto");
        BOMComponent.SetRange(Type, BOMComponent.Type::Item);
        BOMComponent.SetLoadFields("No.", Description, "Quantity per", "Unit of Measure Code");
        if BOMComponent.FindSet() then
            repeat
                Item.Get(BOMComponent."No.");
                Necesario := TempTarjeta.Cantidad * BOMComponent."Quantity per" * UnitOfMeasureManagement.GetQtyPerUnitOfMeasure(Item, BOMComponent."Unit of Measure Code");
                Disponible := ProjectedAvailable(BOMComponent."No.", DateOrWeek(TempTarjeta));
                if Disponible >= Necesario then
                    AddLine(TempMaterial, TempTarjeta, BOMComponent."No.", BOMComponent.Description, Necesario, Disponible, Disponible, Disponible, "PLN Estado Material"::Available)
                else
                    AddLine(TempMaterial, TempTarjeta, BOMComponent."No.", BOMComponent.Description, Necesario, Disponible, Disponible, Disponible, "PLN Estado Material"::Short);
            until BOMComponent.Next() = 0;
        ResumenMaterial(TempTarjeta, TempMaterial);
    end;

    /// <summary>
    /// Disponible proyectado de un producto a una fecha en el almacén MRP.
    /// </summary>
    local procedure ProjectedAvailable(ItemNo: Code[20]; AtDate: Date): Decimal
    var
        Item: Record Item;
    begin
        GetSetup();
        if not Item.Get(ItemNo) then
            exit(0);
        Item.SetRange("Date Filter", 0D, AtDate);
        Item.SetRange("Location Filter", MPSSetup."Almacen MRP");
        Item.CalcFields(Inventory, "Qty. on Purch. Order", "Qty. on Assembly Order", "Scheduled Receipt (Qty.)",
            "Trans. Ord. Receipt (Qty.)", "Qty. on Sales Return", "Qty. on Sales Order", "Qty. on Asm. Component",
            "Qty. on Component Lines", "Trans. Ord. Shipment (Qty.)", "Qty. on Purch. Return", "Qty. on Job Order");
        exit(Item.Inventory + Item."Qty. on Purch. Order" + Item."Qty. on Assembly Order" + Item."Scheduled Receipt (Qty.)" +
            Item."Trans. Ord. Receipt (Qty.)" + Item."Qty. on Sales Return" -
            Item."Qty. on Sales Order" - Item."Qty. on Asm. Component" - Item."Qty. on Component Lines" -
            Item."Trans. Ord. Shipment (Qty.)" - Item."Qty. on Purch. Return" - Item."Qty. on Job Order");
    end;

    local procedure AddLine(var TempMaterial: Record "PLN Material Fabricacion" temporary; TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary; ComponentNo: Code[20]; ComponentDescription: Text[100]; Necesario: Decimal; StockReal: Decimal; AFecha: Decimal; ConRecepciones: Decimal; NewEstado: Enum "PLN Estado Material")
    begin
        TempMaterial.Init();
        TempMaterial."No. Linea" := TempMaterial.Count() + 1;
        TempMaterial."No. Documento" := TempTarjeta."No. Documento";
        TempMaterial."No. Componente" := ComponentNo;
        TempMaterial.Descripcion := ComponentDescription;
        TempMaterial."Fecha Necesidad" := DateOrWeek(TempTarjeta);
        TempMaterial.Necesario := Necesario;
        TempMaterial."Stock Real" := StockReal;
        TempMaterial."A Fecha" := AFecha;
        TempMaterial."Con Recepciones" := ConRecepciones;
        TempMaterial.Estado := NewEstado;
        if ConRecepciones < Necesario then
            TempMaterial.Falta := Necesario - ConRecepciones;
        if TempMaterial.Falta > Necesario then
            TempMaterial.Falta := Necesario;
        TempMaterial.Insert();
    end;

    /// <summary>
    /// Resume en la fabricación sus líneas de material: el peor estado, su componente y cuánto se
    /// puede fabricar a fecha y con recepciones (el componente más escaso manda).
    /// </summary>
    local procedure ResumenMaterial(var TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary; var TempMaterial: Record "PLN Material Fabricacion" temporary)
    var
        PorUnidad: Decimal;
    begin
        TempTarjeta.Material := TempTarjeta.Material::NoBOM;
        TempTarjeta."Componente Bloquea" := '';
        TempTarjeta."Fabricable A Fecha" := TempTarjeta.Cantidad;
        TempTarjeta."Fabricable Con Recep." := TempTarjeta.Cantidad;
        TempMaterial.SetRange("No. Documento", TempTarjeta."No. Documento");
        if TempMaterial.FindSet() then
            repeat
                if TempMaterial.Estado.AsInteger() > TempTarjeta.Material.AsInteger() then begin
                    TempTarjeta.Material := TempMaterial.Estado;
                    TempTarjeta."Componente Bloquea" := TempMaterial."No. Componente";
                end;
                if (TempMaterial.Necesario > 0) and (TempTarjeta.Cantidad > 0) then begin
                    PorUnidad := TempMaterial.Necesario / TempTarjeta.Cantidad;
                    TempTarjeta."Fabricable A Fecha" := MinFabricable(TempTarjeta."Fabricable A Fecha", TempMaterial."A Fecha", PorUnidad);
                    TempTarjeta."Fabricable Con Recep." := MinFabricable(TempTarjeta."Fabricable Con Recep.", TempMaterial."Con Recepciones", PorUnidad);
                end;
            until TempMaterial.Next() = 0;
        TempMaterial.SetRange("No. Documento");
    end;

    local procedure MinFabricable(Actual: Decimal; Disponible: Decimal; PorUnidad: Decimal): Decimal
    begin
        if Disponible <= 0 then
            exit(0);
        if Round(Disponible / PorUnidad, 1, '<') < Actual then
            exit(Round(Disponible / PorUnidad, 1, '<'));
        exit(Actual);
    end;

    /// <summary>
    /// Abre el detalle de material de una fabricación.
    /// </summary>
    procedure ShowDetail(var TempMaterial: Record "PLN Material Fabricacion" temporary; TempTarjeta: Record "PLN Tarjeta Fabricacion" temporary)
    var
        MaterialPage: Page "PLN Material Fabricacion";
    begin
        MaterialPage.SetData(TempMaterial, StrSubstNo(DetalleTituloLbl, TempTarjeta."No. Producto", TempTarjeta.Cantidad, DateOrWeek(TempTarjeta),
            TempTarjeta."Fabricable A Fecha", TempTarjeta."Fabricable Con Recep."));
        MaterialPage.RunModal();
    end;

    #endregion
}
