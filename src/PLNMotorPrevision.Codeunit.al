namespace AntonioNadal.Planificador;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Ledger;

/// <summary>
/// Recalcula la previsión de todas las referencias: lee la historia de ventas, calcula cada
/// referencia (espejo o motor), la reparte entre AND y DT, pone a 0 los lados de baja, clasifica la
/// demanda y trata las referencias nuevas. Guarda el resultado en Previsión semanal y Clasificación
/// demanda.
/// </summary>
codeunit 52007 "PLN Motor Prevision"
{
    var
        ConfigPrevision: Record "PLN Config. Prevision";
        TempPrevision: Record "PLN Prevision Semanal" temporary;
        TempClasificacion: Record "PLN Clasificacion Demanda" temporary;
        BaselinePrevision: Codeunit "PLN Baseline Prevision";
        NuevasPrevision: Codeunit "PLN Nuevas Prevision";
        Eje: List of [Integer];
        IndicePorClave: Dictionary of [Integer, Integer];
        Objetivo: List of [Integer];
        ActivoAND: Dictionary of [Code[20], Boolean];
        ActivoDT: Dictionary of [Code[20], Boolean];
        Coste: Dictionary of [Code[20], Decimal];
        PrimeraVenta: Dictionary of [Code[20], Integer];
        OrigenClave: Dictionary of [Integer, Integer];
        OrigenPeso: Dictionary of [Integer, Decimal];
        OrigenNumero: Dictionary of [Integer, Integer];
        SinCicloCompletoErr: Label 'El histórico de salidas no tiene ningún año completo y el motor no puede sacar nivel ni perfil. Calcule las salidas de AND, importe el histórico de DT o ponga el método espejo, que no lo necesita.';
        SinSalidasErr: Label 'No hay salidas semanales. Calcule las salidas de AND o importe el histórico de DT.';

    /// <summary>
    /// Ejecuta la pasada completa del motor y guarda la base de cada referencia en
    /// la previsión semanal y su clasificación.
    /// </summary>
    procedure RecalcularMotor()
    var
        AniosCompletos: List of [Integer];
        AnioParcial: Integer;
        SemanaCorte: Integer;
        CalculadoEl: DateTime;
    begin
        CalculadoEl := CurrentDateTime();
        GetConfig();
        CargarUniverso(ActivoAND, ActivoDT, Coste);
        CargarPrimeraVenta();
        CargarEjeYCobertura(AniosCompletos, AnioParcial, SemanaCorte);
        if (AniosCompletos.Count() = 0) and NecesitaMotor() then
            Error(SinCicloCompletoErr);
        SemanasObjetivo(Objetivo);

        BaselinePrevision.Init(ConfigPrevision, Eje, AniosCompletos, AnioParcial, SemanaCorte, Objetivo);
        BaselinePrevision.BuildGroupProfile(SerieAgregada());
        NuevasPrevision.Init(ConfigPrevision, Objetivo);

        TempPrevision.Reset();
        TempPrevision.DeleteAll();
        TempClasificacion.Reset();
        TempClasificacion.DeleteAll();
        CalcularReferencias();
        ClasificarABCDE();
        AplicarNuevas();

        if AniosCompletos.Count() > 0 then
            GuardarClasificacion(CalculadoEl);
        GuardarBase(CalculadoEl);

        ConfigPrevision.Get();
        ConfigPrevision."Motor Calculado El" := CalculadoEl;
        ConfigPrevision.Modify();
    end;

    local procedure GetConfig()
    begin
        if not ConfigPrevision.Get() then begin
            ConfigPrevision.Init();
            ConfigPrevision.Insert();
        end;
    end;

    /// <summary>
    /// Semanas ISO objetivo de la previsión (año·100 + semana): las configuradas desde
    /// la semana de la fecha de trabajo, incluida.
    /// </summary>
    procedure SemanasObjetivo(var Semanas: List of [Integer])
    var
        Config: Record "PLN Config. Prevision";
        Lunes: Date;
        I: Integer;
    begin
        Clear(Semanas);
        if not Config.Get() then
            Config.Init();
        Lunes := DWY2Date(1, Date2DWY(WorkDate(), 2), Date2DWY(WorkDate(), 3));
        for I := 0 to Config."Semanas Objetivo" - 1 do
            Semanas.Add(ClaveSemana(Lunes + 7 * I));
    end;

    /// <summary>
    /// Clave año·100 + semana ISO de una fecha.
    /// </summary>
    procedure ClaveSemana(Fecha: Date): Integer
    begin
        exit(Date2DWY(Fecha, 3) * 100 + Date2DWY(Fecha, 2));
    end;

    local procedure NecesitaMotor(): Boolean
    var
        ClasificacionDemanda: Record "PLN Clasificacion Demanda";
    begin
        if ConfigPrevision."Metodo Defecto" = ConfigPrevision."Metodo Defecto"::Engine then
            exit(true);
        ClasificacionDemanda.SetRange("Metodo Fijado", ClasificacionDemanda."Metodo Fijado"::Engine);
        exit(not ClasificacionDemanda.IsEmpty());
    end;

    #region Universo

    /// <summary>
    /// Universo de la previsión: producto acabado (clase de artículo configurada). Devuelve por producto
    /// si su lado AND está activo (estado
    /// Activo en BC), si su lado DT está activo (estado «Alta» en la distribuidora)
    /// y su coste (estándar o unitario según su método de coste).
    /// </summary>
    procedure CargarUniverso(var UniversoActivoAND: Dictionary of [Code[20], Boolean]; var UniversoActivoDT: Dictionary of [Code[20], Boolean]; var UniversoCoste: Dictionary of [Code[20], Decimal])
    var
        Item: Record Item;
        CorrespondenciaDT: Record "PLN Correspondencia DT";
        CosteItem: Decimal;
    begin
        if not ConfigPrevision.Get() then
            ConfigPrevision.Init();
        Clear(UniversoActivoAND);
        Clear(UniversoActivoDT);
        Clear(UniversoCoste);
        Item.SetLoadFields("No.", "Estado Producto", "Costing Method", "Standard Cost", "Unit Cost");
        if ConfigPrevision."Filtro Clase Articulo" <> '' then
            Item.SetFilter("Clase de articulo", ConfigPrevision."Filtro Clase Articulo");
        if Item.FindSet() then
            repeat
                UniversoActivoAND.Add(Item."No.", Item."Estado Producto" = Item."Estado Producto"::Activo);
                UniversoActivoDT.Add(Item."No.", false);
                if Item."Costing Method" = Item."Costing Method"::Standard then
                    CosteItem := Item."Standard Cost"
                else
                    CosteItem := Item."Unit Cost";
                UniversoCoste.Add(Item."No.", CosteItem);
            until Item.Next() = 0;
        CorrespondenciaDT.SetLoadFields("No. Producto", "Estado DT");
        if CorrespondenciaDT.FindSet() then
            repeat
                if UniversoActivoDT.ContainsKey(CorrespondenciaDT."No. Producto") then
                    UniversoActivoDT.Set(CorrespondenciaDT."No. Producto", CorrespondenciaDT.DTActivo());
            until CorrespondenciaDT.Next() = 0;
    end;


    /// <summary>
    /// Semana de la primera venta (sin devoluciones) de cada referencia del universo.
    /// </summary>
    local procedure CargarPrimeraVenta()
    var
        ItemLedgerEntry: Record "Item Ledger Entry";
        NoProducto: Code[20];
    begin
        Clear(PrimeraVenta);
        ItemLedgerEntry.SetCurrentKey("Item No.", "Posting Date");
        ItemLedgerEntry.SetRange("Entry Type", ItemLedgerEntry."Entry Type"::Sale);
        ItemLedgerEntry.SetFilter(Quantity, '<0');
        ItemLedgerEntry.SetLoadFields("Posting Date");
        foreach NoProducto in ActivoAND.Keys() do begin
            ItemLedgerEntry.SetRange("Item No.", NoProducto);
            if ItemLedgerEntry.FindFirst() then
                PrimeraVenta.Add(NoProducto, ClaveSemana(ItemLedgerEntry."Posting Date"));
        end;
    end;

    #endregion

    #region Histórico

    local procedure CargarEjeYCobertura(var AniosCompletos: List of [Integer]; var AnioParcial: Integer; var SemanaCorte: Integer)
    var
        SalidaSemanal: Record "PLN Salida Semanal";
        SemanasPorAnio: Dictionary of [Integer, List of [Integer]];
        Semanas: List of [Integer];
        Anios: List of [Integer];
        Anio: Integer;
        Semana: Integer;
        Clave: Integer;
        MinClave: Integer;
        MaxClave: Integer;
        Cubiertas: Integer;
        SemanasAnio: Integer;
        Lunes: Date;
    begin
        Clear(Eje);
        Clear(IndicePorClave);
        Clear(AniosCompletos);
        AnioParcial := 0;
        SemanaCorte := 0;
        MinClave := 0;
        MaxClave := 0;
        SalidaSemanal.SetCurrentKey(Anio, Semana);
        SalidaSemanal.SetLoadFields(Anio, Semana);
        if not SalidaSemanal.FindSet() then
            Error(SinSalidasErr);
        repeat
            if not SemanasPorAnio.ContainsKey(SalidaSemanal.Anio) then begin
                Clear(Semanas);
                SemanasPorAnio.Add(SalidaSemanal.Anio, Semanas);
                Anios.Add(SalidaSemanal.Anio);
            end;
            Semanas := SemanasPorAnio.Get(SalidaSemanal.Anio);
            if not Semanas.Contains(SalidaSemanal.Semana) then
                Semanas.Add(SalidaSemanal.Semana);
            SemanasPorAnio.Set(SalidaSemanal.Anio, Semanas);
            Clave := SalidaSemanal.Anio * 100 + SalidaSemanal.Semana;
            if (MinClave = 0) or (Clave < MinClave) then
                MinClave := Clave;
            if Clave > MaxClave then
                MaxClave := Clave;
        until SalidaSemanal.Next() = 0;

        foreach Anio in Anios do begin
            Semanas := SemanasPorAnio.Get(Anio);
            Cubiertas := 0;
            SemanasAnio := Date2DWY(DMY2Date(28, 12, Anio), 2);
            for Semana := 1 to SemanasAnio do
                if Semanas.Contains(Semana) then
                    Cubiertas += 1;
            if Cubiertas = SemanasAnio then
                AniosCompletos.Add(Anio)
            else
                if (Anio = Anios.Get(Anios.Count())) and Semanas.Contains(1) then begin
                    AnioParcial := Anio;
                    foreach Semana in Semanas do
                        if Semana > SemanaCorte then
                            SemanaCorte := Semana;
                end;
        end;

        Lunes := DWY2Date(1, MinClave mod 100, MinClave div 100);
        Clave := MinClave;
        while Clave <= MaxClave do begin
            Eje.Add(Clave);
            IndicePorClave.Add(Clave, Eje.Count());
            Lunes += 7;
            Clave := ClaveSemana(Lunes);
        end;
    end;

    local procedure SerieAgregada() Agregada: List of [Decimal]
    var
        SalidaSemanal: Record "PLN Salida Semanal";
        Sumas: Dictionary of [Integer, Decimal];
        Clave: Integer;
        Valor: Decimal;
    begin
        SalidaSemanal.SetLoadFields("No. Producto", Anio, Semana, "Cantidad AND", "Cantidad DT");
        if SalidaSemanal.FindSet() then
            repeat
                if ActivoAND.ContainsKey(SalidaSemanal."No. Producto") then begin
                    Clave := SalidaSemanal.Anio * 100 + SalidaSemanal.Semana;
                    if Sumas.Get(Clave, Valor) then
                        Sumas.Set(Clave, Valor + SalidaSemanal."Cantidad AND" + SalidaSemanal."Cantidad DT")
                    else
                        Sumas.Add(Clave, SalidaSemanal."Cantidad AND" + SalidaSemanal."Cantidad DT");
                end;
            until SalidaSemanal.Next() = 0;
        foreach Clave in Eje do
            if Sumas.Get(Clave, Valor) then
                Agregada.Add(Valor)
            else
                Agregada.Add(0);
    end;

    local procedure NuevaSerie() Serie: List of [Decimal]
    var
        I: Integer;
    begin
        for I := 1 to Eje.Count() do
            Serie.Add(0);
    end;

    #endregion

    #region Base por referencia

    local procedure CalcularReferencias()
    var
        SalidaSemanal: Record "PLN Salida Semanal";
        SerieAND: List of [Decimal];
        SerieDT: List of [Decimal];
        ProductoActual: Code[20];
        Indice: Integer;
    begin
        ProductoActual := '';
        SalidaSemanal.SetLoadFields("No. Producto", Anio, Semana, "Cantidad AND", "Cantidad DT");
        if not SalidaSemanal.FindSet() then
            exit;
        repeat
            if SalidaSemanal."No. Producto" <> ProductoActual then begin
                if ProductoActual <> '' then
                    CalcularReferencia(ProductoActual, SerieAND, SerieDT);
                ProductoActual := SalidaSemanal."No. Producto";
                SerieAND := NuevaSerie();
                SerieDT := NuevaSerie();
            end;
            if IndicePorClave.Get(SalidaSemanal.Anio * 100 + SalidaSemanal.Semana, Indice) then begin
                SerieAND.Set(Indice, SerieAND.Get(Indice) + SalidaSemanal."Cantidad AND");
                SerieDT.Set(Indice, SerieDT.Get(Indice) + SalidaSemanal."Cantidad DT");
            end;
        until SalidaSemanal.Next() = 0;
        CalcularReferencia(ProductoActual, SerieAND, SerieDT);
    end;

    local procedure CalcularReferencia(NoProducto: Code[20]; SerieAND: List of [Decimal]; SerieDT: List of [Decimal])
    var
        ClasificacionDemanda: Record "PLN Clasificacion Demanda";
        Total: List of [Decimal];
        BaseAND: Dictionary of [Integer, Decimal];
        BaseDT: Dictionary of [Integer, Decimal];
        BaseTotal: Dictionary of [Integer, Decimal];
        MetodoAND: Enum "PLN Metodo Celda Prevision";
        MetodoDT: Enum "PLN Metodo Celda Prevision";
        NivelBase: Decimal;
        Factor: Decimal;
        DTEnBase: Decimal;
        Cuota: Decimal;
        Cantidad: Decimal;
        ParteAND: Decimal;
        PrimeraVentaClave: Integer;
        ArranqueClave: Integer;
        Semana: Integer;
        I: Integer;
        TieneCuota: Boolean;
        EsActivoAND: Boolean;
        EsActivoDT: Boolean;
    begin
        if not ActivoAND.ContainsKey(NoProducto) then
            exit;
        EsActivoAND := ActivoAND.Get(NoProducto);
        EsActivoDT := ActivoDT.Get(NoProducto);
        for I := 1 to Eje.Count() do begin
            Total.Add(SerieAND.Get(I) + SerieDT.Get(I));
            if SerieDT.Get(I) > 0 then
                DTEnBase += SerieDT.Get(I);
        end;

        TempClasificacion.Init();
        TempClasificacion."No. Producto" := NoProducto;
        TempClasificacion."Metodo Efectivo" := ConfigPrevision."Metodo Defecto";
        if ClasificacionDemanda.Get(NoProducto) then begin
            TempClasificacion."Clase Anterior" := ClasificacionDemanda."Clase Calculada";
            TempClasificacion."Cuota DT Fijada" := ClasificacionDemanda."Cuota DT Fijada";
            TempClasificacion."Cuota DT Fija" := ClasificacionDemanda."Cuota DT Fija";
            if ClasificacionDemanda."Metodo Fijado" <> ClasificacionDemanda."Metodo Fijado"::None then
                TempClasificacion."Metodo Efectivo" := ClasificacionDemanda."Metodo Fijado";
        end;
        BaselinePrevision.ClasificarPatron(Total, TempClasificacion);
        if not PrimeraVenta.Get(NoProducto, PrimeraVentaClave) then
            PrimeraVentaClave := 0;
        ArranqueClave := BaselinePrevision.Arranque(Total, PrimeraVentaClave);
        BaselinePrevision.NivelDeReferencia(Total, ArranqueClave, TempClasificacion, NivelBase, Factor);
        TempClasificacion."DT Venta Sin Alta" := (DTEnBase > 0) and not EsActivoDT;

        if TempClasificacion."Metodo Efectivo" = TempClasificacion."Metodo Efectivo"::Mirror then begin
            EspejoDeSerie(SerieAND, EsActivoAND, BaseAND);
            EspejoDeSerie(SerieDT, EsActivoDT, BaseDT);
            MetodoAND := MetodoEspejo(EsActivoAND);
            MetodoDT := MetodoEspejo(EsActivoDT);
            TempClasificacion."Nivel Base" := 0;
            TempClasificacion."Factor Nivel" := 0;
            TempClasificacion."Factor Origen" := '';
            AddBaseRows(NoProducto, BaseAND, BaseDT, MetodoAND, MetodoDT);
        end else begin
            BaselinePrevision.CalcularBaselineTotal(Total, ArranqueClave, TempClasificacion, BaseTotal);
            TieneCuota := CalcularCuota(SerieAND, SerieDT, ArranqueClave, EsActivoAND, EsActivoDT, Cuota);
            foreach Semana in Objetivo do begin
                Cantidad := Round(BaseTotal.Get(Semana), 0.01);
                if TieneCuota then begin
                    ParteAND := Round(Cantidad * (1 - Cuota), 0.01);
                    BaseAND.Set(Semana, ParteAND);
                    BaseDT.Set(Semana, Round(Cantidad - ParteAND, 0.01));
                end else begin
                    BaseAND.Set(Semana, Cantidad);
                    BaseDT.Set(Semana, 0);
                end;
            end;
            MetodoAND := MetodoAND::Engine;
            MetodoDT := MetodoDT::Engine;
            if not EsActivoAND then
                MetodoAND := MetodoAND::EngineZeroInactive;
            if not EsActivoDT then
                MetodoDT := MetodoDT::EngineZeroInactive;
            AddBaseRows(NoProducto, BaseAND, BaseDT, MetodoAND, MetodoDT);
        end;
        TempClasificacion.Insert();
    end;

    local procedure MetodoEspejo(Activo: Boolean): Enum "PLN Metodo Celda Prevision"
    begin
        if Activo then
            exit("PLN Metodo Celda Prevision"::Mirror);
        exit("PLN Metodo Celda Prevision"::MirrorZeroInactive);
    end;

    /// <summary>
    /// Guarda en la tabla temporal la base de las semanas objetivo.
    /// </summary>
    local procedure AddBaseRows(NoProducto: Code[20]; var BaseAND: Dictionary of [Integer, Decimal]; var BaseDT: Dictionary of [Integer, Decimal]; MetodoAND: Enum "PLN Metodo Celda Prevision"; MetodoDT: Enum "PLN Metodo Celda Prevision")
    var
        Semana: Integer;
    begin
        foreach Semana in Objetivo do begin
            TempPrevision.Init();
            TempPrevision."No. Producto" := NoProducto;
            TempPrevision.Anio := Semana div 100;
            TempPrevision.Semana := Semana mod 100;
            TempPrevision."Base AND" := BaseAND.Get(Semana);
            TempPrevision."Base DT" := BaseDT.Get(Semana);
            if MetodoAND = MetodoAND::EngineZeroInactive then
                TempPrevision."Base AND" := 0;
            if MetodoDT = MetodoDT::EngineZeroInactive then
                TempPrevision."Base DT" := 0;
            TempPrevision."Metodo Base AND" := MetodoAND;
            TempPrevision."Metodo Base DT" := MetodoDT;
            TempPrevision."Tiene Base" := true;
            TempPrevision.Insert();
        end;
    end;

    local procedure EspejoDeSerie(Serie: List of [Decimal]; Activo: Boolean; var Base: Dictionary of [Integer, Decimal])
    var
        PorClave: Dictionary of [Integer, Decimal];
        Semana: Integer;
        I: Integer;
    begin
        Clear(Base);
        for I := 1 to Eje.Count() do
            PorClave.Add(Eje.Get(I), Serie.Get(I));
        foreach Semana in Objetivo do
            if Activo then
                Base.Add(Semana, EspejoDeSemana(PorClave, Semana))
            else
                Base.Add(Semana, 0);
    end;

    /// <summary>
    /// Espejo de una semana: lo que salió en la misma semana del año anterior,
    /// redondeado a 2 decimales (con el reparto de la semana 53 de OrigenesEspejo).
    /// </summary>
    procedure EspejoDeSemana(var SeriePorClave: Dictionary of [Integer, Decimal]; IsoClave: Integer): Decimal
    var
        Claves: List of [Integer];
        Pesos: List of [Decimal];
        Valor: Decimal;
        Espejo: Decimal;
        J: Integer;
    begin
        if not OrigenNumero.ContainsKey(IsoClave) then begin
            OrigenesEspejo(IsoClave div 100, IsoClave mod 100, Claves, Pesos);
            OrigenNumero.Add(IsoClave, Claves.Count());
            for J := 1 to Claves.Count() do begin
                OrigenClave.Add(IsoClave * 10 + J, Claves.Get(J));
                OrigenPeso.Add(IsoClave * 10 + J, Pesos.Get(J));
            end;
        end;
        for J := 1 to OrigenNumero.Get(IsoClave) do
            if SeriePorClave.Get(OrigenClave.Get(IsoClave * 10 + J), Valor) then
                Espejo += Valor * OrigenPeso.Get(IsoClave * 10 + J);
        exit(Round(Espejo, 0.01));
    end;

    /// <summary>
    /// Semanas de origen del espejo de una semana objetivo, con su peso: la misma
    /// semana del año anterior. Si el año objetivo tiene semana 53 y el anterior no,
    /// la 53 es media 52 y media 1 del anterior; si el anterior tiene 53 y el
    /// objetivo no, la 52 reparte la 52 y la 53.
    /// </summary>
    local procedure OrigenesEspejo(Year: Integer; Week: Integer; var Claves: List of [Integer]; var Pesos: List of [Decimal])
    var
        SemanasDestino: Integer;
        SemanasOrigen: Integer;
        J: Integer;
    begin
        Clear(Claves);
        Clear(Pesos);
        SemanasDestino := Date2DWY(DMY2Date(28, 12, Year), 2);
        SemanasOrigen := Date2DWY(DMY2Date(28, 12, Year - 1), 2);
        if (Week < 1) or (Week > SemanasDestino) then
            exit;
        if (Week < SemanasDestino) or (SemanasDestino = SemanasOrigen) then begin
            Claves.Add((Year - 1) * 100 + Week);
            Pesos.Add(1);
        end else
            if SemanasDestino > SemanasOrigen then begin
                Claves.Add((Year - 1) * 100 + SemanasOrigen);
                Pesos.Add(0.5);
                Claves.Add((Year - 1) * 100 + 1);
                Pesos.Add(0.5);
            end else
                for J := Week to SemanasOrigen do begin
                    Claves.Add((Year - 1) * 100 + J);
                    Pesos.Add(1 / (SemanasOrigen - Week + 1));
                end;
    end;

    /// <summary>
    /// Cuota de DT: la parte de DT en la ventana configurada (año móvil o vida de la
    /// referencia). Si solo un lado está activo y se configura, la cuota se lleva a
    /// ese lado; si el planificador la fija, manda la fijada. Avisa si se mueve más
    /// de los puntos configurados frente a la otra ventana.
    /// </summary>
    local procedure CalcularCuota(SerieAND: List of [Decimal]; SerieDT: List of [Decimal]; ArranqueClave: Integer; EsActivoAND: Boolean; EsActivoDT: Boolean; var Cuota: Decimal): Boolean
    var
        CuotaMedida: Decimal;
        CuotaMovil: Decimal;
        CuotaContraste: Decimal;
        TieneMedida: Boolean;
        TieneMovil: Boolean;
        TieneContraste: Boolean;
        TieneCuota: Boolean;
        UsaMovil: Boolean;
        HuecoDT: Boolean;
        Desde: Integer;
        Largo: Integer;
        I: Integer;
    begin
        Desde := Eje.Count() + 1;
        if ArranqueClave = 0 then
            Desde := 1
        else
            for I := Eje.Count() downto 1 do
                if Eje.Get(I) >= ArranqueClave then
                    Desde := I;
        TieneMedida := CuotaEnVentana(SerieAND, SerieDT, Desde, CuotaMedida);
        Largo := BaselinePrevision.SemanasDeAnclaje();
        if Largo > 0 then
            TieneMovil := CuotaEnVentana(SerieAND, SerieDT, Eje.Count() - Largo + 1, CuotaMovil);
        UsaMovil := (ConfigPrevision."Ventana Cuota DT" = ConfigPrevision."Ventana Cuota DT"::Moving) and TieneMovil;
        if UsaMovil then begin
            TieneContraste := TieneMedida;
            CuotaContraste := CuotaMedida;
        end else begin
            TieneContraste := TieneMovil;
            CuotaContraste := CuotaMovil;
        end;

        TempClasificacion."Cuota DT Origen" := TempClasificacion."Cuota DT Origen"::NoData;
        TieneCuota := true;
        case true of
            ConfigPrevision."Cuota Baja A Cero" and EsActivoAND and not EsActivoDT:
                begin
                    Cuota := 0;
                    TempClasificacion."Cuota DT Origen" := TempClasificacion."Cuota DT Origen"::InactiveSide;
                end;
            ConfigPrevision."Cuota Baja A Cero" and not EsActivoAND and EsActivoDT:
                begin
                    Cuota := 1;
                    TempClasificacion."Cuota DT Origen" := TempClasificacion."Cuota DT Origen"::InactiveSide;
                end;
            TempClasificacion."Cuota DT Fijada":
                begin
                    Cuota := TempClasificacion."Cuota DT Fija";
                    TempClasificacion."Cuota DT Origen" := TempClasificacion."Cuota DT Origen"::Override;
                end;
            UsaMovil:
                begin
                    Cuota := CuotaMovil;
                    TempClasificacion."Cuota DT Origen" := TempClasificacion."Cuota DT Origen"::Series;
                end;
            TieneMedida:
                begin
                    Cuota := CuotaMedida;
                    TempClasificacion."Cuota DT Origen" := TempClasificacion."Cuota DT Origen"::Series;
                end;
            else
                TieneCuota := false;
        end;
        Cuota := Round(Cuota, 0.000001);
        if Cuota < 0 then
            Cuota := 0;
        if Cuota > 1 then
            Cuota := 1;
        TempClasificacion."Cuota DT" := Cuota;
        TempClasificacion."Cuota DT Contraste" := Round(CuotaContraste, 0.000001);
        if not EsActivoDT then
            for I := 1 to SerieDT.Count() do
                if SerieDT.Get(I) > 0 then
                    HuecoDT := true;
        TempClasificacion."Aviso Cuota DT" := TieneCuota and TieneContraste and not HuecoDT and
            (Abs(Cuota - CuotaContraste) * 100 >= ConfigPrevision."Aviso Cuota DT Pt");
        exit(TieneCuota);
    end;

    local procedure CuotaEnVentana(SerieAND: List of [Decimal]; SerieDT: List of [Decimal]; Desde: Integer; var Cuota: Decimal): Boolean
    var
        UdsAND: Decimal;
        UdsDT: Decimal;
        I: Integer;
    begin
        if Desde < 1 then
            Desde := 1;
        for I := Desde to SerieAND.Count() do begin
            if SerieAND.Get(I) > 0 then
                UdsAND += SerieAND.Get(I);
            if SerieDT.Get(I) > 0 then
                UdsDT += SerieDT.Get(I);
        end;
        if UdsAND + UdsDT <= 0 then
            exit(false);
        Cuota := UdsDT / (UdsAND + UdsDT);
        exit(true);
    end;

    #endregion

    #region Clasificación ABCDE

    /// <summary>
    /// Clase ABCDE: Pareto por valor anual (por volumen si no hay coste) con los
    /// cortes configurados; E si no vende desde los meses configurados; una
    /// intermitente con mucha variación baja un escalón, sin llegar a E.
    /// </summary>
    local procedure ClasificarABCDE()
    var
        TempValor: Record "PLN Clasificacion Demanda" temporary;
        TempVolumen: Record "PLN Clasificacion Demanda" temporary;
        CosteItem: Decimal;
        SemanasE: Integer;
    begin
        SemanasE := Round(ConfigPrevision."Meses Clase E" * 52 / 12, 1);
        TempClasificacion.Reset();
        if not TempClasificacion.FindSet() then
            exit;
        repeat
            CosteItem := Coste.Get(TempClasificacion."No. Producto");
            TempClasificacion."Sin Coste" := CosteItem <= 0;
            TempClasificacion."Valor Anual" := 0;
            if CosteItem > 0 then
                TempClasificacion."Valor Anual" := Round(TempClasificacion."Volumen Anual" * CosteItem, 0.01);
            TempClasificacion.Modify();
            TempVolumen := TempClasificacion;
            TempVolumen."Valor Anual" := TempClasificacion."Volumen Anual";
            TempVolumen.Insert();
            if TempClasificacion."Valor Anual" > 0 then begin
                TempValor := TempClasificacion;
                TempValor.Insert();
            end;
        until TempClasificacion.Next() = 0;
        BandasPareto(TempValor);
        BandasPareto(TempVolumen);

        TempClasificacion.FindSet();
        repeat
            TempClasificacion.Degradada := false;
            if (TempClasificacion."Semanas Sin Venta" < 0) or (TempClasificacion."Semanas Sin Venta" >= SemanasE) then
                TempClasificacion."Clase Calculada" := TempClasificacion."Clase Calculada"::E
            else begin
                if TempClasificacion."Sin Coste" then begin
                    TempVolumen.Get(TempClasificacion."No. Producto");
                    TempClasificacion."Clase Calculada" := TempVolumen."Clase Calculada";
                end else begin
                    TempValor.Get(TempClasificacion."No. Producto");
                    TempClasificacion."Clase Calculada" := TempValor."Clase Calculada";
                end;
                if (TempClasificacion."Patron Anual" = TempClasificacion."Patron Anual"::Intermittent) and
                   (TempClasificacion."CV Anual" > ConfigPrevision."Umbral CV Rojo") and
                   (TempClasificacion."Clase Calculada" in [TempClasificacion."Clase Calculada"::A, TempClasificacion."Clase Calculada"::B, TempClasificacion."Clase Calculada"::C])
                then begin
                    TempClasificacion."Clase Calculada" := "PLN Clase Demanda".FromInteger(TempClasificacion."Clase Calculada".AsInteger() + 1);
                    TempClasificacion.Degradada := true;
                end;
            end;
            TempClasificacion.Modify();
        until TempClasificacion.Next() = 0;
    end;

    /// <summary>
    /// Asigna A, B, C o D por la parte acumulada del total del campo Valor Anual,
    /// de mayor a menor (en empate, por número de producto). La primera es siempre A.
    /// </summary>
    local procedure BandasPareto(var TempMedida: Record "PLN Clasificacion Demanda" temporary)
    var
        Total: Decimal;
        Acumulado: Decimal;
        Parte: Decimal;
        Primera: Boolean;
    begin
        TempMedida.Reset();
        TempMedida.CalcSums("Valor Anual");
        Total := TempMedida."Valor Anual";
        TempMedida.SetCurrentKey("Valor Anual");
        TempMedida.Ascending(false);
        if not TempMedida.FindSet() then
            exit;
        Primera := true;
        repeat
            if Total <= 0 then
                TempMedida."Clase Calculada" := TempMedida."Clase Calculada"::D
            else begin
                Acumulado += TempMedida."Valor Anual";
                Parte := Acumulado / Total;
                case true of
                    TempMedida."Valor Anual" <= 0:
                        TempMedida."Clase Calculada" := TempMedida."Clase Calculada"::D;
                    Primera or (Parte <= ConfigPrevision."Corte A"):
                        TempMedida."Clase Calculada" := TempMedida."Clase Calculada"::A;
                    Parte <= ConfigPrevision."Corte B":
                        TempMedida."Clase Calculada" := TempMedida."Clase Calculada"::B;
                    Parte <= ConfigPrevision."Corte C":
                        TempMedida."Clase Calculada" := TempMedida."Clase Calculada"::C;
                    else
                        TempMedida."Clase Calculada" := TempMedida."Clase Calculada"::D;
                end;
            end;
            Primera := false;
            TempMedida.Modify();
        until TempMedida.Next() = 0;
    end;

    #endregion

    #region Referencias nuevas

    local procedure AplicarNuevas()
    var
        PrevisionManual: Record "PLN Prevision Manual";
        ManualAND: Dictionary of [Integer, Decimal];
        ManualDT: Dictionary of [Integer, Decimal];
        HoyClave: Integer;
        GraduacionClave: Integer;
        TieneManual: Boolean;
    begin
        HoyClave := ClaveSemana(WorkDate());
        TempClasificacion.Reset();
        if not TempClasificacion.FindSet() then
            exit;
        repeat
            GraduacionClave := NuevasPrevision.SemanaGraduacion(TempClasificacion."Arranque Anio" * 100 + TempClasificacion."Arranque Semana");
            TempClasificacion."Es Nueva" := NuevasPrevision.EsNueva(GraduacionClave, HoyClave);
            TempClasificacion."Graduacion Anio" := GraduacionClave div 100;
            TempClasificacion."Graduacion Semana" := GraduacionClave mod 100;
            TempClasificacion."Aviso Graduacion" := TempClasificacion."Es Nueva" and NuevasPrevision.AvisoGraduacion(GraduacionClave, HoyClave);
            TempClasificacion."Estado Manual" := TempClasificacion."Estado Manual"::None;
            if TempClasificacion."Es Nueva" and (TempClasificacion."Metodo Efectivo" = TempClasificacion."Metodo Efectivo"::Engine) then begin
                TieneManual := false;
                if PrevisionManual.Get(TempClasificacion."No. Producto") then
                    if PrevisionManual.Activa then
                        TieneManual := NuevasPrevision.RepartirManual(PrevisionManual, ManualAND, ManualDT);
                if TieneManual then begin
                    ComponerNueva(TempClasificacion."No. Producto", GraduacionClave, true, ManualAND, ManualDT, PrevisionManual.Reparto);
                    TempClasificacion."Estado Manual" := TempClasificacion."Estado Manual"::WithManual;
                end else begin
                    ComponerNueva(TempClasificacion."No. Producto", GraduacionClave, false, ManualAND, ManualDT, PrevisionManual.Reparto::Season);
                    TempClasificacion."Estado Manual" := TempClasificacion."Estado Manual"::Guessed;
                end;
            end;
            TempClasificacion.Modify();
        until TempClasificacion.Next() = 0;
    end;

    local procedure ComponerNueva(NoProducto: Code[20]; GraduacionClave: Integer; TieneManual: Boolean; var ManualAND: Dictionary of [Integer, Decimal]; var ManualDT: Dictionary of [Integer, Decimal]; Reparto: Enum "PLN Reparto Prevision Manual")
    var
        BaseAND: Dictionary of [Integer, Decimal];
        BaseDT: Dictionary of [Integer, Decimal];
        MetodosAND: Dictionary of [Integer, Integer];
        MetodosDT: Dictionary of [Integer, Integer];
        MetodoManual: Enum "PLN Metodo Celda Prevision";
        Semana: Integer;
        ApagadoAND: Boolean;
        ApagadoDT: Boolean;
    begin
        MetodoManual := MetodoManual::ManualSeason;
        if Reparto = Reparto::Godfather then
            MetodoManual := MetodoManual::ManualGodfather;
        TempPrevision.Reset();
        TempPrevision.SetRange("No. Producto", NoProducto);
        if not TempPrevision.FindSet() then
            exit;
        ApagadoAND := TempPrevision."Metodo Base AND" = TempPrevision."Metodo Base AND"::EngineZeroInactive;
        ApagadoDT := TempPrevision."Metodo Base DT" = TempPrevision."Metodo Base DT"::EngineZeroInactive;
        repeat
            Semana := TempPrevision.Anio * 100 + TempPrevision.Semana;
            BaseAND.Set(Semana, TempPrevision."Base AND");
            BaseDT.Set(Semana, TempPrevision."Base DT");
        until TempPrevision.Next() = 0;
        if not ApagadoAND then
            NuevasPrevision.ComponerBaselineNueva(BaseAND, MetodosAND, TieneManual, ManualAND, GraduacionClave, MetodoManual);
        if not ApagadoDT then
            NuevasPrevision.ComponerBaselineNueva(BaseDT, MetodosDT, TieneManual, ManualDT, GraduacionClave, MetodoManual);
        TempPrevision.FindSet();
        repeat
            Semana := TempPrevision.Anio * 100 + TempPrevision.Semana;
            TempPrevision."Base AND" := BaseAND.Get(Semana);
            TempPrevision."Base DT" := BaseDT.Get(Semana);
            if MetodosAND.ContainsKey(Semana) then
                TempPrevision."Metodo Base AND" := "PLN Metodo Celda Prevision".FromInteger(MetodosAND.Get(Semana));
            if MetodosDT.ContainsKey(Semana) then
                TempPrevision."Metodo Base DT" := "PLN Metodo Celda Prevision".FromInteger(MetodosDT.Get(Semana));
            TempPrevision.Modify();
        until TempPrevision.Next() = 0;
    end;

    #endregion

    #region Guardar

    local procedure GuardarClasificacion(CalculadoEl: DateTime)
    var
        ClasificacionDemanda: Record "PLN Clasificacion Demanda";
    begin
        TempClasificacion.Reset();
        if not TempClasificacion.FindSet() then
            exit;
        repeat
            if ClasificacionDemanda.Get(TempClasificacion."No. Producto") then begin
                TempClasificacion."Metodo Fijado" := ClasificacionDemanda."Metodo Fijado";
                TempClasificacion."Calculada El" := CalculadoEl;
                ClasificacionDemanda.TransferFields(TempClasificacion);
                ClasificacionDemanda.Modify();
            end else begin
                ClasificacionDemanda.TransferFields(TempClasificacion);
                ClasificacionDemanda."Calculada El" := CalculadoEl;
                ClasificacionDemanda.Insert();
            end;
        until TempClasificacion.Next() = 0;
    end;

    /// <summary>
    /// Escribe la base del motor en la previsión semanal y deja sin base las semanas
    /// objetivo de las referencias que esta pasada no ha calculado.
    /// </summary>
    local procedure GuardarBase(CalculadoEl: DateTime)
    var
        PrevisionSemanal: Record "PLN Prevision Semanal";
        Semana: Integer;
    begin
        Semana := Objetivo.Get(1);
        PrevisionSemanal.SetCurrentKey(Anio, Semana);
        PrevisionSemanal.SetFilter(Anio, '>=%1', Semana div 100);
        PrevisionSemanal.SetRange("Tiene Base", true);
        if PrevisionSemanal.FindSet(true) then
            repeat
                if (PrevisionSemanal.Anio * 100 + PrevisionSemanal.Semana >= Semana) and
                   not TempPrevision.Get(PrevisionSemanal."No. Producto", PrevisionSemanal.Anio, PrevisionSemanal.Semana)
                then begin
                    PrevisionSemanal."Tiene Base" := false;
                    PrevisionSemanal."Base AND" := 0;
                    PrevisionSemanal."Base DT" := 0;
                    PrevisionSemanal."Metodo Base AND" := PrevisionSemanal."Metodo Base AND"::None;
                    PrevisionSemanal."Metodo Base DT" := PrevisionSemanal."Metodo Base DT"::None;
                    PrevisionSemanal."Base Calculada El" := CalculadoEl;
                    PrevisionSemanal.Modify();
                end;
            until PrevisionSemanal.Next() = 0;

        TempPrevision.Reset();
        if not TempPrevision.FindSet() then
            exit;
        repeat
            if not PrevisionSemanal.Get(TempPrevision."No. Producto", TempPrevision.Anio, TempPrevision.Semana) then begin
                PrevisionSemanal.Init();
                PrevisionSemanal."No. Producto" := TempPrevision."No. Producto";
                PrevisionSemanal.Anio := TempPrevision.Anio;
                PrevisionSemanal.Semana := TempPrevision.Semana;
                PrevisionSemanal."Lunes Semana" := DWY2Date(1, TempPrevision.Semana, TempPrevision.Anio);
                PrevisionSemanal.Insert();
            end;
            PrevisionSemanal."Base AND" := TempPrevision."Base AND";
            PrevisionSemanal."Base DT" := TempPrevision."Base DT";
            PrevisionSemanal."Metodo Base AND" := TempPrevision."Metodo Base AND";
            PrevisionSemanal."Metodo Base DT" := TempPrevision."Metodo Base DT";
            PrevisionSemanal."Tiene Base" := true;
            PrevisionSemanal."Base Calculada El" := CalculadoEl;
            PrevisionSemanal.Modify();
        until TempPrevision.Next() = 0;
    end;

    #endregion
}
