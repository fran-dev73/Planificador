namespace AntonioNadal.Planificador;

/// <summary>
/// Previsión de las referencias nuevas: reparte su previsión manual por semanas y, a medida que
/// tienen historia, la mezcla con el motor hasta dejarla solo en el motor.
/// </summary>
codeunit 52009 "PLN Nuevas Prevision"
{
    var
        ConfigPrevision: Record "PLN Config. Prevision";
        Calendario: Codeunit "PLN Perfil Prevision";
        Objetivo: List of [Integer];
        TemporadaAlta: Dictionary of [Integer, Boolean];
        MesesFormulaTok: Label '<+%1M>', Locked = true, Comment = '%1 = número de meses';

    /// <summary>
    /// Prepara la pasada con la configuración y las semanas ISO objetivo.
    /// </summary>
    procedure Init(NewConfigPrevision: Record "PLN Config. Prevision"; NewObjetivo: List of [Integer])
    var
        SemanaTemporada: Record "PLN Semana Temporada";
    begin
        ConfigPrevision := NewConfigPrevision;
        Calendario.InitCalendario(ConfigPrevision);
        Objetivo := NewObjetivo;
        Clear(TemporadaAlta);
        SemanaTemporada.SetRange(Temporada, SemanaTemporada.Temporada::High);
        if SemanaTemporada.FindSet() then
            repeat
                TemporadaAlta.Set(SemanaTemporada.Semana, true);
            until SemanaTemporada.Next() = 0;
    end;

    /// <summary>
    /// Semana de graduación: el lunes de la semana de arranque más los meses
    /// configurados. Cero si no hay arranque.
    /// </summary>
    procedure SemanaGraduacion(ArranqueClave: Integer): Integer
    var
        Graduacion: Date;
    begin
        if ArranqueClave = 0 then
            exit(0);
        Graduacion := CalcDate(StrSubstNo(MesesFormulaTok, ConfigPrevision."Meses Nueva"), Lunes(ArranqueClave));
        exit(Date2DWY(Graduacion, 3) * 100 + Date2DWY(Graduacion, 2));
    end;

    local procedure Lunes(SemanaClave: Integer): Date
    begin
        exit(DWY2Date(1, SemanaClave mod 100, SemanaClave div 100));
    end;

    local procedure SemanasEntre(DesdeClave: Integer; HastaClave: Integer): Integer
    begin
        exit((Lunes(HastaClave) - Lunes(DesdeClave)) div 7);
    end;

    /// <summary>
    /// Una referencia es nueva mientras su semana de graduación es posterior a hoy.
    /// </summary>
    procedure EsNueva(GraduacionClave: Integer; HoyClave: Integer): Boolean
    begin
        exit((GraduacionClave <> 0) and (GraduacionClave > HoyClave));
    end;

    /// <summary>
    /// Avisa si faltan entre 1 y las semanas de aviso configuradas para graduar.
    /// </summary>
    procedure AvisoGraduacion(GraduacionClave: Integer; HoyClave: Integer): Boolean
    var
        Semanas: Integer;
    begin
        if GraduacionClave = 0 then
            exit(false);
        Semanas := SemanasEntre(HoyClave, GraduacionClave);
        exit((Semanas > 0) and (Semanas <= ConfigPrevision."Semanas Aviso Graduacion"));
    end;

    /// <summary>
    /// Reparte la cantidad anual de la previsión manual en las semanas ISO de cada
    /// año objetivo. Los años que no se pueden repartir quedan fuera (esas semanas
    /// siguen con el motor). Falso si no se ha podido repartir ningún año.
    /// </summary>
    procedure RepartirManual(PrevisionManual: Record "PLN Prevision Manual"; var ManualAND: Dictionary of [Integer, Decimal]; var ManualDT: Dictionary of [Integer, Decimal]): Boolean
    var
        Forma: Codeunit "PLN Perfil Prevision";
        Pesos: Dictionary of [Integer, Decimal];
        Anios: List of [Integer];
        Semana: Integer;
        Anio: Integer;
        TieneForma: Boolean;
        Repartido: Boolean;
    begin
        Clear(ManualAND);
        Clear(ManualDT);
        if PrevisionManual.Reparto = PrevisionManual.Reparto::Godfather then
            TieneForma := LoadForma(PrevisionManual."No. Producto", Forma);
        foreach Semana in Objetivo do
            if not Anios.Contains(Semana div 100) then
                Anios.Add(Semana div 100);
        foreach Anio in Anios do begin
            Clear(Pesos);
            if PrevisionManual.Reparto = PrevisionManual.Reparto::Godfather then begin
                if TieneForma then
                    Repartido := PesosPadrinoAnio(Anio, Forma, Pesos) or Repartido;
            end else
                Repartido := PesosTemporadaAnio(Anio, PrevisionManual."Peso Alta", PrevisionManual."Peso Baja", Pesos) or Repartido;
            if Pesos.Count() > 0 then begin
                RepartirAnual(PrevisionManual."Cantidad Anual AND", Pesos, Anio, ManualAND);
                RepartirAnual(PrevisionManual."Cantidad Anual DT", Pesos, Anio, ManualDT);
            end;
        end;
        exit(ManualAND.Count() > 0);
    end;

    local procedure PesosTemporadaAnio(Anio: Integer; PesoAlta: Decimal; PesoBaja: Decimal; var Pesos: Dictionary of [Integer, Decimal]): Boolean
    var
        HabilesSemana: Dictionary of [Integer, Decimal];
        Clave: Text;
        Habiles: Decimal;
        HabilesAlta: Decimal;
        HabilesBaja: Decimal;
        EfAlta: Decimal;
        EfBaja: Decimal;
        Semana: Integer;
    begin
        if (PesoAlta < 0) or (PesoBaja < 0) or (PesoAlta + PesoBaja <= 0) then
            exit(false);
        EfAlta := PesoAlta / (PesoAlta + PesoBaja);
        EfBaja := PesoBaja / (PesoAlta + PesoBaja);
        for Semana := 1 to Date2DWY(DMY2Date(28, 12, Anio), 2) do begin
            Calendario.ContextoSemana(Anio * 100 + Semana, Habiles, Clave);
            HabilesSemana.Add(Semana, Habiles);
            if TemporadaAlta.ContainsKey(Semana) then
                HabilesAlta += Habiles
            else
                HabilesBaja += Habiles;
        end;
        if (HabilesAlta <= 0) and (HabilesBaja <= 0) then
            exit(false);
        if (HabilesAlta <= 0) and (EfAlta > 0) then begin
            EfBaja += EfAlta;
            EfAlta := 0;
        end;
        if (HabilesBaja <= 0) and (EfBaja > 0) then begin
            EfAlta += EfBaja;
            EfBaja := 0;
        end;
        foreach Semana in HabilesSemana.Keys() do
            if TemporadaAlta.ContainsKey(Semana) then
                Pesos.Add(Semana, SafeDiv(EfAlta * HabilesSemana.Get(Semana), HabilesAlta))
            else
                Pesos.Add(Semana, SafeDiv(EfBaja * HabilesSemana.Get(Semana), HabilesBaja));
        exit(true);
    end;

    local procedure PesosPadrinoAnio(Anio: Integer; var Forma: Codeunit "PLN Perfil Prevision"; var Pesos: Dictionary of [Integer, Decimal]): Boolean
    var
        Clave: Text;
        Habiles: Decimal;
        Denominador: Decimal;
        Semana: Integer;
    begin
        for Semana := 1 to Date2DWY(DMY2Date(28, 12, Anio), 2) do begin
            Calendario.ContextoSemana(Anio * 100 + Semana, Habiles, Clave);
            Denominador += Forma.Weight(Clave) * Habiles;
        end;
        if Denominador <= 0 then
            exit(false);
        for Semana := 1 to Date2DWY(DMY2Date(28, 12, Anio), 2) do begin
            Calendario.ContextoSemana(Anio * 100 + Semana, Habiles, Clave);
            Pesos.Add(Semana, Forma.Weight(Clave) * Habiles / Denominador);
        end;
        exit(true);
    end;

    /// <summary>
    /// Reparte un total anual por pesos, redondeando a 2 decimales; el residuo va a
    /// la semana de más peso.
    /// </summary>
    local procedure RepartirAnual(Total: Decimal; var Pesos: Dictionary of [Integer, Decimal]; Anio: Integer; var Cantidades: Dictionary of [Integer, Decimal])
    var
        Peso: Decimal;
        SumaPesos: Decimal;
        Valor: Decimal;
        Acumulado: Decimal;
        MejorPeso: Decimal;
        Residuo: Decimal;
        Semana: Integer;
        MejorSemana: Integer;
    begin
        if Total < 0 then
            exit;
        foreach Peso in Pesos.Values() do
            SumaPesos += Peso;
        if SumaPesos <= 0 then
            exit;
        MejorPeso := -1;
        foreach Semana in Pesos.Keys() do begin
            Valor := Round(Total * Pesos.Get(Semana) / SumaPesos, 0.01);
            Cantidades.Set(Anio * 100 + Semana, Valor);
            Acumulado += Valor;
            if Pesos.Get(Semana) > MejorPeso then begin
                MejorPeso := Pesos.Get(Semana);
                MejorSemana := Semana;
            end;
        end;
        Residuo := Round(Total - Acumulado, 0.01);
        if (Residuo <> 0) and (MejorSemana <> 0) then begin
            Valor := Round(Cantidades.Get(Anio * 100 + MejorSemana) + Residuo, 0.01);
            if Valor < 0 then
                Valor := 0;
            Cantidades.Set(Anio * 100 + MejorSemana, Valor);
        end;
    end;

    /// <summary>
    /// Compone la base de un lado de una referencia nueva. Con previsión manual,
    /// la semana sale de la manual, de la mezcla manual/motor en las semanas antes
    /// de graduar, o del motor desde la graduación. Sin manual, la base es la del
    /// motor y las semanas antes de graduar se marcan como sin decidir.
    /// </summary>
    procedure ComponerBaselineNueva(var Baseline: Dictionary of [Integer, Decimal]; var Metodos: Dictionary of [Integer, Integer]; TieneManual: Boolean; var Manual: Dictionary of [Integer, Decimal]; GraduacionClave: Integer; MetodoManual: Enum "PLN Metodo Celda Prevision")
    var
        Semana: Integer;
        DelMotor: Decimal;
        DelManual: Decimal;
        Alfa: Decimal;
    begin
        foreach Semana in Objetivo do begin
            if not Baseline.Get(Semana, DelMotor) then
                DelMotor := 0;
            if not TieneManual then begin
                if (GraduacionClave = 0) or (Semana < GraduacionClave) then
                    Metodos.Set(Semana, "PLN Metodo Celda Prevision"::EngineNewUndecided.AsInteger());
            end else
                if Manual.Get(Semana, DelManual) then begin
                    Alfa := AlfaGraduacion(Semana, GraduacionClave);
                    if Alfa >= 1 then begin
                        Baseline.Set(Semana, Round(DelManual, 0.01));
                        Metodos.Set(Semana, MetodoManual.AsInteger());
                    end else
                        if Alfa > 0 then begin
                            Baseline.Set(Semana, Round(Alfa * DelManual + (1 - Alfa) * DelMotor, 0.01));
                            Metodos.Set(Semana, "PLN Metodo Celda Prevision"::GraduationBlend.AsInteger());
                        end;
                end;
        end;
    end;

    local procedure AlfaGraduacion(Semana: Integer; GraduacionClave: Integer): Decimal
    var
        D: Integer;
    begin
        if GraduacionClave = 0 then
            exit(1);
        D := SemanasEntre(Semana, GraduacionClave);
        if D <= 0 then
            exit(0);
        if ConfigPrevision."Semanas Mezcla Graduacion" <= 0 then
            exit(1);
        if D >= ConfigPrevision."Semanas Mezcla Graduacion" then
            exit(1);
        exit(D / ConfigPrevision."Semanas Mezcla Graduacion");
    end;

    /// <summary>
    /// Copia en la previsión manual la forma actual del padrino: el reparto de su
    /// base (AND + DT) en las semanas objetivo por día hábil, descontando su factor
    /// de nivel entre años.
    /// </summary>
    procedure FijarFormaPadrino(var PrevisionManual: Record "PLN Prevision Manual"): Boolean
    var
        PrevisionSemanal: Record "PLN Prevision Semanal";
        ClasificacionDemanda: Record "PLN Clasificacion Demanda";
        FormaPadrino: Record "PLN Forma Padrino";
        Rates: Dictionary of [Text, Decimal];
        Clave: Text;
        Habiles: Decimal;
        Rate: Decimal;
        Acumulado: Decimal;
        Masa: Decimal;
        Factor: Decimal;
        AnioMin: Integer;
    begin
        PrevisionManual.TestField("No. Padrino");
        if ClasificacionDemanda.Get(PrevisionManual."No. Padrino") then
            Factor := ClasificacionDemanda."Factor Nivel";
        PrevisionSemanal.SetRange("No. Producto", PrevisionManual."No. Padrino");
        PrevisionSemanal.SetRange("Tiene Base", true);
        PrevisionSemanal.SetLoadFields(Anio, Semana, "Base AND", "Base DT");
        if not PrevisionSemanal.FindSet() then
            exit(false);
        AnioMin := PrevisionSemanal.Anio;
        repeat
            Calendario.ContextoSemana(PrevisionSemanal.Anio * 100 + PrevisionSemanal.Semana, Habiles, Clave);
            Rate := (PrevisionSemanal."Base AND" + PrevisionSemanal."Base DT") / Habiles;
            if Factor > 0 then
                Rate := Rate / Power(Factor, PrevisionSemanal.Anio - AnioMin);
            if Rates.Get(Clave, Acumulado) then
                Rates.Set(Clave, Acumulado + Rate)
            else
                Rates.Add(Clave, Rate);
            Masa += Rate;
        until PrevisionSemanal.Next() = 0;
        if Masa <= 0 then
            exit(false);

        PrevisionManual.ClearForma();
        foreach Clave in Rates.Keys() do
            if Rates.Get(Clave) > 0 then begin
                FormaPadrino.Init();
                FormaPadrino."No. Producto" := PrevisionManual."No. Producto";
                FormaPadrino.Clave := CopyStr(Clave, 1, MaxStrLen(FormaPadrino.Clave));
                FormaPadrino.Peso := Rates.Get(Clave) / Masa;
                FormaPadrino.Insert();
            end;
        PrevisionManual."Forma Fijada El" := CurrentDateTime();
        PrevisionManual."Forma Ciclos" := ClasificacionDemanda."Ciclos Existencia";
        PrevisionManual."Forma Tendencia Descontada" := Factor > 0;
        PrevisionManual."Forma Factor Nivel" := Factor;
        PrevisionManual.Modify();
        exit(true);
    end;

    local procedure LoadForma(NoProducto: Code[20]; var Forma: Codeunit "PLN Perfil Prevision"): Boolean
    var
        FormaPadrino: Record "PLN Forma Padrino";
    begin
        Forma.ClearProfile();
        FormaPadrino.SetRange("No. Producto", NoProducto);
        if FormaPadrino.FindSet() then
            repeat
                Forma.SetWeight(LowerCase(FormaPadrino.Clave), FormaPadrino.Peso);
            until FormaPadrino.Next() = 0;
        exit(Forma.WeightSum() > 0);
    end;

    local procedure SafeDiv(Numerador: Decimal; Denominador: Decimal): Decimal
    begin
        if Denominador = 0 then
            exit(0);
        exit(Numerador / Denominador);
    end;
}
