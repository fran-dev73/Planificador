namespace ProyectoVictor.MPS;

using Microsoft.Assembly.Document;
using Microsoft.Foundation.Calendar;
using Microsoft.Foundation.Company;
using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using Microsoft.Projects.Resources.Resource;

/// <summary>
/// Secuenciación: prepara la ventana, los huecos línea × día con el calendario
/// de la empresa, las FI que ya ocupan línea y las propuestas pendientes de
/// cada producto; llama al motor y guarda la propuesta del usuario. Al aplicarla
/// crea un pedido de ensamblado (FI) por línea colocada y recalcula el MPS de
/// esos productos. Réplica de secuenciador-orchestrator.js.
/// </summary>
codeunit 52004 "PVR Gestion Secuenciacion"
{
    var
        CustomizedCalendarChange: Record "Customized Calendar Change";
        CalendarManagement: Codeunit "Calendar Management";
        BaseCalendarCode: Code[10];
        NothingToSequenceMsg: Label 'No hay propuestas pendientes de secuenciar.';
        ProposalGeneratedMsg: Label 'Propuesta generada: %1 fabricaciones colocadas y %2 sin colocar.', Comment = '%1 = colocadas, %2 = sin colocar';
        NothingToApplyErr: Label 'La propuesta no tiene fabricaciones colocadas.';
        AppliedMsg: Label 'Se han creado %1 pedidos de ensamblado.', Comment = '%1 = número de pedidos';

    procedure GenerateProposal()
    var
        MPSSetup: Record "PVR Config. MPS";
        TempGroup: Record "PVR Linea Secuenciacion" temporary;
        TempSlot: Record "PVR Hueco Secuenciacion" temporary;
        TempItemData: Record "PVR Linea Secuenciacion" temporary;
        Sequencer: Codeunit "PVR Secuenciador";
        FirstWeekStart: Date;
        LastWeekStart: Date;
        WindowFromWeekStart: Date;
        PreviousWeeks: Integer;
        TotalCount: Integer;
    begin
        MPSSetup.GetSetup();
        InitCalendar();
        if not FindFirstPendingWeek(GetWeekStart(WorkDate()), FirstWeekStart) then begin
            DeleteUserProposal();
            Message(NothingToSequenceMsg);
            exit;
        end;

        // La ventana cuenta desde la semana del siguiente laborable; si la primera
        // semana pendiente es anterior, el horizonte se alarga por el final.
        WindowFromWeekStart := GetWeekStart(GetNextWorkingDay(MPSSetup, WorkDate()));
        PreviousWeeks := (WindowFromWeekStart - FirstWeekStart) div 7;
        if PreviousWeeks < 0 then
            PreviousWeeks := 0;
        LastWeekStart := FirstWeekStart + (PreviousWeeks + MPSSetup."Seq. Window Weeks" - 1) * 7;

        LoadGroups(MPSSetup, FirstWeekStart, LastWeekStart, TempGroup, TempItemData);
        if TempGroup.IsEmpty() then begin
            DeleteUserProposal();
            Message(NothingToSequenceMsg);
            exit;
        end;
        // La propuesta empieza mañana: hoy y los días pasados no tienen hueco.
        BuildSlots(MPSSetup, FirstWeekStart, LastWeekStart, WorkDate() + 1, TempSlot);
        PreloadImputedProduction(MPSSetup, FirstWeekStart, LastWeekStart + 6, TempSlot, TempItemData);

        Sequencer.Sequence(TempGroup, TempSlot, MPSSetup);
        SaveUserProposal(TempGroup);

        TotalCount := TempGroup.Count();
        TempGroup.SetRange(Status, TempGroup.Status::Placed);
        Message(ProposalGeneratedMsg, TempGroup.Count(), TotalCount - TempGroup.Count());
    end;

    /// <summary>
    /// Crea un pedido de ensamblado por cada fabricación colocada de la
    /// propuesta del usuario, en su línea y día, al final de los que ya hay.
    /// Todo o nada. Después recalcula el MPS de los productos y borra la propuesta.
    /// </summary>
    procedure ApplyProposal()
    var
        SequencingLine: Record "PVR Linea Secuenciacion";
        MPSSetup: Record "PVR Config. MPS";
        MPSPlanMgt: Codeunit "PVR Gestion Plan MPS";
        MPSComponentForecast: Codeunit "PVR Prevision Componentes MPS";
        ItemsToRecalculate: List of [Code[20]];
        ItemNo: Code[20];
        OrderCount: Integer;
    begin
        SequencingLine.SetCurrentKey("User ID", "Assigned Date", "Line No.", Sequence);
        SequencingLine.SetRange("User ID", UserId());
        SequencingLine.SetRange(Status, SequencingLine.Status::Placed);
        if not SequencingLine.FindSet() then
            Error(NothingToApplyErr);
        repeat
            CreateAssemblyOrder(SequencingLine);
            OrderCount += 1;
            if not ItemsToRecalculate.Contains(SequencingLine."Item No.") then
                ItemsToRecalculate.Add(SequencingLine."Item No.");
        until SequencingLine.Next() = 0;

        foreach ItemNo in ItemsToRecalculate do
            MPSPlanMgt.RecalculateItem(ItemNo);
        // Las semanas que ahora tienen FI dejan de ir a la previsión de componentes:
        // sus componentes ya son demanda de los pedidos de ensamblado.
        MPSSetup.GetSetup();
        if MPSSetup."Component Forecast Name" <> '' then
            MPSComponentForecast.Generate();
        DeleteUserProposal();
        Message(AppliedMsg, OrderCount);
    end;

    local procedure CreateAssemblyOrder(SequencingLine: Record "PVR Linea Secuenciacion")
    var
        AssemblyHeader: Record "Assembly Header";
        NextSequence: Integer;
    begin
        NextSequence := GetNextCellSequence(SequencingLine."Line No.", SequencingLine."Assigned Date");
        AssemblyHeader.Init();
        AssemblyHeader."Document Type" := AssemblyHeader."Document Type"::Order;
        AssemblyHeader.Insert(true);
        AssemblyHeader.Validate("Item No.", SequencingLine."Item No.");
        AssemblyHeader.Validate("Starting Date", SequencingLine."Assigned Date");
        AssemblyHeader.Validate(Quantity, SequencingLine.Quantity);
        AssemblyHeader."PVR Line No." := SequencingLine."Line No.";
        AssemblyHeader."PVR Day Assigned" := true;
        AssemblyHeader."PVR Sequence" := NextSequence;
        AssemblyHeader.Modify(true);
    end;

    local procedure GetNextCellSequence(LineNo: Code[20]; CellDate: Date): Integer
    var
        AssemblyHeader: Record "Assembly Header";
    begin
        AssemblyHeader.SetCurrentKey("PVR Line No.", "PVR Sequence");
        AssemblyHeader.SetRange("PVR Line No.", LineNo);
        AssemblyHeader.SetRange("Starting Date", CellDate);
        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetLoadFields("PVR Sequence");
        if AssemblyHeader.FindLast() then
            exit(AssemblyHeader."PVR Sequence" + 1);
        exit(1);
    end;

    /// <summary>
    /// La primera semana, desde la semana en curso, con propuesta pendiente: más
    /// propuesta que imputada y sin cancelar.
    /// </summary>
    local procedure FindFirstPendingWeek(FromWeekStart: Date; var FirstWeekStart: Date): Boolean
    var
        WeeklyPlan: Record "PVR Plan Semanal";
    begin
        WeeklyPlan.SetCurrentKey("Week Start Date");
        WeeklyPlan.SetFilter("Week Start Date", '>=%1', FromWeekStart);
        WeeklyPlan.SetRange("Proposal Cancelled", false);
        WeeklyPlan.SetFilter("Proposed Qty.", '>0');
        WeeklyPlan.SetLoadFields("Week Start Date", "Proposed Qty.", "Imputed Qty.");
        if WeeklyPlan.FindSet() then
            repeat
                if WeeklyPlan."Proposed Qty." > WeeklyPlan."Imputed Qty." then begin
                    FirstWeekStart := WeeklyPlan."Week Start Date";
                    exit(true);
                end;
            until WeeklyPlan.Next() = 0;
        exit(false);
    end;

    /// <summary>
    /// Un grupo por producto con formato: la suma de lo pendiente de sus
    /// propuestas en la ventana, la semana más temprana y sus indicadores.
    /// </summary>
    local procedure LoadGroups(MPSSetup: Record "PVR Config. MPS"; FirstWeekStart: Date; LastWeekStart: Date; var TempGroup: Record "PVR Linea Secuenciacion" temporary; var TempItemData: Record "PVR Linea Secuenciacion" temporary)
    var
        WeeklyPlan: Record "PVR Plan Semanal";
        Item: Record Item;
        MPSPlanMgt: Codeunit "PVR Gestion Plan MPS";
        EntryNo: Integer;
    begin
        WeeklyPlan.SetRange("Week Start Date", FirstWeekStart, LastWeekStart);
        WeeklyPlan.SetRange("Proposal Cancelled", false);
        WeeklyPlan.SetFilter("Proposed Qty.", '>0');
        WeeklyPlan.SetLoadFields("Week Start Date", "Proposed Qty.", "Imputed Qty.", "Projected Start Stock");
        if not WeeklyPlan.FindSet() then
            exit;
        repeat
            if WeeklyPlan."Proposed Qty." > WeeklyPlan."Imputed Qty." then
                if GetItemData(MPSSetup, WeeklyPlan."Item No.", TempItemData) then begin
                    if TempGroup."Item No." <> WeeklyPlan."Item No." then begin
                        EntryNo += 1;
                        TempGroup := TempItemData;
                        TempGroup."Entry No." := EntryNo;
                        TempGroup."Origin Week Start Date" := WeeklyPlan."Week Start Date";
                        Item.Get(WeeklyPlan."Item No.");
                        TempGroup."Sales Shortage" := MPSPlanMgt.GetSalesShortage(Item."No.", MPSPlanMgt.GetInventory(MPSSetup, Item)) > 0;
                        TempGroup.Insert();
                    end;
                    TempGroup.Quantity += WeeklyPlan."Proposed Qty." - WeeklyPlan."Imputed Qty.";
                    TempGroup."Proposal Count" += 1;
                    if WeeklyPlan."Projected Start Stock" < 0 then
                        TempGroup."Week Deficit" := true;
                    TempGroup.Modify();
                end;
        until WeeklyPlan.Next() = 0;
    end;

    /// <summary>
    /// Formato, línea, velocidad y granel del producto, leídos una vez por
    /// producto. Falso si el producto no tiene formato.
    /// </summary>
    local procedure GetItemData(MPSSetup: Record "PVR Config. MPS"; ItemNo: Code[20]; var TempItemData: Record "PVR Linea Secuenciacion" temporary): Boolean
    var
        Item: Record Item;
        Format: Record "PVR Formato";
    begin
        TempItemData.Reset();
        TempItemData.SetRange("Item No.", ItemNo);
        if TempItemData.FindFirst() then
            exit(TempItemData."Format Code" <> '');

        TempItemData.Reset();
        TempItemData.Init();
        TempItemData."Entry No." := TempItemData.Count() + 1;
        TempItemData."Item No." := ItemNo;
        Item.SetLoadFields("PVR Format Code");
        if Item.Get(ItemNo) and (Item."PVR Format Code" <> '') then begin
            TempItemData."Format Code" := Item."PVR Format Code";
            Format.SetLoadFields("Line No.", "Bottles per Hour");
            if Format.Get(Item."PVR Format Code") then begin
                TempItemData."Compatible Line No." := Format."Line No.";
                TempItemData."Bottles per Hour" := Format."Bottles per Hour";
            end;
            TempItemData."Bulk Item No." := GetBulkItemNo(MPSSetup, ItemNo);
        end;
        TempItemData.Insert();
        exit(TempItemData."Format Code" <> '');
    end;

    /// <summary>
    /// El granel que embotella el producto: el primer componente de su L.M. de
    /// ensamblado con la categoría de granel de la configuración.
    /// </summary>
    local procedure GetBulkItemNo(MPSSetup: Record "PVR Config. MPS"; ItemNo: Code[20]): Code[20]
    var
        BOMComponent: Record "BOM Component";
        ComponentItem: Record Item;
    begin
        if MPSSetup."Bulk Item Category" = '' then
            exit('');
        BOMComponent.SetRange("Parent Item No.", ItemNo);
        BOMComponent.SetRange(Type, BOMComponent.Type::Item);
        BOMComponent.SetLoadFields("No.");
        ComponentItem.SetLoadFields("Item Category Code");
        if BOMComponent.FindSet() then
            repeat
                if ComponentItem.Get(BOMComponent."No.") then
                    if ComponentItem."Item Category Code" = MPSSetup."Bulk Item Category" then
                        exit(BOMComponent."No.");
            until BOMComponent.Next() = 0;
        exit('');
    end;

    /// <summary>
    /// Un hueco por día laborable y línea activa, en orden de semana, día y
    /// línea. Minutos útiles = jornada del día × % de capacidad útil.
    /// </summary>
    local procedure BuildSlots(MPSSetup: Record "PVR Config. MPS"; FirstWeekStart: Date; LastWeekStart: Date; FirstDay: Date; var TempSlot: Record "PVR Hueco Secuenciacion" temporary)
    var
        Resource: Record Resource;
        Lines: List of [Code[20]];
        LineNo: Code[20];
        SlotDate: Date;
        BufferPct: Decimal;
        UsefulMin: Integer;
        SlotNo: Integer;
    begin
        Resource.SetRange("PVR Production Line", true);
        Resource.SetRange(Blocked, false);
        Resource.SetLoadFields("No.");
        if Resource.FindSet() then
            repeat
                Lines.Add(Resource."No.");
            until Resource.Next() = 0;

        BufferPct := MPSSetup."Seq. Capacity Buffer %";
        if BufferPct = 0 then
            BufferPct := 90;

        for SlotDate := FirstWeekStart to LastWeekStart + 6 do
            if SlotDate >= FirstDay then begin
                UsefulMin := Round(GetDayCapacityMin(MPSSetup, SlotDate) * BufferPct / 100, 1, '<');
                if UsefulMin > 0 then
                    foreach LineNo in Lines do begin
                        SlotNo += 1;
                        TempSlot.Init();
                        TempSlot."Slot No." := SlotNo;
                        TempSlot."Slot Date" := SlotDate;
                        TempSlot."Line No." := LineNo;
                        TempSlot."Week Start Date" := GetWeekStart(SlotDate);
                        TempSlot."Capacity Min." := UsefulMin;
                        TempSlot.Insert();
                    end;
            end;
    end;

    /// <summary>
    /// Los pedidos de ensamblado abiertos con día y línea ocupan ya su hueco:
    /// sus minutos (sin el mínimo de 30) y, el primero del día, el formato y el
    /// granel del bloque. Los que solo tienen semana no ocupan ningún día.
    /// </summary>
    local procedure PreloadImputedProduction(MPSSetup: Record "PVR Config. MPS"; FromDate: Date; ToDate: Date; var TempSlot: Record "PVR Hueco Secuenciacion" temporary; var TempItemData: Record "PVR Linea Secuenciacion" temporary)
    var
        AssemblyHeader: Record "Assembly Header";
    begin
        AssemblyHeader.SetCurrentKey("PVR Line No.", "PVR Sequence");
        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetRange("PVR Day Assigned", true);
        AssemblyHeader.SetFilter("PVR Line No.", '<>%1', '');
        AssemblyHeader.SetRange("Starting Date", FromDate, ToDate);
        AssemblyHeader.SetLoadFields("Item No.", "Starting Date", "Quantity (Base)", "PVR Line No.");
        TempSlot.SetCurrentKey("Slot Date", "Line No.");
        if AssemblyHeader.FindSet() then
            repeat
                TempSlot.SetRange("Slot Date", AssemblyHeader."Starting Date");
                TempSlot.SetRange("Line No.", AssemblyHeader."PVR Line No.");
                if TempSlot.FindFirst() then begin
                    GetItemData(MPSSetup, AssemblyHeader."Item No.", TempItemData);
                    if TempItemData."Bottles per Hour" > 0 then
                        TempSlot."Used Min." += Round(AssemblyHeader."Quantity (Base)" / TempItemData."Bottles per Hour" * 60, 1, '>');
                    if (TempSlot."Format Code" = '') and (TempItemData."Format Code" <> '') then begin
                        TempSlot."Format Code" := TempItemData."Format Code";
                        TempSlot."Bulk Item No." := TempItemData."Bulk Item No.";
                    end;
                    TempSlot.Modify();
                end;
            until AssemblyHeader.Next() = 0;
        TempSlot.Reset();
    end;

    /// <summary>
    /// Minutos de jornada del día. Un día no laborable del calendario de la
    /// empresa (festivo, vacaciones) no tiene jornada. Un día con 0 minutos en
    /// la configuración solo trabaja si el calendario lo marca expresamente
    /// como laborable, y entonces toma la media de lunes a viernes.
    /// </summary>
    local procedure InitCalendar()
    var
        CompanyInformation: Record "Company Information";
    begin
        CompanyInformation.Get();
        BaseCalendarCode := CompanyInformation."Base Calendar Code";
        if BaseCalendarCode <> '' then
            CalendarManagement.SetSource(CompanyInformation, CustomizedCalendarChange);
    end;

    local procedure GetDayCapacityMin(MPSSetup: Record "PVR Config. MPS"; CheckDate: Date): Decimal
    var
        DayCapacity: Decimal;
    begin
        if BaseCalendarCode <> '' then
            if CalendarManagement.IsNonworkingDay(CheckDate, CustomizedCalendarChange) then
                exit(0);

        DayCapacity := GetWeekdayCapacityMin(MPSSetup, Date2DWY(CheckDate, 1));
        if DayCapacity > 0 then
            exit(DayCapacity);
        if IsExtraWorkingDay(CheckDate) then
            exit(Round((GetWeekdayCapacityMin(MPSSetup, 1) + GetWeekdayCapacityMin(MPSSetup, 2) + GetWeekdayCapacityMin(MPSSetup, 3) +
                        GetWeekdayCapacityMin(MPSSetup, 4) + GetWeekdayCapacityMin(MPSSetup, 5)) / 5, 1));
        exit(0);
    end;

    local procedure IsExtraWorkingDay(CheckDate: Date): Boolean
    var
        BaseCalendarChange: Record "Base Calendar Change";
    begin
        if BaseCalendarCode = '' then
            exit(false);
        BaseCalendarChange.SetRange("Base Calendar Code", BaseCalendarCode);
        BaseCalendarChange.SetRange("Recurring System", BaseCalendarChange."Recurring System"::" ");
        BaseCalendarChange.SetRange(Date, CheckDate);
        BaseCalendarChange.SetRange(Nonworking, false);
        exit(not BaseCalendarChange.IsEmpty());
    end;

    local procedure GetWeekdayCapacityMin(MPSSetup: Record "PVR Config. MPS"; DayOfWeek: Integer): Decimal
    begin
        case DayOfWeek of
            1:
                exit(MPSSetup."Seq. Capacity Day 1 Min.");
            2:
                exit(MPSSetup."Seq. Capacity Day 2 Min.");
            3:
                exit(MPSSetup."Seq. Capacity Day 3 Min.");
            4:
                exit(MPSSetup."Seq. Capacity Day 4 Min.");
            5:
                exit(MPSSetup."Seq. Capacity Day 5 Min.");
            6:
                exit(MPSSetup."Seq. Capacity Day 6 Min.");
            7:
                exit(MPSSetup."Seq. Capacity Day 7 Min.");
        end;
    end;

    local procedure GetNextWorkingDay(MPSSetup: Record "PVR Config. MPS"; FromDate: Date): Date
    var
        CheckDate: Date;
    begin
        for CheckDate := FromDate + 1 to FromDate + 31 do
            if GetDayCapacityMin(MPSSetup, CheckDate) > 0 then
                exit(CheckDate);
        exit(FromDate + 1);
    end;

    local procedure GetWeekStart(AnyDate: Date): Date
    begin
        exit(AnyDate - Date2DWY(AnyDate, 1) + 1);
    end;

    local procedure SaveUserProposal(var TempGroup: Record "PVR Linea Secuenciacion" temporary)
    var
        SequencingLine: Record "PVR Linea Secuenciacion";
    begin
        DeleteUserProposal();
        TempGroup.Reset();
        if TempGroup.FindSet() then
            repeat
                SequencingLine := TempGroup;
                SequencingLine."Entry No." := 0;
                SequencingLine."User ID" := CopyStr(UserId(), 1, MaxStrLen(SequencingLine."User ID"));
                SequencingLine.Insert();
            until TempGroup.Next() = 0;
    end;

    local procedure DeleteUserProposal()
    var
        SequencingLine: Record "PVR Linea Secuenciacion";
    begin
        SequencingLine.SetRange("User ID", UserId());
        SequencingLine.DeleteAll();
    end;
}
