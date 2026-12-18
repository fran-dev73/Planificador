namespace AntonioNadal.Planificador;

using Microsoft.Foundation.Calendar;
using Microsoft.Foundation.Company;

/// <summary>
/// Un perfil de demanda: qué parte de las ventas del año cae en cada semana ISO (con Pascua como
/// semana móvil). Cada variable de este codeunit es un perfil distinto. También da las semanas del
/// perfil: días hábiles (calendario base de la empresa), Pascua y clave de perfil de cada semana.
/// </summary>
codeunit 52011 "PLN Perfil Prevision"
{
    var
        CustomizedCalendarChange: Record "Customized Calendar Change";
        CalendarManagement: Codeunit "Calendar Management";
        Pesos: Dictionary of [Text, Decimal];
        Observadas: Dictionary of [Text, Boolean];
        PesoPorSemana: Dictionary of [Integer, Decimal];
        VividaPorSemana: Dictionary of [Integer, Boolean];
        TieneObservadas: Boolean;
        TienePorSemana: Boolean;
        HabilesCache: Dictionary of [Integer, Decimal];
        ClaveCache: Dictionary of [Integer, Text];
        PascuaCache: Dictionary of [Integer, Integer];
        SemanasAntesPascua: Integer;
        SemanasDespuesPascua: Integer;
        TieneCalendario: Boolean;
        CalendarioIniciado: Boolean;

    /// <summary>
    /// Deja el perfil vacío.
    /// </summary>
    procedure ClearProfile()
    begin
        Clear(Pesos);
        Clear(Observadas);
        Clear(PesoPorSemana);
        Clear(VividaPorSemana);
        TieneObservadas := false;
        TienePorSemana := false;
    end;

    /// <summary>
    /// Indica si el perfil tiene algún peso.
    /// </summary>
    procedure HasProfile(): Boolean
    begin
        exit(Pesos.Count() > 0);
    end;

    /// <summary>
    /// Peso de una clave (0 si no la tiene).
    /// </summary>
    procedure Weight(Clave: Text): Decimal
    var
        Peso: Decimal;
    begin
        if Pesos.Get(Clave, Peso) then
            exit(Peso);
        exit(0);
    end;

    /// <summary>
    /// Asigna el peso de una clave.
    /// </summary>
    procedure SetWeight(Clave: Text; Peso: Decimal)
    begin
        Pesos.Set(Clave, Peso);
    end;

    /// <summary>
    /// Suma de los pesos.
    /// </summary>
    procedure WeightSum(): Decimal
    var
        Peso: Decimal;
        Suma: Decimal;
    begin
        foreach Peso in Pesos.Values() do
            Suma += Peso;
        exit(Suma);
    end;

    /// <summary>
    /// Indica si el perfil trae su propio conjunto de claves vividas.
    /// </summary>
    procedure HasObservedSet(): Boolean
    begin
        exit(TieneObservadas);
    end;

    /// <summary>
    /// Claves vividas por la referencia en la ventana del perfil.
    /// </summary>
    procedure ObservedKeys(): List of [Text]
    begin
        exit(Observadas.Keys());
    end;

    /// <summary>
    /// Indica si una clave se ha vivido.
    /// </summary>
    procedure IsObserved(Clave: Text): Boolean
    begin
        exit(Observadas.ContainsKey(Clave));
    end;

    /// <summary>
    /// Peso de los mismos días: el peso de la semana con el número que la clave
    /// tiene en el año dado, si esa semana se vivió en la ventana. Falso si no hay
    /// dato (no es lo mismo que peso 0).
    /// </summary>
    procedure SameDaysWeight(var Calendario: Codeunit "PLN Perfil Prevision"; Year: Integer; Clave: Text; var Peso: Decimal): Boolean
    var
        Semana: Integer;
        Vivida: Boolean;
    begin
        if not TienePorSemana then
            exit(false);
        Semana := Calendario.SemanaDeClavePerfil(Year, Clave);
        if not VividaPorSemana.Get(Semana, Vivida) then
            exit(false);
        if not Vivida then
            exit(false);
        Peso := PesoPorSemana.Get(Semana);
        exit(true);
    end;

    /// <summary>
    /// Perfil de la ventana móvil: las últimas Semanas del eje, con el ritmo por día
    /// hábil de cada semana entre la masa total. Una semana es vivida si es igual o
    /// posterior al arranque (ArranqueClave 0 = todas).
    /// </summary>
    procedure BuildMovingWindow(var Calendario: Codeunit "PLN Perfil Prevision"; Serie: List of [Decimal]; Eje: List of [Integer]; Semanas: Integer; ArranqueClave: Integer): Boolean
    var
        Rates: Dictionary of [Text, Decimal];
        RatePorSemana: Dictionary of [Integer, Decimal];
        Clave: Text;
        Habiles: Decimal;
        Valor: Decimal;
        Rate: Decimal;
        Masa: Decimal;
        Acumulado: Decimal;
        Semana: Integer;
        I: Integer;
        N: Integer;
        Vivida: Boolean;
    begin
        ClearProfile();
        N := Semanas;
        if N > Eje.Count() then
            N := Eje.Count();
        if N < 1 then
            N := 1;
        if N > Eje.Count() then
            exit(false);
        for I := Eje.Count() - N + 1 to Eje.Count() do begin
            Calendario.ContextoSemana(Eje.Get(I), Habiles, Clave);
            Semana := Eje.Get(I) mod 100;
            Vivida := (ArranqueClave = 0) or (Eje.Get(I) >= ArranqueClave);
            if Vivida then
                Observadas.Set(Clave, true);
            Valor := Serie.Get(I);
            Rate := 0;
            if Valor > 0 then
                Rate := Valor / Habiles;
            RatePorSemana.Set(Semana, Rate);
            VividaPorSemana.Set(Semana, Vivida);
            if Valor > 0 then begin
                if Rates.Get(Clave, Acumulado) then
                    Rates.Set(Clave, Acumulado + Rate)
                else
                    Rates.Add(Clave, Rate);
                Masa += Rate;
            end;
        end;
        TieneObservadas := true;
        if Masa <= 0 then begin
            ClearProfile();
            exit(false);
        end;
        foreach Clave in Rates.Keys() do
            Pesos.Set(Clave, Rates.Get(Clave) / Masa);
        foreach Semana in RatePorSemana.Keys() do
            PesoPorSemana.Set(Semana, RatePorSemana.Get(Semana) / Masa);
        TienePorSemana := true;
        exit(true);
    end;

    /// <summary>
    /// Perfil estacional: media ponderada por años (pesos del más antiguo al más
    /// reciente) del reparto de cada año completo; el año parcial se escala con la
    /// parte media que los años completos tenían hasta su semana de corte.
    /// </summary>
    procedure BuildSeasonal(var Calendario: Codeunit "PLN Perfil Prevision"; Serie: List of [Decimal]; Eje: List of [Integer]; AniosCompletos: List of [Integer]; AnioParcial: Integer; SemanaCorte: Integer; PesosAnio: List of [Decimal]): Boolean
    var
        RatePorAnioClave: Dictionary of [Text, Decimal];
        MasaRate: Dictionary of [Integer, Decimal];
        MasaHastaCorte: Dictionary of [Integer, Decimal];
        MasaCompleta: Dictionary of [Integer, Decimal];
        Suma: Dictionary of [Text, Decimal];
        PesoTotal: Dictionary of [Text, Decimal];
        AniosPerfil: List of [Integer];
        ConMasa: List of [Integer];
        Partes: List of [Text];
        Celda: Text;
        Clave: Text;
        Habiles: Decimal;
        Valor: Decimal;
        Rate: Decimal;
        Share: Decimal;
        SumaShares: Decimal;
        PesoAnio: Decimal;
        Anio: Integer;
        NShares: Integer;
        I: Integer;
        Base: Integer;
    begin
        ClearProfile();
        for I := 1 to Eje.Count() do begin
            Valor := Serie.Get(I);
            if Valor > 0 then begin
                Calendario.ContextoSemana(Eje.Get(I), Habiles, Clave);
                Anio := Eje.Get(I) div 100;
                Rate := Valor / Habiles;
                AddTo(RatePorAnioClave, Format(Anio) + '|' + Clave, Rate);
                AddToInt(MasaRate, Anio, Rate);
                if (SemanaCorte > 0) and (Eje.Get(I) mod 100 <= SemanaCorte) then
                    AddToInt(MasaHastaCorte, Anio, Rate);
            end;
        end;
        foreach Anio in AniosCompletos do begin
            AniosPerfil.Add(Anio);
            if GetInt(MasaRate, Anio) > 0 then
                MasaCompleta.Set(Anio, GetInt(MasaRate, Anio));
        end;
        if AnioParcial <> 0 then begin
            AniosPerfil.Add(AnioParcial);
            if GetInt(MasaRate, AnioParcial) > 0 then begin
                foreach Anio in AniosCompletos do
                    if GetInt(MasaRate, Anio) > 0 then begin
                        Share := GetInt(MasaHastaCorte, Anio) / GetInt(MasaRate, Anio);
                        if Share > 0 then begin
                            SumaShares += Share;
                            NShares += 1;
                        end;
                    end;
                if NShares > 0 then
                    MasaCompleta.Set(AnioParcial, GetInt(MasaRate, AnioParcial) / (SumaShares / NShares))
                else
                    MasaCompleta.Set(AnioParcial, GetInt(MasaRate, AnioParcial));
            end;
        end;
        if MasaCompleta.Count() = 0 then
            exit(false);
        foreach Anio in AniosPerfil do
            if MasaCompleta.ContainsKey(Anio) then
                ConMasa.Add(Anio);
        Base := PesosAnio.Count() - ConMasa.Count();
        for I := 1 to ConMasa.Count() do begin
            if Base >= 0 then
                PesoAnio := PesosAnio.Get(Base + I)
            else
                if I <= PesosAnio.Count() then
                    PesoAnio := PesosAnio.Get(I)
                else
                    PesoAnio := PesosAnio.Get(PesosAnio.Count());
            Anio := ConMasa.Get(I);
            foreach Celda in RatePorAnioClave.Keys() do begin
                Partes := Celda.Split('|');
                if Partes.Get(1) = Format(Anio) then begin
                    Clave := Partes.Get(2);
                    Share := RatePorAnioClave.Get(Celda) / MasaCompleta.Get(Anio);
                    AddTo(Suma, Clave, Share * PesoAnio);
                    AddTo(PesoTotal, Clave, PesoAnio);
                end;
            end;
        end;
        foreach Clave in Suma.Keys() do
            if PesoTotal.Get(Clave) > 0 then
                Pesos.Set(Clave, Suma.Get(Clave) / PesoTotal.Get(Clave));
        exit(Pesos.Count() > 0);
    end;

    #region Semanas del perfil

    /// <summary>
    /// Prepara las semanas del perfil: la ventana de Pascua de la configuración y el
    /// calendario base de la empresa para los días hábiles.
    /// </summary>
    procedure InitCalendario(ConfigPrevision: Record "PLN Config. Prevision")
    var
        CompanyInformation: Record "Company Information";
    begin
        SemanasAntesPascua := ConfigPrevision."Semanas Antes Pascua";
        SemanasDespuesPascua := ConfigPrevision."Semanas Despues Pascua";
        Clear(HabilesCache);
        Clear(ClaveCache);
        Clear(PascuaCache);
        TieneCalendario := false;
        if CompanyInformation.Get() then
            if CompanyInformation."Base Calendar Code" <> '' then begin
                CalendarManagement.SetSource(CompanyInformation, CustomizedCalendarChange);
                TieneCalendario := true;
            end;
        CalendarioIniciado := true;
    end;

    /// <summary>
    /// Días hábiles (mínimo 1) y clave de perfil de una semana ISO (año·100 + semana).
    /// Hábil es de lunes a viernes y no festivo en el calendario base de la empresa.
    /// </summary>
    procedure ContextoSemana(SemanaClave: Integer; var Habiles: Decimal; var ClavePerfil: Text)
    var
        Lunes: Date;
        Dia: Date;
    begin
        if not HabilesCache.Get(SemanaClave, Habiles) then begin
            if not CalendarioIniciado then
                InitCalendario(ConfigActual());
            Lunes := DWY2Date(1, SemanaClave mod 100, SemanaClave div 100);
            Habiles := 0;
            for Dia := Lunes to Lunes + 4 do
                if not TieneCalendario then
                    Habiles += 1
                else
                    if not CalendarManagement.IsNonworkingDay(Dia, CustomizedCalendarChange) then
                        Habiles += 1;
            if Habiles < 1 then
                Habiles := 1;
            HabilesCache.Add(SemanaClave, Habiles);
            ClaveCache.Add(SemanaClave, ClaveDeSemana(SemanaClave div 100, SemanaClave mod 100));
        end;
        ClavePerfil := ClaveCache.Get(SemanaClave);
    end;

    /// <summary>
    /// Semana ISO que corresponde a una clave de perfil en un año: wN es la semana N
    /// y pK la que está a K semanas de la de Pascua. Cero si la clave no es válida.
    /// </summary>
    procedure SemanaDeClavePerfil(Year: Integer; ClavePerfil: Text): Integer
    var
        N: Integer;
    begin
        if StrLen(ClavePerfil) < 2 then
            exit(0);
        if not Evaluate(N, CopyStr(ClavePerfil, 2)) then
            exit(0);
        case ClavePerfil[1] of
            'w':
                exit(N);
            'p':
                exit(SemanaPascua(Year) + N);
        end;
        exit(0);
    end;

    local procedure ConfigActual() ConfigPrevision: Record "PLN Config. Prevision"
    begin
        if not ConfigPrevision.Get() then
            ConfigPrevision.Init();
    end;

    /// <summary>
    /// Clave de perfil: pK si la semana está a K semanas de la de Pascua dentro de la
    /// ventana configurada; wN en otro caso. Así la Pascua pesa igual aunque cambie de semana.
    /// </summary>
    local procedure ClaveDeSemana(Year: Integer; Week: Integer): Text
    var
        Desfase: Integer;
    begin
        Desfase := Week - SemanaPascua(Year);
        if (Desfase >= -SemanasAntesPascua) and (Desfase <= SemanasDespuesPascua) then
            exit('p' + Format(Desfase));
        exit('w' + Format(Week));
    end;

    local procedure SemanaPascua(Year: Integer): Integer
    var
        Semana: Integer;
    begin
        if not PascuaCache.Get(Year, Semana) then begin
            Semana := Date2DWY(DomingoPascua(Year), 2);
            PascuaCache.Add(Year, Semana);
        end;
        exit(Semana);
    end;

    /// <summary>
    /// Domingo de Pascua (algoritmo de Gauss para el calendario gregoriano). BC no lo trae.
    /// </summary>
    local procedure DomingoPascua(Year: Integer): Date
    var
        A: Integer;
        B: Integer;
        C: Integer;
        D: Integer;
        E: Integer;
        F: Integer;
        G: Integer;
        H: Integer;
        I: Integer;
        K: Integer;
        L: Integer;
        M: Integer;
    begin
        A := Year mod 19;
        B := Year div 100;
        C := Year mod 100;
        D := B div 4;
        E := B mod 4;
        F := (B + 8) div 25;
        G := (B - F + 1) div 3;
        H := (19 * A + B - D - G + 15) mod 30;
        I := C div 4;
        K := C mod 4;
        L := (32 + 2 * E + 2 * I - H - K) mod 7;
        M := (A + 11 * H + 22 * L) div 451;
        exit(DMY2Date((H + L - 7 * M + 114) mod 31 + 1, (H + L - 7 * M + 114) div 31, Year));
    end;

    #endregion

    local procedure AddTo(var Mapa: Dictionary of [Text, Decimal]; Clave: Text; Valor: Decimal)
    var
        Actual: Decimal;
    begin
        if Mapa.Get(Clave, Actual) then
            Mapa.Set(Clave, Actual + Valor)
        else
            Mapa.Add(Clave, Valor);
    end;

    local procedure AddToInt(var Mapa: Dictionary of [Integer, Decimal]; Clave: Integer; Valor: Decimal)
    var
        Actual: Decimal;
    begin
        if Mapa.Get(Clave, Actual) then
            Mapa.Set(Clave, Actual + Valor)
        else
            Mapa.Add(Clave, Valor);
    end;

    local procedure GetInt(var Mapa: Dictionary of [Integer, Decimal]; Clave: Integer): Decimal
    var
        Valor: Decimal;
    begin
        if Mapa.Get(Clave, Valor) then
            exit(Valor);
        exit(0);
    end;
}
