namespace AntonioNadal.Planificador;

using Microsoft.Assembly.Document;
using Microsoft.Assembly.Posting;
using Microsoft.Inventory.Item;

/// <summary>
/// Crea las elaboraciones de granel automáticamente. Cuando se crea o cambia un embotellado, mira
/// si el granel que necesita ese día está cubierto por el stock y las elaboraciones abiertas; si
/// no, crea o amplía la elaboración de ese día por la diferencia. Nunca reduce elaboraciones. Avisa
/// si al mover un embotellado queda granel elaborado sin usar.
/// </summary>
codeunit 52012 "PLN Elaboracion Granel"
{
    SingleInstance = true;

    var
        DocumentoRegistrando: Code[20];
        GranelSinUsarMsg: Label 'El granel %1 tiene %2 elaborados para el %3. Al mover el embotellado %4, quedarán %5 sin usar ese día.', Comment = '%1 = nº granel, %2 = cantidad elaborada, %3 = fecha, %4 = nº pedido de ensamblado, %5 = cantidad que queda sin usar';

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Assembly-Post", OnBeforePost, '', false, false)]
    local procedure OnBeforePostAssembly(AssemblyHeader: Record "Assembly Header")
    begin
        DocumentoRegistrando := AssemblyHeader."No.";
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Assembly-Post", OnAfterFinalizePost, '', false, false)]
    local procedure OnAfterFinalizePostAssembly(AssemblyHeader: Record "Assembly Header")
    begin
        DocumentoRegistrando := '';
    end;

    [EventSubscriber(ObjectType::Table, Database::"Assembly Header", OnAfterModifyEvent, '', false, false)]
    local procedure OnAfterModifyAssemblyHeader(var Rec: Record "Assembly Header"; var xRec: Record "Assembly Header"; RunTrigger: Boolean)
    var
        Aviso: Text;
    begin
        if not RunTrigger or not EsEmbotellado(Rec) or Rec.PLNEsEmbotelladoVencido() then
            exit;
        // Desde una página xRec trae la fecha anterior; desde código es igual a Rec y avisa quien mueve (el tablero).
        if GuiAllowed() and (xRec."Due Date" <> 0D) and (xRec."Due Date" <> Rec."Due Date") then
            foreach Aviso in AvisosGranelSinUsar(Rec."No.", xRec."Due Date") do
                Message(Aviso);
        CubrirGranelesDe(Rec."No.");
    end;

    local procedure EsEmbotellado(AssemblyHeader: Record "Assembly Header"): Boolean
    begin
        exit(
            (not AssemblyHeader.IsTemporary()) and
            (AssemblyHeader."Document Type" = AssemblyHeader."Document Type"::Order) and
            (AssemblyHeader."Tipo documento" = AssemblyHeader."Tipo documento"::Embotellado) and
            (AssemblyHeader."No." <> DocumentoRegistrando));
    end;

    /// <summary>
    /// Cubre cada granel que usa el embotellado.
    /// </summary>
    procedure CubrirGranelesDe(DocNo: Code[20])
    var
        Graneles: List of [Code[20]];
        GranelNo: Code[20];
    begin
        GetGraneles(DocNo, Graneles);
        foreach GranelNo in Graneles do
            CubrirGranel(GranelNo);
    end;

    /// <summary>
    /// Stock proyectado del granel día a día por fecha de vencimiento: stock del almacén MRP más
    /// elaboraciones abiertas menos lo pendiente de los embotellados. Donde queda negativo se
    /// elabora la diferencia ese día. Sin almacén MRP no hace nada, para no bloquear el ensamblado.
    /// </summary>
    procedure CubrirGranel(GranelNo: Code[20])
    var
        MPSSetup: Record "PLN Config. MPS";
        Item: Record Item;
        Entradas: Dictionary of [Date, Decimal];
        Salidas: Dictionary of [Date, Decimal];
        Dia: Date;
        PrimerDia: Date;
        UltimoDia: Date;
        Proyectado: Decimal;
    begin
        if not MPSSetup.Get() then
            exit;
        if MPSSetup."Almacen MRP" = '' then
            exit;
        CargarSalidas(GranelNo, Salidas, PrimerDia, UltimoDia);
        if Salidas.Count() = 0 then
            exit;
        CargarEntradas(GranelNo, MPSSetup."Almacen MRP", Entradas, PrimerDia, UltimoDia);

        Item.SetLoadFields("No.");
        Item.Get(GranelNo);
        Item.SetRange("Location Filter", MPSSetup."Almacen MRP");
        Item.CalcFields(Inventory);
        Proyectado := Item.Inventory;

        for Dia := PrimerDia to UltimoDia do begin
            if Entradas.ContainsKey(Dia) then
                Proyectado += Entradas.Get(Dia);
            if Salidas.ContainsKey(Dia) then begin
                Proyectado -= Salidas.Get(Dia);
                if Proyectado < 0 then begin
                    Elaborar(GranelNo, Dia, -Proyectado, MPSSetup."Almacen MRP");
                    Proyectado := 0;
                end;
            end;
        end;
    end;

    /// <summary>
    /// Avisos si al sacar el embotellado de su día queda granel elaborado sin usar ese día.
    /// Se llama con la fecha de vencimiento de antes de moverlo.
    /// </summary>
    procedure AvisosGranelSinUsar(DocNo: Code[20]; Dia: Date) Avisos: List of [Text]
    var
        AssemblyLine: Record "Assembly Line";
        Elaborado: Decimal;
        SinUsar: Decimal;
    begin
        AssemblyLine.SetRange("Document Type", AssemblyLine."Document Type"::Order);
        AssemblyLine.SetRange("Document No.", DocNo);
        AssemblyLine.SetRange(Type, AssemblyLine.Type::Item);
        AssemblyLine.SetFilter("Remaining Quantity (Base)", '>0');
        AssemblyLine.SetLoadFields("No.", "Remaining Quantity (Base)");
        if AssemblyLine.FindSet() then
            repeat
                if EsGranel(AssemblyLine."No.") then begin
                    Elaborado := ElaboradoDelDia(AssemblyLine."No.", Dia);
                    if Elaborado > 0 then begin
                        SinUsar := AssemblyLine."Remaining Quantity (Base)";
                        if SinUsar > Elaborado then
                            SinUsar := Elaborado;
                        Avisos.Add(StrSubstNo(GranelSinUsarMsg, AssemblyLine."No.", Elaborado, Dia, DocNo, SinUsar));
                    end;
                end;
            until AssemblyLine.Next() = 0;
    end;

    local procedure GetGraneles(DocNo: Code[20]; var Graneles: List of [Code[20]])
    var
        AssemblyLine: Record "Assembly Line";
    begin
        AssemblyLine.SetRange("Document Type", AssemblyLine."Document Type"::Order);
        AssemblyLine.SetRange("Document No.", DocNo);
        AssemblyLine.SetRange(Type, AssemblyLine.Type::Item);
        AssemblyLine.SetLoadFields("No.");
        if AssemblyLine.FindSet() then
            repeat
                if not Graneles.Contains(AssemblyLine."No.") then
                    if EsGranel(AssemblyLine."No.") then
                        Graneles.Add(AssemblyLine."No.");
            until AssemblyLine.Next() = 0;
    end;

    /// <summary>
    /// Lo pendiente de granel de los embotellados abiertos, por la fecha de vencimiento del embotellado.
    /// </summary>
    local procedure CargarSalidas(GranelNo: Code[20]; var Salidas: Dictionary of [Date, Decimal]; var PrimerDia: Date; var UltimoDia: Date)
    var
        AssemblyLine: Record "Assembly Line";
        AssemblyHeader: Record "Assembly Header";
        Cantidad: Decimal;
    begin
        AssemblyLine.SetRange("Document Type", AssemblyLine."Document Type"::Order);
        AssemblyLine.SetRange(Type, AssemblyLine.Type::Item);
        AssemblyLine.SetRange("No.", GranelNo);
        AssemblyLine.SetFilter("Remaining Quantity (Base)", '>0');
        AssemblyLine.SetLoadFields("Document No.", "Remaining Quantity (Base)");
        AssemblyHeader.SetLoadFields("Tipo documento", "Due Date");
        if AssemblyLine.FindSet() then
            repeat
                if AssemblyHeader."No." <> AssemblyLine."Document No." then
                    AssemblyHeader.Get(AssemblyHeader."Document Type"::Order, AssemblyLine."Document No.");
                if (AssemblyHeader."Tipo documento" = AssemblyHeader."Tipo documento"::Embotellado) and (AssemblyHeader."Due Date" <> 0D) and not AssemblyHeader.PLNEsEmbotelladoVencido() then begin
                    Cantidad := 0;
                    if Salidas.ContainsKey(AssemblyHeader."Due Date") then
                        Cantidad := Salidas.Get(AssemblyHeader."Due Date");
                    Salidas.Set(AssemblyHeader."Due Date", Cantidad + AssemblyLine."Remaining Quantity (Base)");
                    AmpliarRango(AssemblyHeader."Due Date", PrimerDia, UltimoDia);
                end;
            until AssemblyLine.Next() = 0;
    end;

    /// <summary>
    /// Lo pendiente de las elaboraciones abiertas del granel en el almacén MRP, por su fecha de vencimiento.
    /// </summary>
    local procedure CargarEntradas(GranelNo: Code[20]; LocationCode: Code[10]; var Entradas: Dictionary of [Date, Decimal]; var PrimerDia: Date; var UltimoDia: Date)
    var
        AssemblyHeader: Record "Assembly Header";
        Cantidad: Decimal;
    begin
        FiltrarElaboraciones(AssemblyHeader, GranelNo);
        AssemblyHeader.SetRange("Location Code", LocationCode);
        AssemblyHeader.SetLoadFields("Due Date", "Remaining Quantity (Base)");
        if AssemblyHeader.FindSet() then
            repeat
                Cantidad := 0;
                if Entradas.ContainsKey(AssemblyHeader."Due Date") then
                    Cantidad := Entradas.Get(AssemblyHeader."Due Date");
                Entradas.Set(AssemblyHeader."Due Date", Cantidad + AssemblyHeader."Remaining Quantity (Base)");
                AmpliarRango(AssemblyHeader."Due Date", PrimerDia, UltimoDia);
            until AssemblyHeader.Next() = 0;
    end;

    /// <summary>
    /// Suma la cantidad a la elaboración abierta del granel que vence ese día o, si no hay, crea una.
    /// </summary>
    local procedure Elaborar(GranelNo: Code[20]; Dia: Date; CantidadBase: Decimal; LocationCode: Code[10])
    var
        AssemblyHeader: Record "Assembly Header";
        GestionSecuenciacion: Codeunit "PLN Gestion Secuenciacion";
    begin
        FiltrarElaboraciones(AssemblyHeader, GranelNo);
        AssemblyHeader.SetRange("Location Code", LocationCode);
        AssemblyHeader.SetRange("Due Date", Dia);
        AssemblyHeader.SetRange(Status, AssemblyHeader.Status::Open);
        if AssemblyHeader.FindFirst() then begin
            AssemblyHeader.Validate(Quantity, AssemblyHeader.Quantity + CantidadBase / AssemblyHeader."Qty. per Unit of Measure");
            AssemblyHeader.Modify(true);
            exit;
        end;
        GestionSecuenciacion.CreatePlannerAssemblyOrder(GranelNo, CantidadBase, Dia, '', 0);
    end;

    local procedure ElaboradoDelDia(GranelNo: Code[20]; Dia: Date): Decimal
    var
        AssemblyHeader: Record "Assembly Header";
    begin
        FiltrarElaboraciones(AssemblyHeader, GranelNo);
        AssemblyHeader.SetRange("Due Date", Dia);
        AssemblyHeader.CalcSums("Remaining Quantity (Base)");
        exit(AssemblyHeader."Remaining Quantity (Base)");
    end;

    local procedure FiltrarElaboraciones(var AssemblyHeader: Record "Assembly Header"; GranelNo: Code[20])
    begin
        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetRange("Tipo documento", AssemblyHeader."Tipo documento"::Elaboracion);
        AssemblyHeader.SetRange("Item No.", GranelNo);
        AssemblyHeader.SetFilter("Remaining Quantity (Base)", '>0');
    end;

    local procedure AmpliarRango(Dia: Date; var PrimerDia: Date; var UltimoDia: Date)
    begin
        if (PrimerDia = 0D) or (Dia < PrimerDia) then
            PrimerDia := Dia;
        if Dia > UltimoDia then
            UltimoDia := Dia;
    end;

    /// <summary>
    /// Granel = «Clase de articulo» Granel, la clase que usa el sistema.
    /// </summary>
    procedure EsGranel(ItemNo: Code[20]): Boolean
    var
        Item: Record Item;
    begin
        Item.SetLoadFields("Clase de articulo");
        if not Item.Get(ItemNo) then
            exit(false);
        exit(Item."Clase de articulo" = Item."Clase de articulo"::Granel);
    end;
}
