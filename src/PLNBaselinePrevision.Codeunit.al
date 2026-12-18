namespace AntonioNadal.Planificador;

/// <summary>
/// Cálculos de la previsión «motor» de una referencia a partir de su historia de ventas: nivel
/// anual, tendencia, reparto por semanas y patrón de demanda. Lo llama el Motor previsión para cada
/// referencia.
/// </summary>
codeunit 52008 "PLN Baseline Prevision"
{
    var
        ConfigPrevision: Record "PLN Config. Prevision";
        Calendario: Codeunit "PLN Perfil Prevision";
        PerfilGrupo: Codeunit "PLN Perfil Prevision";
        Eje: List of [Integer];
        AniosCompletos: List of [Integer];
        Objetivo: List of [Integer];
        PesosPerfil: List of [Decimal];
        TemporadaAlta: Dictionary of [Integer, Boolean];
        AnioParcial: Integer;
        SemanaCorte: Integer;
        AnioBase: Integer;
        TieneGrupo: Boolean;
        FactorTendenciaTok: Label 'tendencia', Locked = true;
        FactorSinRatiosTok: Label 'sin_ratios', Locked = true;
        FactorArranqueCortoTok: Label 'arranque_corto', Locked = true;
        FactorAnclaMovilTok: Label 'ancla_movil', Locked = true;
        PerfilPropioTok: Label 'propio', Locked = true;
        PerfilPlanoTok: Label 'plano', Locked = true;

    /// <summary>
    /// Prepara la pasada: parámetros, eje del histórico, cobertura y semanas ISO objetivo.
    /// </summary>
    procedure Init(NewConfigPrevision: Record "PLN Config. Prevision"; NewEje: List of [Integer]; NewAniosCompletos: List of [Integer]; NewAnioParcial: Integer; NewSemanaCorte: Integer; NewObjetivo: List of [Integer])
    var
        SemanaTemporada: Record "PLN Semana Temporada";
    begin
        ConfigPrevision := NewConfigPrevision;
        ConfigPrevision.GetPesosPerfil(PesosPerfil);
        Calendario.InitCalendario(ConfigPrevision);
        Eje := NewEje;
        AniosCompletos := NewAniosCompletos;
        AnioParcial := NewAnioParcial;
        SemanaCorte := NewSemanaCorte;
        Objetivo := NewObjetivo;
        Clear(TemporadaAlta);
        SemanaTemporada.SetRange(Temporada, SemanaTemporada.Temporada::High);
        if SemanaTemporada.FindSet() then
            repeat
                TemporadaAlta.Set(SemanaTemporada.Semana, true);
            until SemanaTemporada.Next() = 0;
        PerfilGrupo.ClearProfile();
        TieneGrupo := false;
    end;

    /// <summary>
    /// Perfil del grupo: el mismo perfil sobre la suma de todas las referencias.
    /// </summary>
    procedure BuildGroupProfile(SerieAgregada: List of [Decimal])
    begin
        if ConfigPrevision."Perfil Ventana Movil" then
            TieneGrupo := PerfilGrupo.BuildMovingWindow(Calendario, SerieAgregada, Eje, SemanasDeAnclaje(), 0)
        else
            TieneGrupo := PerfilGrupo.BuildSeasonal(Calendario, SerieAgregada, Eje, AniosCompletos, AnioParcial, SemanaCorte, PesosPerfil);
    end;

    /// <summary>
    /// Semanas del año móvil: las del último año del eje, sin pasar del largo del eje.
    /// </summary>
    procedure SemanasDeAnclaje(): Integer
    var
        N: Integer;
    begin
        if Eje.Count() = 0 then
            exit(0);
        N := Date2DWY(DMY2Date(28, 12, Eje.Get(Eje.Count()) div 100), 2);
        if N > Eje.Count() then
            N := Eje.Count();
        exit(N);
    end;

    /// <summary>
    /// Arranque de la referencia: la primera semana con salida o, si es anterior,
    /// la semana de la primera venta. Cero si no tiene ninguna.
    /// </summary>
    procedure Arranque(Serie: List of [Decimal]; PrimeraVentaClave: Integer): Integer
    var
        I: Integer;
        DeSerie: Integer;
    begin
        DeSerie := 0;
        for I := 1 to Eje.Count() do
            if (DeSerie = 0) and (Serie.Get(I) > 0) then
                DeSerie := Eje.Get(I);
        if (PrimeraVentaClave > 0) and ((DeSerie = 0) or (PrimeraVentaClave <= DeSerie)) then
            exit(PrimeraVentaClave);
        exit(DeSerie);
    end;

    /// <summary>
    /// Ratios interanuales: G1 = último año completo / penúltimo; G2 = año parcial
    /// hasta el corte / último completo hasta el corte. Niveles = suma por año.
    /// </summary>
    procedure RatiosInteranuales(Serie: List of [Decimal]; Completos: List of [Integer]; var G1: Decimal; var TieneG1: Boolean; var G2: Decimal; var TieneG2: Boolean; var Niveles: Dictionary of [Integer, Decimal])
    var
        NivelHasta: Dictionary of [Integer, Decimal];
        I: Integer;
        Anio: Integer;
        Ultimo: Decimal;
        Anterior: Decimal;
    begin
        Clear(Niveles);
        TieneG1 := false;
        TieneG2 := false;
        G1 := 0;
        G2 := 0;
        for I := 1 to Eje.Count() do begin
            Anio := Eje.Get(I) div 100;
            AddToInt(Niveles, Anio, Serie.Get(I));
            if (SemanaCorte > 0) and (Eje.Get(I) mod 100 <= SemanaCorte) then
                AddToInt(NivelHasta, Anio, Serie.Get(I));
        end;
        if Completos.Count() >= 2 then begin
            Ultimo := GetInt(Niveles, Completos.Get(Completos.Count()));
            Anterior := GetInt(Niveles, Completos.Get(Completos.Count() - 1));
            if Anterior > 0 then begin
                G1 := Ultimo / Anterior;
                TieneG1 := true;
            end;
        end;
        if (AnioParcial <> 0) and (Completos.Count() >= 1) then begin
            Anterior := GetInt(NivelHasta, Completos.Get(Completos.Count()));
            if Anterior > 0 then begin
                G2 := GetInt(NivelHasta, AnioParcial) / Anterior;
                TieneG2 := true;
            end;
        end;
    end;

    local procedure FactorNivel(G1: Decimal; TieneG1: Boolean; G2: Decimal; TieneG2: Boolean): Decimal
    var
        G: Decimal;
    begin
        G := 1;
        if TieneG1 and TieneG2 then
            G := (G1 + 2 * G2) / 3
        else
            if TieneG2 then
                G := G2
            else
                if TieneG1 then
                    G := G1;
        exit(Clamp(1 + ConfigPrevision."Phi Amortiguacion" * (G - 1), ConfigPrevision."Crecimiento Min", ConfigPrevision."Crecimiento Max"));
    end;

    local procedure Ciclos(ArranqueClave: Integer; var CiclosVida: List of [Integer])
    var
        Anio: Integer;
    begin
        Clear(CiclosVida);
        if ArranqueClave = 0 then
            exit;
        foreach Anio in AniosCompletos do
            if ArranqueClave <= Anio * 100 + 1 then
                CiclosVida.Add(Anio);
    end;

    local procedure FraccionVivida(Semanas: Integer; ArranqueClave: Integer; var Fraccion: Decimal): Boolean
    var
        Clave: Text;
        Habiles: Decimal;
        Peso: Decimal;
        Total: Decimal;
        Vivida: Decimal;
        I: Integer;
        Desde: Integer;
    begin
        if (Eje.Count() = 0) or (Semanas <= 0) or (ArranqueClave = 0) or not TieneGrupo then
            exit(false);
        Desde := Eje.Count() - Semanas + 1;
        if Desde < 1 then
            Desde := 1;
        for I := Desde to Eje.Count() do begin
            Calendario.ContextoSemana(Eje.Get(I), Habiles, Clave);
            Peso := PerfilGrupo.Weight(Clave) * Habiles;
            Total += Peso;
            if Eje.Get(I) >= ArranqueClave then
                Vivida += Peso;
        end;
        if Total <= 0 then
            exit(false);
        Fraccion := Vivida / Total;
        if Fraccion > 1 then
            Fraccion := 1;
        exit(true);
    end;

    local procedure TendenciaMovil(Serie: List of [Decimal]; ArranqueClave: Integer; Semanas: Integer; var Factor: Decimal; var Origen: Text)
    var
        Sumas: List of [Decimal];
        Claves: List of [Integer];
        N: Integer;
        B: Integer;
        I: Integer;
        Hasta: Integer;
        Desde: Integer;
        Suma: Decimal;
        G1: Decimal;
        G2: Decimal;
        TieneG1: Boolean;
        TieneG2: Boolean;
    begin
        N := Semanas;
        if N > Eje.Count() then
            N := Eje.Count();
        if N < 1 then
            N := 1;
        for B := 0 to 2 do begin
            Hasta := Eje.Count() - B * N;
            Desde := Hasta - N;
            if Desde >= 0 then begin
                Suma := 0;
                for I := Desde + 1 to Hasta do
                    Suma += Serie.Get(I);
                Sumas.Add(Suma);
                Claves.Add(Eje.Get(Desde + 1));
            end;
        end;
        if Sumas.Count() >= 2 then
            if BloqueVivo(ArranqueClave, Claves.Get(2)) and (Sumas.Get(2) > 0) then begin
                G2 := Sumas.Get(1) / Sumas.Get(2);
                TieneG2 := true;
            end;
        if Sumas.Count() >= 3 then
            if BloqueVivo(ArranqueClave, Claves.Get(3)) and (Sumas.Get(3) > 0) then begin
                G1 := Sumas.Get(2) / Sumas.Get(3);
                TieneG1 := true;
            end;
        if TieneG1 or TieneG2 then begin
            Factor := FactorNivel(G1, TieneG1, G2, TieneG2);
            Origen := FactorTendenciaTok;
            exit;
        end;
        Factor := 1;
        Origen := FactorArranqueCortoTok;
        if Sumas.Count() >= 2 then
            if BloqueVivo(ArranqueClave, Claves.Get(2)) then
                Origen := FactorSinRatiosTok;
    end;

    local procedure BloqueVivo(ArranqueClave: Integer; ClaveBloque: Integer): Boolean
    begin
        exit((ArranqueClave <> 0) and (ArranqueClave <= ClaveBloque));
    end;

    /// <summary>
    /// Nivel de referencia: nivel base (año móvil o, si se configura, el último año
    /// civil que la represente), anualización y factor de nivel. Deja en Resultado
    /// el nivel, el factor, su origen, los ciclos de vida y el volumen del año móvil.
    /// </summary>
    procedure NivelDeReferencia(Serie: List of [Decimal]; ArranqueClave: Integer; var Resultado: Record "PLN Clasificacion Demanda" temporary; var NivelBase: Decimal; var Factor: Decimal)
    var
        CiclosVida: List of [Integer];
        Niveles: Dictionary of [Integer, Decimal];
        Origen: Text;
        G1: Decimal;
        G2: Decimal;
        NivelMovil: Decimal;
        NivelCivil: Decimal;
        Fraccion: Decimal;
        Anualiza: Decimal;
        TieneG1: Boolean;
        TieneG2: Boolean;
        AnclaEsCivil: Boolean;
        AnclaMovil: Boolean;
        SemanasMovil: Integer;
        AnioCivil: Integer;
        I: Integer;
    begin
        Ciclos(ArranqueClave, CiclosVida);
        RatiosInteranuales(Serie, CiclosVida, G1, TieneG1, G2, TieneG2, Niveles);
        SemanasMovil := SemanasDeAnclaje();
        for I := Eje.Count() - SemanasMovil + 1 to Eje.Count() do
            NivelMovil += Serie.Get(I);
        if CiclosVida.Count() > 0 then begin
            AnioCivil := CiclosVida.Get(CiclosVida.Count());
            NivelCivil := GetInt(Niveles, AnioCivil);
        end;
        AnclaEsCivil := (not ConfigPrevision."Ancla Movil") and (NivelCivil > 0) and not (NivelMovil > NivelCivil * ConfigPrevision."Crecimiento Max");
        if AnclaEsCivil then begin
            AnioBase := AnioCivil;
            NivelBase := NivelCivil;
        end else begin
            NivelBase := NivelMovil;
            AnioBase := AnioParcial;
            if (AnioBase = 0) and (Eje.Count() > 0) then
                AnioBase := Eje.Get(Eje.Count()) div 100;
            AnclaMovil := NivelMovil > 0;
        end;
        if AnclaMovil and (ConfigPrevision."Nivel Anualiza Max" > 1) then
            if FraccionVivida(SemanasMovil, ArranqueClave, Fraccion) then
                if (Fraccion < 1) and (Fraccion > 0) then begin
                    Anualiza := 1 / Fraccion;
                    if Anualiza > ConfigPrevision."Nivel Anualiza Max" then
                        Anualiza := ConfigPrevision."Nivel Anualiza Max";
                    NivelBase := NivelBase * Anualiza;
                end;

        Factor := 1;
        if ConfigPrevision."Tendencia Ventana Movil" then
            TendenciaMovil(Serie, ArranqueClave, SemanasMovil, Factor, Origen)
        else
            if CiclosVida.Count() < 2 then
                Origen := FactorArranqueCortoTok
            else
                if not AnclaEsCivil then
                    Origen := FactorAnclaMovilTok
                else begin
                    Factor := FactorNivel(G1, TieneG1, G2, TieneG2);
                    if TieneG1 or TieneG2 then
                        Origen := FactorTendenciaTok
                    else
                        Origen := FactorSinRatiosTok;
                end;

        Resultado."Arranque Anio" := ArranqueClave div 100;
        Resultado."Arranque Semana" := ArranqueClave mod 100;
        Resultado."Ciclos Existencia" := CiclosVida.Count();
        Resultado."Nivel Base" := Round(NivelBase, 0.01);
        Resultado."Factor Nivel" := Round(Factor, 0.0001);
        Resultado."Factor Origen" := CopyStr(Origen, 1, MaxStrLen(Resultado."Factor Origen"));
        Resultado."Volumen Anual" := Round(NivelMovil, 0.01);
    end;

    /// <summary>
    /// Base total del motor por semana ISO objetivo: nivel × factor × cuota de la
    /// semana, donde la cuota es su peso de perfil por días hábiles entre el total
    /// del año, mezclado con el perfil del grupo salvo en los ceros propios.
    /// </summary>
    procedure CalcularBaselineTotal(Serie: List of [Decimal]; ArranqueClave: Integer; var Resultado: Record "PLN Clasificacion Demanda" temporary; var Baseline: Dictionary of [Integer, Decimal])
    var
        Perfil: Codeunit "PLN Perfil Prevision";
        Observadas: Dictionary of [Text, Boolean];
        DenomPorAnio: Dictionary of [Integer, Decimal];
        DenomGrupoPorAnio: Dictionary of [Integer, Decimal];
        Clave: Text;
        NivelBase: Decimal;
        Factor: Decimal;
        PesoNeutro: Decimal;
        Habiles: Decimal;
        D: Decimal;
        DG: Decimal;
        Propia: Decimal;
        Grupo: Decimal;
        Cuota: Decimal;
        WGrupo: Decimal;
        Cantidad: Decimal;
        Distancia: Integer;
        Semana: Integer;
        I: Integer;
        TienePerfil: Boolean;
    begin
        Clear(Baseline);
        NivelDeReferencia(Serie, ArranqueClave, Resultado, NivelBase, Factor);
        if ConfigPrevision."Perfil Ventana Movil" then
            TienePerfil := Perfil.BuildMovingWindow(Calendario, Serie, Eje, SemanasDeAnclaje(), ArranqueClave)
        else
            TienePerfil := Perfil.BuildSeasonal(Calendario, Serie, Eje, AniosCompletos, AnioParcial, SemanaCorte, PesosPerfil);
        if TienePerfil then
            Resultado."Perfil Origen" := PerfilPropioTok
        else
            Resultado."Perfil Origen" := PerfilPlanoTok;

        if Perfil.HasObservedSet() then
            foreach Clave in Perfil.ObservedKeys() do
                Observadas.Set(Clave, true)
        else
            if ArranqueClave <> 0 then
                for I := 1 to Eje.Count() do
                    if Eje.Get(I) >= ArranqueClave then begin
                        Calendario.ContextoSemana(Eje.Get(I), Habiles, Clave);
                        Observadas.Set(Clave, true);
                    end;
        if TienePerfil and (Observadas.Count() > 0) then
            PesoNeutro := Perfil.WeightSum() / Observadas.Count();
        if TieneGrupo then
            WGrupo := Clamp(ConfigPrevision."Peso Perfil Grupo", 0, 1);

        foreach Semana in Objetivo do begin
            Cantidad := 0;
            if TienePerfil then begin
                D := Denominador(Perfil, Observadas, PesoNeutro, DenomPorAnio, Semana div 100);
                if D > 0 then begin
                    Calendario.ContextoSemana(Semana, Habiles, Clave);
                    Propia := PesoDe(Perfil, Observadas, PesoNeutro, Semana div 100, Clave) * Habiles / D;
                    Cuota := Propia;
                    if (WGrupo > 0) and not EsCeroEstructural(Perfil, Observadas, Semana div 100, Clave) then begin
                        DG := DenominadorGrupo(Perfil, Observadas, DenomGrupoPorAnio, Semana div 100);
                        if DG > 0 then begin
                            Grupo := PesoGrupoDe(Semana div 100, Clave) * Habiles / DG;
                            Cuota := (1 - WGrupo) * Propia + WGrupo * Grupo;
                        end;
                    end;
                    Distancia := 1;
                    if ConfigPrevision."Componer Tendencia" and (AnioBase <> 0) then
                        if Semana div 100 - AnioBase > 1 then
                            Distancia := Semana div 100 - AnioBase;
                    Cantidad := NivelBase * Power(Factor, Distancia) * Cuota;
                end;
            end;
            if Cantidad < 0 then
                Cantidad := 0;
            Baseline.Set(Semana, Round(Cantidad, 0.01));
        end;
    end;

    local procedure PesoDe(var Perfil: Codeunit "PLN Perfil Prevision"; var Observadas: Dictionary of [Text, Boolean]; PesoNeutro: Decimal; Anio: Integer; Clave: Text): Decimal
    var
        Peso: Decimal;
    begin
        Peso := Perfil.Weight(Clave);
        if Peso > 0 then
            exit(Peso);
        if Observadas.ContainsKey(Clave) then
            exit(0);
        if Perfil.SameDaysWeight(Calendario, Anio, Clave, Peso) then
            exit(Peso);
        exit(PesoNeutro);
    end;

    local procedure PesoGrupoDe(Anio: Integer; Clave: Text): Decimal
    var
        Peso: Decimal;
    begin
        if not TieneGrupo then
            exit(0);
        Peso := PerfilGrupo.Weight(Clave);
        if (Peso > 0) or PerfilGrupo.IsObserved(Clave) then
            exit(Peso);
        if PerfilGrupo.SameDaysWeight(Calendario, Anio, Clave, Peso) then
            exit(Peso);
        exit(0);
    end;

    local procedure EsCeroEstructural(var Perfil: Codeunit "PLN Perfil Prevision"; var Observadas: Dictionary of [Text, Boolean]; Anio: Integer; Clave: Text): Boolean
    var
        Peso: Decimal;
    begin
        if not ConfigPrevision."Respetar Ceros Propios" then
            exit(false);
        if not Perfil.HasProfile() then
            exit(false);
        if Perfil.Weight(Clave) > 0 then
            exit(false);
        if Observadas.ContainsKey(Clave) then
            exit(true);
        if Perfil.SameDaysWeight(Calendario, Anio, Clave, Peso) then
            exit(Peso = 0);
        exit(false);
    end;

    local procedure Denominador(var Perfil: Codeunit "PLN Perfil Prevision"; var Observadas: Dictionary of [Text, Boolean]; PesoNeutro: Decimal; var Cache: Dictionary of [Integer, Decimal]; Anio: Integer): Decimal
    var
        Clave: Text;
        Habiles: Decimal;
        D: Decimal;
        Semana: Integer;
    begin
        if Cache.Get(Anio, D) then
            exit(D);
        for Semana := 1 to Date2DWY(DMY2Date(28, 12, Anio), 2) do begin
            Calendario.ContextoSemana(Anio * 100 + Semana, Habiles, Clave);
            D += PesoDe(Perfil, Observadas, PesoNeutro, Anio, Clave) * Habiles;
        end;
        Cache.Add(Anio, D);
        exit(D);
    end;

    local procedure DenominadorGrupo(var Perfil: Codeunit "PLN Perfil Prevision"; var Observadas: Dictionary of [Text, Boolean]; var Cache: Dictionary of [Integer, Decimal]; Anio: Integer): Decimal
    var
        Clave: Text;
        Habiles: Decimal;
        D: Decimal;
        Semana: Integer;
    begin
        if Cache.Get(Anio, D) then
            exit(D);
        for Semana := 1 to Date2DWY(DMY2Date(28, 12, Anio), 2) do begin
            Calendario.ContextoSemana(Anio * 100 + Semana, Habiles, Clave);
            if not EsCeroEstructural(Perfil, Observadas, Anio, Clave) then
                D += PesoGrupoDe(Anio, Clave) * Habiles;
        end;
        Cache.Add(Anio, D);
        exit(D);
    end;

    /// <summary>
    /// Patrón de demanda: nueva, en declive, regular o intermitente (por la serie
    /// entera y por temporada), y las métricas de la serie.
    /// </summary>
    procedure ClasificarPatron(Serie: List of [Decimal]; var Resultado: Record "PLN Clasificacion Demanda" temporary)
    var
        Alta: List of [Decimal];
        Baja: List of [Decimal];
        Niveles: Dictionary of [Integer, Decimal];
        Valor: Decimal;
        Frecuencia: Decimal;
        CV: Decimal;
        G1: Decimal;
        G2: Decimal;
        TieneG1: Boolean;
        TieneG2: Boolean;
        I: Integer;
        PrimeraVenta: Integer;
        UltimaVenta: Integer;
        ConVenta: Integer;
        LimiteNueva: Integer;
    begin
        PrimeraVenta := 0;
        UltimaVenta := 0;
        ConVenta := 0;
        for I := 1 to Eje.Count() do begin
            Valor := Serie.Get(I);
            if TemporadaAlta.ContainsKey(Eje.Get(I) mod 100) then
                Alta.Add(Valor)
            else
                Baja.Add(Valor);
            if Valor > 0 then begin
                if PrimeraVenta = 0 then
                    PrimeraVenta := I;
                UltimaVenta := I;
                ConVenta += 1;
            end;
        end;
        if Eje.Count() > 0 then
            Frecuencia := ConVenta / Eje.Count();
        Resultado.Frecuencia := Round(Frecuencia, 0.0001);
        if CalcCV(Serie, CV) then
            Resultado."CV Anual" := CV
        else
            Resultado."CV Anual" := -1;
        Resultado."Semanas Con Venta" := ConVenta;
        if UltimaVenta = 0 then
            Resultado."Semanas Sin Venta" := -1
        else
            Resultado."Semanas Sin Venta" := Eje.Count() - UltimaVenta;
        Resultado."Aviso Declive" := false;

        LimiteNueva := ConfigPrevision."Semanas Nueva";
        if (ConVenta < ConfigPrevision."Min Semanas Historia") and (2 * ConfigPrevision."Semanas Nueva" > LimiteNueva) then
            LimiteNueva := 2 * ConfigPrevision."Semanas Nueva";
        if (PrimeraVenta > 0) and (Eje.Count() - PrimeraVenta + 1 <= LimiteNueva) then begin
            Resultado."Patron Anual" := Resultado."Patron Anual"::New;
            Resultado."Patron Alta" := Resultado."Patron Alta"::New;
            Resultado."Patron Baja" := Resultado."Patron Baja"::New;
            exit;
        end;
        RatiosInteranuales(Serie, AniosCompletos, G1, TieneG1, G2, TieneG2, Niveles);
        if TieneG1 and TieneG2 and (G1 < ConfigPrevision."Umbral Declive") and (G2 < ConfigPrevision."Umbral Declive") then begin
            Resultado."Patron Anual" := Resultado."Patron Anual"::Declining;
            Resultado."Patron Alta" := Resultado."Patron Alta"::Declining;
            Resultado."Patron Baja" := Resultado."Patron Baja"::Declining;
            Resultado."Aviso Declive" := true;
            exit;
        end;
        Resultado."Patron Anual" := EtiquetaSubserie(Serie);
        Resultado."Patron Alta" := Resultado."Patron Anual";
        Resultado."Patron Baja" := Resultado."Patron Anual";
        if Alta.Count() >= ConfigPrevision."Min Semanas Subserie" then
            Resultado."Patron Alta" := EtiquetaSubserie(Alta);
        if Baja.Count() >= ConfigPrevision."Min Semanas Subserie" then
            Resultado."Patron Baja" := EtiquetaSubserie(Baja);
    end;

    local procedure EtiquetaSubserie(Valores: List of [Decimal]): Enum "PLN Patron Demanda"
    var
        Valor: Decimal;
        ConVenta: Integer;
    begin
        foreach Valor in Valores do
            if Valor > 0 then
                ConVenta += 1;
        if Valores.Count() > 0 then
            if ConVenta / Valores.Count() >= ConfigPrevision."Umbral Frecuencia Regular" then
                exit("PLN Patron Demanda"::Regular);
        exit("PLN Patron Demanda"::Intermittent);
    end;

    /// <summary>
    /// Coeficiente de variación poblacional redondeado a 2 decimales. Falso si la
    /// serie está vacía o su media es 0.
    /// </summary>
    procedure CalcCV(Valores: List of [Decimal]; var CV: Decimal): Boolean
    var
        Valor: Decimal;
        Media: Decimal;
        Cuadrados: Decimal;
    begin
        if Valores.Count() = 0 then
            exit(false);
        foreach Valor in Valores do
            Media += Valor;
        Media := Media / Valores.Count();
        if Media = 0 then
            exit(false);
        foreach Valor in Valores do
            Cuadrados += (Valor - Media) * (Valor - Media);
        CV := Round(Power(Cuadrados / Valores.Count(), 0.5) / Media, 0.01);
        exit(true);
    end;

    local procedure Clamp(Valor: Decimal; Minimo: Decimal; Maximo: Decimal): Decimal
    begin
        if Valor < Minimo then
            Valor := Minimo;
        if Valor > Maximo then
            Valor := Maximo;
        exit(Valor);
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
