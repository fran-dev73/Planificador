namespace AntonioNadal.Planificador;

using Microsoft.Assembly.Document;
using Microsoft.Foundation.Calendar;
using Microsoft.Foundation.Company;
using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;

/// <summary>
/// Secuenciación: prepara las líneas, los días y lo pendiente del MPS, llama al Secuenciador y
/// guarda la propuesta. Al aplicarla crea los pedidos de ensamblado y recalcula el MPS. También
/// crea las elaboraciones de granel.
/// </summary>
codeunit 52004 "PLN Gestion Secuenciacion"
{
    var
        CustomizedCalendarChange: Record "Customized Calendar Change";
        TempItemDataCache: Record "PLN Linea Secuenciacion" temporary;
        CalendarManagement: Codeunit "Calendar Management";
        BaseCalendarCode: Code[10];
        CalendarReady: Boolean;
        NothingToSequenceMsg: Label 'No hay propuestas pendientes de secuenciar.';
        ProposalGeneratedMsg: Label 'Propuesta generada: %1 fabricaciones colocadas y %2 sin colocar.', Comment = '%1 = colocadas, %2 = sin colocar';
        NothingToApplyErr: Label 'La propuesta no tiene fabricaciones colocadas.';
        AppliedMsg: Label 'Se han creado %1 pedidos de ensamblado.', Comment = '%1 = número de pedidos';

    procedure GenerateProposal()
    var
        MPSSetup: Record "PLN Config. MPS";
        TempGroup: Record "PLN Linea Secuenciacion" temporary;
        TempSlot: Record "PLN Hueco Secuenciacion" temporary;
        TempItemData: Record "PLN Linea Secuenciacion" temporary;
        Sequencer: Codeunit "PLN Secuenciador";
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
        LastWeekStart := FirstWeekStart + (PreviousWeeks + MPSSetup."Sec. Semanas Ventana" - 1) * 7;

        LoadGroups(MPSSetup, FirstWeekStart, LastWeekStart, TempGroup, TempItemData);
        if TempGroup.IsEmpty() then begin
            DeleteUserProposal();
            Message(NothingToSequenceMsg);
            exit;
        end;
        // La propuesta empieza mañana: hoy y los días pasados no tienen hueco.
        BuildSlots(MPSSetup, FirstWeekStart, LastWeekStart, WorkDate() + 1, TempSlot);
        PreloadImputedProduction(FirstWeekStart, LastWeekStart + 6, TempSlot, TempItemData);

        Sequencer.Sequence(TempGroup, TempSlot, MPSSetup);
        SaveUserProposal(TempGroup);

        TotalCount := TempGroup.Count();
        TempGroup.SetRange("Estado", TempGroup."Estado"::Placed);
        Message(ProposalGeneratedMsg, TempGroup.Count(), TotalCount - TempGroup.Count());
    end;

    /// <summary>
    /// Crea un pedido de ensamblado por cada fabricación colocada de la
    /// propuesta del usuario, en su línea y día, al final de los que ya hay.
    /// Todo o nada. El MPS de cada producto lo recalcula "PLN Gestion Plan MPS"
    /// al crear su pedido; aquí se rehace la previsión de componentes y se
    /// borra la propuesta.
    /// </summary>
    procedure ApplyProposal()
    var
        SequencingLine: Record "PLN Linea Secuenciacion";
        OrderCount: Integer;
    begin
        SequencingLine.SetCurrentKey("Id. Usuario", "Dia", "Linea", "Orden Dia");
        SequencingLine.SetRange("Id. Usuario", UserId());
        SequencingLine.SetRange("Estado", SequencingLine."Estado"::Placed);
        if not SequencingLine.FindSet() then
            Error(NothingToApplyErr);
        repeat
            CreateAssemblyOrder(SequencingLine);
            OrderCount += 1;
        until SequencingLine.Next() = 0;

        DeleteUserProposal();
        Message(AppliedMsg, OrderCount);
    end;

    local procedure CreateAssemblyOrder(SequencingLine: Record "PLN Linea Secuenciacion")
    begin
        CreatePlannerAssemblyOrder(SequencingLine."No. Producto", SequencingLine."Cantidad", SequencingLine."Dia", SequencingLine."Linea", 0);
    end;

    /// <summary>
    /// Crea un pedido de ensamblado del planificador que vence (y se fabrica) el día dado, en el
    /// almacén MRP de la configuración. La cantidad va en unidad base. Con LineNo informada es un
    /// embotellado en esa línea y día (OrdenDia 0 queda al final de la celda); sin línea es una
    /// elaboración de granel. El tipo de documento lo decide la clase del producto.
    /// </summary>
    procedure CreatePlannerAssemblyOrder(ItemNo: Code[20]; QtyBase: Decimal; ProductionDay: Date; LineNo: Code[20]; OrdenDia: Integer): Code[20]
    var
        MPSSetup: Record "PLN Config. MPS";
        AssemblyHeader: Record "Assembly Header";
    begin
        MPSSetup.Get();
        MPSSetup.TestField("Almacen MRP");
        if (LineNo <> '') and (OrdenDia <= 0) then
            OrdenDia := GetNextCellSequence(LineNo, ProductionDay);
        AssemblyHeader.Init();
        AssemblyHeader."Document Type" := AssemblyHeader."Document Type"::Order;
        AssemblyHeader.Insert(true);
        AssemblyHeader.Validate("Item No.", ItemNo);
        AssemblyHeader.Validate("Location Code", MPSSetup."Almacen MRP");
        AssemblyHeader.Validate("Due Date", ProductionDay);
        AssemblyHeader.Validate(Quantity, QtyBase / AssemblyHeader."Qty. per Unit of Measure");
        if LineNo <> '' then begin
            // Como en Node (respeta_fp_anteriores = 1): la fabricación del planificador
            // no cancela las propuestas de semanas anteriores.
            AssemblyHeader."PLN Respeta Prop. Anteriores" := true;
            AssemblyHeader."Linea Fabricacion" := CopyStr(LineNo, 1, MaxStrLen(AssemblyHeader."Linea Fabricacion"));
            AssemblyHeader."PLN Con Dia" := true;
            AssemblyHeader."PLN Orden Dia" := OrdenDia;
        end;
        AssemblyHeader."PLN Origen" := AssemblyHeader."PLN Origen"::Planner;
        AssemblyHeader.PLNAsignarTipoDocumento();
        AssemblyHeader.Modify(true);
        exit(AssemblyHeader."No.");
    end;

    /// <summary>
    /// Formato, línea, botellas/hora y granel del producto. Falso si no tiene formato.
    /// </summary>
    procedure GetItemLineData(MPSSetup: Record "PLN Config. MPS"; ItemNo: Code[20]; var FormatCode: Code[20]; var LineNo: Code[20]; var BottlesPerHour: Decimal; var BulkItemNo: Code[20]): Boolean
    var
        HasFormat: Boolean;
    begin
        HasFormat := GetItemData(ItemNo, TempItemDataCache);
        FormatCode := TempItemDataCache."Cod. Formato";
        LineNo := TempItemDataCache."Linea Formato";
        BottlesPerHour := TempItemDataCache."Botellas Hora";
        BulkItemNo := TempItemDataCache."Granel";
        exit(HasFormat);
    end;

    /// <summary>
    /// Líneas de embotellado: las que tienen asignadas los formatos, en orden.
    /// </summary>
    procedure GetBottlingLines(var Lines: List of [Code[20]])
    var
        Formato: Record "PLN Formato";
    begin
        Clear(Lines);
        Formato.SetCurrentKey(Linea);
        Formato.SetFilter(Linea, '<>%1', '');
        Formato.SetLoadFields(Linea);
        if Formato.FindSet() then
            repeat
                if not Lines.Contains(Formato.Linea) then
                    Lines.Add(Formato.Linea);
            until Formato.Next() = 0;
    end;

    /// <summary>
    /// Minutos útiles de una línea en el día: jornada del día × % de capacidad útil.
    /// </summary>
    procedure GetUsefulCapacityMin(MPSSetup: Record "PLN Config. MPS"; CheckDate: Date): Integer
    begin
        if not CalendarReady then
            InitCalendar();
        exit(Round(GetDayCapacityMin(MPSSetup, CheckDate) * MPSSetup."Sec. % Capacidad Util" / 100, 1, '<'));
    end;

    local procedure GetNextCellSequence(LineNo: Code[20]; CellDate: Date): Integer
    var
        AssemblyHeader: Record "Assembly Header";
    begin
        AssemblyHeader.SetCurrentKey("Linea Fabricacion", "PLN Orden Dia");
        AssemblyHeader.SetRange("Linea Fabricacion", LineNo);
        AssemblyHeader.SetRange("Due Date", CellDate);
        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetLoadFields("PLN Orden Dia");
        if AssemblyHeader.FindLast() then
            exit(AssemblyHeader."PLN Orden Dia" + 1);
        exit(1);
    end;

    /// <summary>
    /// La primera semana, desde la semana en curso, con propuesta pendiente: más
    /// propuesta que imputada y sin cancelar.
    /// </summary>
    local procedure FindFirstPendingWeek(FromWeekStart: Date; var FirstWeekStart: Date): Boolean
    var
        WeeklyPlan: Record "PLN Plan Semanal";
    begin
        WeeklyPlan.SetCurrentKey("Lunes Semana");
        WeeklyPlan.SetFilter("Lunes Semana", '>=%1', FromWeekStart);
        WeeklyPlan.SetRange("Propuesta Cancelada", false);
        WeeklyPlan.SetFilter("Fab. Propuesta", '>0');
        WeeklyPlan.SetLoadFields("Lunes Semana", "Fab. Propuesta", "Fab. Imputada");
        if WeeklyPlan.FindSet() then
            repeat
                if WeeklyPlan."Fab. Propuesta" > WeeklyPlan."Fab. Imputada" then begin
                    FirstWeekStart := WeeklyPlan."Lunes Semana";
                    exit(true);
                end;
            until WeeklyPlan.Next() = 0;
        exit(false);
    end;

    /// <summary>
    /// Un grupo por producto con formato: la suma de lo pendiente de sus
    /// propuestas en la ventana, la semana más temprana y sus indicadores.
    /// </summary>
    local procedure LoadGroups(MPSSetup: Record "PLN Config. MPS"; FirstWeekStart: Date; LastWeekStart: Date; var TempGroup: Record "PLN Linea Secuenciacion" temporary; var TempItemData: Record "PLN Linea Secuenciacion" temporary)
    var
        WeeklyPlan: Record "PLN Plan Semanal";
        Item: Record Item;
        MPSPlanMgt: Codeunit "PLN Gestion Plan MPS";
        EntryNo: Integer;
    begin
        WeeklyPlan.SetRange("Lunes Semana", FirstWeekStart, LastWeekStart);
        WeeklyPlan.SetRange("Propuesta Cancelada", false);
        WeeklyPlan.SetFilter("Fab. Propuesta", '>0');
        WeeklyPlan.SetLoadFields("Lunes Semana", "Fab. Propuesta", "Fab. Imputada", "Stock Proyectado Inicio");
        if not WeeklyPlan.FindSet() then
            exit;
        repeat
            if WeeklyPlan."Fab. Propuesta" > WeeklyPlan."Fab. Imputada" then
                if GetItemData(WeeklyPlan."No. Producto", TempItemData) then begin
                    if TempGroup."No. Producto" <> WeeklyPlan."No. Producto" then begin
                        EntryNo += 1;
                        TempGroup := TempItemData;
                        TempGroup."No. Mov." := EntryNo;
                        TempGroup."Semana Propuesta" := WeeklyPlan."Lunes Semana";
                        Item.Get(WeeklyPlan."No. Producto");
                        TempGroup."Falta Pedido" := MPSPlanMgt.GetSalesShortage(MPSSetup, Item."No.", MPSPlanMgt.GetInventory(MPSSetup, Item)) > 0;
                        TempGroup.Insert();
                    end;
                    TempGroup."Cantidad" += WeeklyPlan."Fab. Propuesta" - WeeklyPlan."Fab. Imputada";
                    TempGroup."No. Propuestas" += 1;
                    if WeeklyPlan."Stock Proyectado Inicio" < 0 then
                        TempGroup."Deficit Semana" := true;
                    TempGroup.Modify();
                end;
        until WeeklyPlan.Next() = 0;
    end;

    /// <summary>
    /// Formato, línea, velocidad y granel del producto, leídos una vez por
    /// producto. Falso si el producto no tiene formato.
    /// </summary>
    local procedure GetItemData(ItemNo: Code[20]; var TempItemData: Record "PLN Linea Secuenciacion" temporary): Boolean
    var
        Item: Record Item;
        Format: Record "PLN Formato";
    begin
        TempItemData.Reset();
        TempItemData.SetRange("No. Producto", ItemNo);
        if TempItemData.FindFirst() then
            exit(TempItemData."Cod. Formato" <> '');

        TempItemData.Reset();
        TempItemData.Init();
        TempItemData."No. Mov." := TempItemData.Count() + 1;
        TempItemData."No. Producto" := ItemNo;
        Item.SetLoadFields("PLN Cod. Formato");
        if Item.Get(ItemNo) and (Item."PLN Cod. Formato" <> '') then begin
            TempItemData."Cod. Formato" := Item."PLN Cod. Formato";
            Format.SetLoadFields("Linea", "Botellas Hora");
            if Format.Get(Item."PLN Cod. Formato") then begin
                TempItemData."Linea Formato" := Format."Linea";
                TempItemData."Botellas Hora" := Format."Botellas Hora";
            end;
            TempItemData."Granel" := GetBulkItemNo(ItemNo);
        end;
        TempItemData.Insert();
        exit(TempItemData."Cod. Formato" <> '');
    end;

    /// <summary>
    /// El granel que embotella el producto: el primer componente de su L.M. de
    /// ensamblado de clase Granel.
    /// </summary>
    local procedure GetBulkItemNo(ItemNo: Code[20]): Code[20]
    var
        BOMComponent: Record "BOM Component";
        ElaboracionGranel: Codeunit "PLN Elaboracion Granel";
    begin
        BOMComponent.SetRange("Parent Item No.", ItemNo);
        BOMComponent.SetRange(Type, BOMComponent.Type::Item);
        BOMComponent.SetLoadFields("No.");
        if BOMComponent.FindSet() then
            repeat
                if ElaboracionGranel.EsGranel(BOMComponent."No.") then
                    exit(BOMComponent."No.");
            until BOMComponent.Next() = 0;
        exit('');
    end;

    /// <summary>
    /// Un hueco por día laborable y línea activa, en orden de semana, día y
    /// línea. Minutos útiles = jornada del día × % de capacidad útil.
    /// </summary>
    local procedure BuildSlots(MPSSetup: Record "PLN Config. MPS"; FirstWeekStart: Date; LastWeekStart: Date; FirstDay: Date; var TempSlot: Record "PLN Hueco Secuenciacion" temporary)
    var
        Lines: List of [Code[20]];
        LineNo: Code[20];
        SlotDate: Date;
        UsefulMin: Integer;
        SlotNo: Integer;
    begin
        GetBottlingLines(Lines);
        for SlotDate := FirstWeekStart to LastWeekStart + 6 do
            if SlotDate >= FirstDay then begin
                UsefulMin := GetUsefulCapacityMin(MPSSetup, SlotDate);
                if UsefulMin > 0 then
                    foreach LineNo in Lines do begin
                        SlotNo += 1;
                        TempSlot.Init();
                        TempSlot."No. Hueco" := SlotNo;
                        TempSlot."Dia" := SlotDate;
                        TempSlot."Linea" := LineNo;
                        TempSlot."Lunes Semana" := GetWeekStart(SlotDate);
                        TempSlot."Capacidad Min." := UsefulMin;
                        TempSlot.Insert();
                    end;
            end;
    end;

    /// <summary>
    /// Los pedidos de ensamblado abiertos con día y línea ocupan ya su hueco:
    /// sus minutos (sin el mínimo de 30) y, el primero del día, el formato y el
    /// granel del bloque. Los que solo tienen semana no ocupan ningún día.
    /// </summary>
    local procedure PreloadImputedProduction(FromDate: Date; ToDate: Date; var TempSlot: Record "PLN Hueco Secuenciacion" temporary; var TempItemData: Record "PLN Linea Secuenciacion" temporary)
    var
        AssemblyHeader: Record "Assembly Header";
    begin
        AssemblyHeader.SetCurrentKey("Linea Fabricacion", "PLN Orden Dia");
        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetRange("PLN Con Dia", true);
        AssemblyHeader.SetFilter("Linea Fabricacion", '<>%1', '');
        AssemblyHeader.SetRange("Due Date", FromDate, ToDate);
        AssemblyHeader.PLNFiltrarNoVencidos();
        AssemblyHeader.SetLoadFields("Item No.", "Due Date", "Remaining Quantity (Base)", "Linea Fabricacion");
        TempSlot.SetCurrentKey("Dia", "Linea");
        if AssemblyHeader.FindSet() then
            repeat
                TempSlot.SetRange("Dia", AssemblyHeader."Due Date");
                TempSlot.SetRange("Linea", AssemblyHeader."Linea Fabricacion");
                if TempSlot.FindFirst() then begin
                    GetItemData(AssemblyHeader."Item No.", TempItemData);
                    if TempItemData."Botellas Hora" > 0 then
                        TempSlot."Ocupado Min." += Round(AssemblyHeader."Remaining Quantity (Base)" / TempItemData."Botellas Hora" * 60, 1, '>');
                    if (TempSlot."Formato Bloque" = '') and (TempItemData."Cod. Formato" <> '') then begin
                        TempSlot."Formato Bloque" := TempItemData."Cod. Formato";
                        TempSlot."Granel Bloque" := TempItemData."Granel";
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
        CalendarReady := true;
    end;

    local procedure GetDayCapacityMin(MPSSetup: Record "PLN Config. MPS"; CheckDate: Date): Decimal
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

    local procedure GetWeekdayCapacityMin(MPSSetup: Record "PLN Config. MPS"; DayOfWeek: Integer): Decimal
    begin
        case DayOfWeek of
            1:
                exit(MPSSetup."Sec. Min. Capacidad Lunes");
            2:
                exit(MPSSetup."Sec. Min. Capacidad Martes");
            3:
                exit(MPSSetup."Sec. Min. Capacidad Miercoles");
            4:
                exit(MPSSetup."Sec. Min. Capacidad Jueves");
            5:
                exit(MPSSetup."Sec. Min. Capacidad Viernes");
            6:
                exit(MPSSetup."Sec. Min. Capacidad Sabado");
            7:
                exit(MPSSetup."Sec. Min. Capacidad Domingo");
        end;
    end;

    local procedure GetNextWorkingDay(MPSSetup: Record "PLN Config. MPS"; FromDate: Date): Date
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

    local procedure SaveUserProposal(var TempGroup: Record "PLN Linea Secuenciacion" temporary)
    var
        SequencingLine: Record "PLN Linea Secuenciacion";
    begin
        DeleteUserProposal();
        TempGroup.Reset();
        if TempGroup.FindSet() then
            repeat
                SequencingLine := TempGroup;
                SequencingLine."No. Mov." := 0;
                SequencingLine."Id. Usuario" := CopyStr(UserId(), 1, MaxStrLen(SequencingLine."Id. Usuario"));
                SequencingLine.Insert();
            until TempGroup.Next() = 0;
    end;

    local procedure DeleteUserProposal()
    var
        SequencingLine: Record "PLN Linea Secuenciacion";
    begin
        SequencingLine.SetRange("Id. Usuario", UserId());
        SequencingLine.DeleteAll();
    end;
}
