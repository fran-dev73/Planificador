namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;

/// <summary>
/// Acciones de la previsión: recalcular y aplicar los ajustes del planificador para obtener la
/// «Previsión total» que usa el MPS. También copia la forma del padrino a las referencias nuevas.
/// </summary>
codeunit 52010 "PLN Gestion Prevision"
{
    trigger OnRun()
    begin
        RecalcularTodo(GuiAllowed());
    end;

    var
        ConfigPrevision: Record "PLN Config. Prevision";
        MotorPrevision: Codeunit "PLN Motor Prevision";
        Objetivo: List of [Integer];
        RecalculoMsg: Label 'Previsión recalculada. Recalcule el MPS para que la propuesta la tenga en cuenta.';
        AjustesAplicadosMsg: Label 'Ajustes aplicados en %1 semanas de previsión. Recalcule el MPS para que la propuesta los tenga en cuenta.', Comment = '%1 = número de semanas de producto actualizadas';
        FormaNoFijadaErr: Label 'El padrino %1 no tiene base del motor en las semanas objetivo. Recalcule la previsión antes de fijar su forma.', Comment = '%1 = nº producto padrino';
        FormaFijadaMsg: Label 'Forma del padrino %1 fijada.', Comment = '%1 = nº producto padrino';
        RecalculandoTxt: Label 'Recalculando la previsión...\#1##########################', Comment = '#1 = paso en curso';
        PasoSalidasTxt: Label 'Salidas AND';
        EspejoCalculadoMsg: Label 'Espejo calculado: lo que salió la misma semana del año anterior, solo para comparar. No cambia la previsión que lee el MPS.';
        PasoMotorTxt: Label 'Motor';
        PasoAjustesTxt: Label 'Ajustes';

    /// <summary>
    /// Recalcula todo: salidas de AND, motor y ajustes.
    /// </summary>
    procedure RecalcularTodo(ShowMessage: Boolean)
    var
        SalidasPrevision: Codeunit "PLN Salidas Prevision";
        Ventana: Dialog;
    begin
        if GuiAllowed() then
            Ventana.Open(RecalculandoTxt);
        UpdateWindow(Ventana, PasoSalidasTxt);
        SalidasPrevision.CalcularSalidasAND(false);
        UpdateWindow(Ventana, PasoMotorTxt);
        MotorPrevision.RecalcularMotor();
        UpdateWindow(Ventana, PasoAjustesTxt);
        AplicarAjustes(false);
        if GuiAllowed() then
            Ventana.Close();
        if ShowMessage then
            Message(RecalculoMsg);
    end;

    local procedure UpdateWindow(var Ventana: Dialog; Paso: Text)
    begin
        if GuiAllowed() then
            Ventana.Update(1, Paso);
    end;

    local procedure GetConfig()
    begin
        if not ConfigPrevision.Get() then begin
            ConfigPrevision.Init();
            ConfigPrevision.Insert();
        end;
        MotorPrevision.SemanasObjetivo(Objetivo);
    end;

    #region Espejo

    /// <summary>
    /// Acción de consulta: no forma parte del recálculo ni de los ajustes.
    /// Espejo por producto y semana ISO objetivo para el universo del espejo
    /// (universo de la previsión con al menos un lado activo). Un lado de baja va a
    /// 0. Las referencias que salen del universo pasan a 0 desde la semana en curso.
    /// </summary>
    procedure RecalcularEspejo()
    var
        PrevisionSemanal: Record "PLN Prevision Semanal";
        ActivoAND: Dictionary of [Code[20], Boolean];
        ActivoDT: Dictionary of [Code[20], Boolean];
        Coste: Dictionary of [Code[20], Decimal];
        SerieAND: Dictionary of [Integer, Decimal];
        SerieDT: Dictionary of [Integer, Decimal];
        NoProducto: Code[20];
        Semana: Integer;
        CalculadoEl: DateTime;
    begin
        CalculadoEl := CurrentDateTime();
        GetConfig();
        MotorPrevision.CargarUniverso(ActivoAND, ActivoDT, Coste);
        foreach NoProducto in ActivoAND.Keys() do
            if ActivoAND.Get(NoProducto) or ActivoDT.Get(NoProducto) then begin
                LoadSalidas(NoProducto, SerieAND, SerieDT);
                foreach Semana in Objetivo do begin
                    GetOrInsertWeek(PrevisionSemanal, NoProducto, Semana);
                    SetEspejoLado(PrevisionSemanal."Espejo AND", PrevisionSemanal."Metodo Espejo AND", SerieAND, Semana, ActivoAND.Get(NoProducto));
                    SetEspejoLado(PrevisionSemanal."Espejo DT", PrevisionSemanal."Metodo Espejo DT", SerieDT, Semana, ActivoDT.Get(NoProducto));
                    PrevisionSemanal."Espejo Calculado El" := CalculadoEl;
                    PrevisionSemanal.Modify();
                end;
            end;

        Semana := Objetivo.Get(1);
        PrevisionSemanal.Reset();
        PrevisionSemanal.SetCurrentKey(Anio, Semana);
        PrevisionSemanal.SetFilter(Anio, '>=%1', Semana div 100);
        PrevisionSemanal.SetFilter("Espejo Calculado El", '<>%1', CalculadoEl);
        if PrevisionSemanal.FindSet(true) then
            repeat
                if PrevisionSemanal.Anio * 100 + PrevisionSemanal.Semana >= Semana then begin
                    PrevisionSemanal."Espejo AND" := 0;
                    PrevisionSemanal."Espejo DT" := 0;
                    PrevisionSemanal."Metodo Espejo AND" := PrevisionSemanal."Metodo Espejo AND"::ZeroOutOfUniverse;
                    PrevisionSemanal."Metodo Espejo DT" := PrevisionSemanal."Metodo Espejo DT"::ZeroOutOfUniverse;
                    PrevisionSemanal."Espejo Calculado El" := CalculadoEl;
                    PrevisionSemanal.Modify();
                end;
            until PrevisionSemanal.Next() = 0;

        ConfigPrevision.Get();
        ConfigPrevision."Espejo Calculado El" := CalculadoEl;
        ConfigPrevision.Modify();
        if GuiAllowed() then
            Message(EspejoCalculadoMsg);
    end;

    local procedure SetEspejoLado(var Valor: Decimal; var Metodo: Enum "PLN Metodo Celda Prevision"; var Serie: Dictionary of [Integer, Decimal]; Semana: Integer; Activo: Boolean)
    begin
        if Activo then begin
            Valor := MotorPrevision.EspejoDeSemana(Serie, Semana);
            Metodo := Metodo::Mirror;
        end else begin
            Valor := 0;
            Metodo := Metodo::MirrorZeroInactive;
        end;
    end;

    local procedure LoadSalidas(NoProducto: Code[20]; var SerieAND: Dictionary of [Integer, Decimal]; var SerieDT: Dictionary of [Integer, Decimal])
    var
        SalidaSemanal: Record "PLN Salida Semanal";
    begin
        Clear(SerieAND);
        Clear(SerieDT);
        SalidaSemanal.SetRange("No. Producto", NoProducto);
        SalidaSemanal.SetFilter(Anio, '>=%1', Objetivo.Get(1) div 100 - 2);
        SalidaSemanal.SetLoadFields(Anio, Semana, "Cantidad AND", "Cantidad DT");
        if SalidaSemanal.FindSet() then
            repeat
                SerieAND.Add(SalidaSemanal.Anio * 100 + SalidaSemanal.Semana, SalidaSemanal."Cantidad AND");
                SerieDT.Add(SalidaSemanal.Anio * 100 + SalidaSemanal.Semana, SalidaSemanal."Cantidad DT");
            until SalidaSemanal.Next() = 0;
    end;

    local procedure GetOrInsertWeek(var PrevisionSemanal: Record "PLN Prevision Semanal"; NoProducto: Code[20]; Semana: Integer)
    begin
        if PrevisionSemanal.Get(NoProducto, Semana div 100, Semana mod 100) then
            exit;
        PrevisionSemanal.Init();
        PrevisionSemanal."No. Producto" := NoProducto;
        PrevisionSemanal.Anio := Semana div 100;
        PrevisionSemanal.Semana := Semana mod 100;
        PrevisionSemanal."Lunes Semana" := DWY2Date(1, PrevisionSemanal.Semana, PrevisionSemanal.Anio);
        PrevisionSemanal.Insert();
    end;

    #endregion

    #region Ajustes

    /// <summary>
    /// Calcula la cifra final de cada producto y semana objetivo (la fuente del plan
    /// por el factor del ajuste que mande en cada lado) en «Previsión total», que es
    /// lo que lee el MPS. Solo se planifican las referencias del universo con estado
    /// Activo; las demás quedan a 0.
    /// </summary>
    procedure AplicarAjustes(ShowMessage: Boolean)
    var
        PrevisionSemanal: Record "PLN Prevision Semanal";
        TempAjuste: Record "PLN Ajuste Prevision" temporary;
        ActivoAND: Dictionary of [Code[20], Boolean];
        ActivoDT: Dictionary of [Code[20], Boolean];
        Coste: Dictionary of [Code[20], Decimal];
        Familia: Code[20];
        Formato: Code[20];
        NoProducto: Code[20];
        FuenteAND: Decimal;
        FuenteDT: Decimal;
        Semana: Integer;
        PrimeraSemana: Integer;
        UltimaSemana: Integer;
        Semanas: Integer;
        Planificable: Boolean;
        UsaMotor: Boolean;
    begin
        GetConfig();
        NoProducto := '';
        MotorPrevision.CargarUniverso(ActivoAND, ActivoDT, Coste);
        CargarAjustes(TempAjuste);
        PrimeraSemana := Objetivo.Get(1);
        UltimaSemana := Objetivo.Get(Objetivo.Count());

        PrevisionSemanal.SetCurrentKey("No. Producto", Anio, Semana);
        PrevisionSemanal.SetRange(Anio, PrimeraSemana div 100, UltimaSemana div 100);
        if PrevisionSemanal.FindSet(true) then
            repeat
                Semana := PrevisionSemanal.Anio * 100 + PrevisionSemanal.Semana;
                if (Semana >= PrimeraSemana) and (Semana <= UltimaSemana) then begin
                    if PrevisionSemanal."No. Producto" <> NoProducto then begin
                        NoProducto := PrevisionSemanal."No. Producto";
                        Planificable := false;
                        if ActivoAND.ContainsKey(NoProducto) then
                            Planificable := ActivoAND.Get(NoProducto);
                        GetItemAxes(NoProducto, Familia, Formato);
                    end;
                    // Sin base del motor la semana queda a 0.
                    UsaMotor := PrevisionSemanal."Tiene Base";
                    if UsaMotor then begin
                        FuenteAND := PrevisionSemanal."Base AND";
                        FuenteDT := PrevisionSemanal."Base DT";
                    end else begin
                        FuenteAND := 0;
                        FuenteDT := 0;
                    end;
                    ResolverAjuste(TempAjuste, NoProducto, Familia, Formato, Semana, true, UsaMotor and EsMetodoHumano(PrevisionSemanal."Metodo Base AND"), PrevisionSemanal."Factor AND", PrevisionSemanal."Ajuste AND");
                    ResolverAjuste(TempAjuste, NoProducto, Familia, Formato, Semana, false, UsaMotor and EsMetodoHumano(PrevisionSemanal."Metodo Base DT"), PrevisionSemanal."Factor DT", PrevisionSemanal."Ajuste DT");
                    PrevisionSemanal."Final AND" := AplicarFactor(FuenteAND, PrevisionSemanal."Factor AND");
                    PrevisionSemanal."Final DT" := AplicarFactor(FuenteDT, PrevisionSemanal."Factor DT");
                    if not Planificable then begin
                        PrevisionSemanal."Final AND" := 0;
                        PrevisionSemanal."Final DT" := 0;
                    end;
                    PrevisionSemanal."Final Total" := PrevisionSemanal."Final AND" + PrevisionSemanal."Final DT";
                    PrevisionSemanal.Modify();
                    Semanas += 1;
                end;
            until PrevisionSemanal.Next() = 0;

        ConfigPrevision.Get();
        ConfigPrevision."Ajustes Aplicados El" := CurrentDateTime();
        ConfigPrevision.Modify();
        if ShowMessage then
            Message(AjustesAplicadosMsg, Semanas);
    end;

    local procedure AplicarFactor(Cantidad: Decimal; Factor: Decimal): Decimal
    begin
        // Redondeo de aplicarFactor (shared/prevision-plan de Node, no disponible): 2 decimales.
        if Factor <= 0 then
            exit(Cantidad);
        exit(Round(Cantidad * Factor, 0.01));
    end;

    local procedure EsMetodoHumano(Metodo: Enum "PLN Metodo Celda Prevision"): Boolean
    begin
        exit(Metodo in [Metodo::ManualGodfather, Metodo::ManualSeason, Metodo::GraduationBlend]);
    end;

    local procedure GetItemAxes(NoProducto: Code[20]; var Familia: Code[20]; var Formato: Code[20])
    var
        Item: Record Item;
    begin
        Familia := '';
        Formato := '';
        Item.SetLoadFields("Tipo Familia", "PLN Cod. Formato");
        if Item.Get(NoProducto) then begin
            Familia := Item."Tipo Familia";
            Formato := Item."PLN Cod. Formato";
        end;
    end;

    local procedure CargarAjustes(var TempAjuste: Record "PLN Ajuste Prevision" temporary)
    var
        AjustePrevision: Record "PLN Ajuste Prevision";
    begin
        TempAjuste.Reset();
        TempAjuste.DeleteAll();
        AjustePrevision.SetRange(Activo, true);
        if AjustePrevision.FindSet() then
            repeat
                TempAjuste := AjustePrevision;
                TempAjuste.Insert();
            until AjustePrevision.Next() = 0;
    end;

    /// <summary>
    /// Factor del ajuste que manda en un lado: el del eje más concreto (referencia,
    /// familia, formato, global) vigente en la semana y, entre varios del mismo eje,
    /// el más reciente. Una semana con previsión manual del motor solo admite
    /// ajustes de su referencia. Factor 0 = sin ajuste.
    /// </summary>
    local procedure ResolverAjuste(var TempAjuste: Record "PLN Ajuste Prevision" temporary; NoProducto: Code[20]; Familia: Code[20]; Formato: Code[20]; Semana: Integer; LadoAND: Boolean; Exenta: Boolean; var Factor: Decimal; var NoAjuste: Integer)
    var
        Eje: Enum "PLN Eje Ajuste Prevision";
        Ordinal: Integer;
    begin
        Factor := 0;
        NoAjuste := 0;
        if TempAjuste.IsEmpty() then
            exit;
        foreach Ordinal in Enum::"PLN Eje Ajuste Prevision".Ordinals() do begin
            Eje := "PLN Eje Ajuste Prevision".FromInteger(Ordinal);
            if not (Exenta and (Eje <> Eje::Item)) then begin
                TempAjuste.Reset();
                TempAjuste.SetRange(Eje, Eje);
                case Eje of
                    Eje::Item:
                        TempAjuste.SetRange("No. Producto", NoProducto);
                    Eje::Family:
                        TempAjuste.SetRange(Familia, Familia);
                    Eje::Format:
                        TempAjuste.SetRange("Cod. Formato", Formato);
                end;
                if LadoAND then
                    TempAjuste.SetRange("Aplica AND", true)
                else
                    TempAjuste.SetRange("Aplica DT", true);
                if ((Eje <> Eje::Family) or (Familia <> '')) and ((Eje <> Eje::Format) or (Formato <> '')) then
                    if TempAjuste.FindLast() then
                        repeat
                            if (TempAjuste.DesdeClave() <= Semana) and (Semana <= TempAjuste.HastaClave()) then begin
                                NoAjuste := TempAjuste."No. Mov.";
                                if LadoAND then
                                    Factor := TempAjuste."Factor AND"
                                else
                                    Factor := TempAjuste."Factor DT";
                                exit;
                            end;
                        until TempAjuste.Next(-1) = 0;
            end;
        end;
    end;

    #endregion

    /// <summary>
    /// Fija en la previsión manual la forma actual de su padrino.
    /// </summary>
    procedure FijarFormaPadrino(var PrevisionManual: Record "PLN Prevision Manual")
    var
        NuevasPrevision: Codeunit "PLN Nuevas Prevision";
    begin
        GetConfig();
        NuevasPrevision.Init(ConfigPrevision, Objetivo);
        if not NuevasPrevision.FijarFormaPadrino(PrevisionManual) then
            Error(FormaNoFijadaErr, PrevisionManual."No. Padrino");
        Message(FormaFijadaMsg, PrevisionManual."No. Padrino");
    end;
}
