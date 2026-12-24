namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Foundation.Calendar;
using Microsoft.Foundation.Company;
using Microsoft.Inventory.Location;

/// <summary>
/// Semanas ISO, días laborables (calendario de BC: el del almacén de la configuración o, si no tiene,
/// el de la empresa, como los plazos de BC), semanas del perfil de la previsión
/// (días hábiles, Pascua y clave de perfil), líneas de embotellado (PLF Linea) y los minutos que
/// tienen cada día (de la configuración, iguales para todas). Guarda en memoria lo leído: conviene usar una sola instancia por cálculo.
/// </summary>
codeunit 53000 "PLF Calendario"
{
    var
        Configuracion: Record "PLF Configuracion";
        CambioCalendario: Record "Customized Calendar Change";
        GestionCalendario: Codeunit "Calendar Management";
        HabilesCache: Dictionary of [Date, Decimal];
        LaborableCache: Dictionary of [Date, Boolean];
        MinutosCache: Dictionary of [Date, Integer];
        CodCalendarioBase: Code[10];
        CalendarioLeido: Boolean;
        ConfiguracionLeida: Boolean;

    #region Semanas

    /// <summary>
    /// Lunes de la semana de una fecha. Sin fecha, sin lunes.
    /// </summary>
    procedure LunesSemana(Fecha: Date): Date
    begin
        if Fecha = 0D then
            exit(0D);
        exit(Fecha - Date2DWY(Fecha, 1) + 1);
    end;

    /// <summary>
    /// Clave de la semana ISO de una fecha: año ISO · 100 + semana.
    /// </summary>
    procedure ClaveSemana(Fecha: Date): Integer
    begin
        exit(Date2DWY(Fecha, 3) * 100 + Date2DWY(Fecha, 2));
    end;

    /// <summary>
    /// Lunes de la semana de una clave año ISO · 100 + semana.
    /// </summary>
    procedure LunesDeClave(Clave: Integer): Date
    begin
        exit(DWY2Date(1, Clave mod 100, Clave div 100));
    end;

    /// <summary>
    /// Semanas del año ISO (52 o 53): la del 28 de diciembre, que siempre cae en la última.
    /// </summary>
    procedure SemanasAnioIso(Anio: Integer): Integer
    begin
        exit(Date2DWY(DMY2Date(28, 12, Anio), 2));
    end;

    /// <summary>
    /// Etiqueta de la semana ISO de una fecha, como «2026-W52».
    /// </summary>
    procedure EtiquetaSemana(Fecha: Date): Text
    var
        EtiquetaSemanaTok: Label '%1-W%2', Comment = '%1 = año ISO, %2 = semana con dos cifras', Locked = true;
    begin
        exit(StrSubstNo(EtiquetaSemanaTok, Date2DWY(Fecha, 3), Format(Date2DWY(Fecha, 2), 2, '<Integer,2><Filler Character,0>')));
    end;

    #endregion

    #region Días laborables

    /// <summary>
    /// Si el día se trabaja según el calendario base de BC y sus cambios: el del almacén de la
    /// configuración si tiene; si no, el de la empresa. Sin calendario base, como en BC, todos los
    /// días son laborables. Se guarda por día: BC recorre todos los cambios del calendario en cada
    /// consulta.
    /// </summary>
    procedure EsLaborable(Fecha: Date) Laborable: Boolean
    begin
        if LaborableCache.Get(Fecha, Laborable) then
            exit;
        LeerCalendario();
        Laborable := (CodCalendarioBase = '') or not GestionCalendario.IsNonworkingDay(Fecha, CambioCalendario);
        LaborableCache.Add(Fecha, Laborable);
    end;

    /// <summary>
    /// Qué calendario usa, para enseñarlo en pantalla. Devuelve si hay calendario base; sin él, BC
    /// toma todos los días como laborables.
    /// </summary>
    procedure OrigenCalendario(var Texto: Text): Boolean
    var
        CalendarioAlmacenTxt: Label 'Calendario base %1 del almacén %2.', Comment = '%1 = calendario base, %2 = almacén';
        CalendarioEmpresaTxt: Label 'Calendario base %1 de Información de empresa (el almacén %2 no tiene).', Comment = '%1 = calendario base, %2 = almacén';
        SinCalendarioTxt: Label 'Ni el almacén %1 ni Información de empresa tienen calendario base: todos los días cuentan como laborables.', Comment = '%1 = almacén';
    begin
        LeerCalendario();
        case true of
            CodCalendarioBase = '':
                Texto := StrSubstNo(SinCalendarioTxt, Configuracion.Almacen);
            CambioCalendario."Source Type" = CambioCalendario."Source Type"::Location:
                Texto := StrSubstNo(CalendarioAlmacenTxt, CodCalendarioBase, Configuracion.Almacen);
            else
                Texto := StrSubstNo(CalendarioEmpresaTxt, CodCalendarioBase, Configuracion.Almacen);
        end;
        exit(CodCalendarioBase <> '');
    end;

    /// <summary>
    /// El primer día laborable después de la fecha. Si no hay ninguno en un año, el día siguiente.
    /// </summary>
    procedure SiguienteLaborable(Fecha: Date): Date
    var
        Dia: Date;
    begin
        for Dia := Fecha + 1 to CalcDate('<+1Y>', Fecha) do
            if EsLaborable(Dia) then
                exit(Dia);
        exit(Fecha + 1);
    end;

    /// <summary>
    /// La fecha si es laborable; si no, el laborable anterior más cercano en las dos semanas previas.
    /// Si no hay ninguno, la misma fecha (el calendario estaría mal y no se desplaza).
    /// </summary>
    procedure AnteriorOIgualLaborable(Fecha: Date): Date
    var
        Dia: Date;
    begin
        for Dia := Fecha downto Fecha - 14 do
            if EsLaborable(Dia) then
                exit(Dia);
        exit(Fecha);
    end;

    /// <summary>
    /// El último día laborable de la semana de la fecha. Sin laborables, el lunes.
    /// </summary>
    procedure UltimoLaborableSemana(Fecha: Date): Date
    var
        Lunes: Date;
        Dia: Date;
    begin
        Lunes := LunesSemana(Fecha);
        for Dia := Lunes + 6 downto Lunes do
            if EsLaborable(Dia) then
                exit(Dia);
        exit(Lunes);
    end;

    /// <summary>
    /// Días laborables de la semana del lunes dado, como mínimo 1 para poder repartir por ellos.
    /// Se guarda por semana.
    /// </summary>
    procedure DiasHabilesSemana(Lunes: Date): Decimal
    var
        Habiles: Decimal;
        Dia: Date;
    begin
        if HabilesCache.Get(Lunes, Habiles) then
            exit(Habiles);
        for Dia := Lunes to Lunes + 6 do
            if EsLaborable(Dia) then
                Habiles += 1;
        if Habiles < 1 then
            Habiles := 1;
        HabilesCache.Add(Lunes, Habiles);
        exit(Habiles);
    end;

    local procedure LeerCalendario()
    var
        InformacionEmpresa: Record "Company Information";
        Almacen: Record Location;
    begin
        if CalendarioLeido then
            exit;
        CalendarioLeido := true;
        LeerConfiguracion();
        Almacen.SetLoadFields("Base Calendar Code");
        if Almacen.Get(Configuracion.Almacen) then
            if Almacen."Base Calendar Code" <> '' then begin
                CodCalendarioBase := Almacen."Base Calendar Code";
                GestionCalendario.SetSource(Almacen, CambioCalendario);
                exit;
            end;
        InformacionEmpresa.SetLoadFields("Base Calendar Code");
        if InformacionEmpresa.Get() then
            CodCalendarioBase := InformacionEmpresa."Base Calendar Code";
        if CodCalendarioBase <> '' then
            GestionCalendario.SetSource(InformacionEmpresa, CambioCalendario);
    end;

    #endregion

    #region Perfil de la previsión

    /// <summary>
    /// Clave de perfil de la semana del lunes dado: pK si está a K semanas de la de Pascua dentro
    /// de las semanas de Pascua de la configuración; wN (semana ISO) en otro caso. Así la Pascua
    /// pesa igual aunque cambie de semana cada año.
    /// </summary>
    procedure ClavePerfil(Lunes: Date): Text
    var
        Anio: Integer;
        Semana: Integer;
        Desfase: Integer;
    begin
        LeerConfiguracion();
        Anio := Date2DWY(Lunes, 3);
        Semana := Date2DWY(Lunes, 2);
        Desfase := Semana - Date2DWY(DomingoPascua(Anio), 2);
        if (Desfase >= -Configuracion."Semanas Antes Pascua") and (Desfase <= Configuracion."Semanas Despues Pascua") then
            exit('p' + Format(Desfase));
        exit('w' + Format(Semana));
    end;

    /// <summary>
    /// Domingo de Pascua (algoritmo de Gauss para el calendario gregoriano). BC no lo trae.
    /// </summary>
    local procedure DomingoPascua(Anio: Integer): Date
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
        A := Anio mod 19;
        B := Anio div 100;
        C := Anio mod 100;
        D := B div 4;
        E := B mod 4;
        F := (B + 8) div 25;
        G := (B - F + 1) div 3;
        H := (19 * A + B - D - G + 15) mod 30;
        I := C div 4;
        K := C mod 4;
        L := (32 + 2 * E + 2 * I - H - K) mod 7;
        M := (A + 11 * H + 22 * L) div 451;
        exit(DMY2Date((H + L - 7 * M + 114) mod 31 + 1, (H + L - 7 * M + 114) div 31, Anio));
    end;

    #endregion

    #region Líneas de embotellado

    /// <summary>
    /// Las líneas de embotellado no bloqueadas, por código.
    /// </summary>
    procedure Lineas(var ListaLineas: List of [Code[20]])
    var
        Linea: Record "PLF Linea";
    begin
        Clear(ListaLineas);
        Linea.SetRange(Bloqueada, false);
        Linea.SetLoadFields(Codigo);
        if Linea.FindSet() then
            repeat
                ListaLineas.Add(Linea.Codigo);
            until Linea.Next() = 0;
    end;

    /// <summary>
    /// Minutos que se pueden fabricar en cada línea un día, iguales para todas: los minutos de ese día
    /// de la semana de la configuración × % de capacidad útil, redondeado hacia abajo. 0 si el
    /// calendario dice que no se trabaja. Si se trabaja pero ese día de la semana tiene 0 minutos y el
    /// calendario lo abre para esa fecha (un sábado que se trabaja), la media de lunes a viernes.
    /// </summary>
    procedure MinutosDia(Fecha: Date): Integer
    var
        Minutos: Integer;
    begin
        if MinutosCache.Get(Fecha, Minutos) then
            exit(Minutos);
        if EsLaborable(Fecha) then begin
            LeerConfiguracion();
            Minutos := Configuracion.MinutosDiaSemana(Date2DWY(Fecha, 1));
            if (Minutos = 0) and AbiertoEnFecha(Fecha) then
                Minutos := Configuracion.MinutosMediaLunesViernes();
            Minutos := Round(Minutos * Configuracion."% Capacidad Util" / 100, 1, '<');
        end;
        MinutosCache.Add(Fecha, Minutos);
        exit(Minutos);
    end;

    /// <summary>
    /// Si el calendario base tiene, para esa fecha concreta (sin repetición), un cambio que la marca
    /// como laborable: en el del almacén o la empresa (calendario personalizado) o en el propio
    /// calendario base.
    /// </summary>
    local procedure AbiertoEnFecha(Fecha: Date): Boolean
    var
        CambioPersonalizado: Record "Customized Calendar Change";
        CambioBase: Record "Base Calendar Change";
    begin
        LeerCalendario();
        if CodCalendarioBase = '' then
            exit(false);
        CambioPersonalizado.SetRange("Source Type", CambioCalendario."Source Type");
        CambioPersonalizado.SetRange("Source Code", CambioCalendario."Source Code");
        CambioPersonalizado.SetRange("Base Calendar Code", CodCalendarioBase);
        CambioPersonalizado.SetRange("Recurring System", CambioPersonalizado."Recurring System"::" ");
        CambioPersonalizado.SetRange(Date, Fecha);
        CambioPersonalizado.SetRange(Nonworking, false);
        if not CambioPersonalizado.IsEmpty() then
            exit(true);
        CambioBase.SetRange("Base Calendar Code", CodCalendarioBase);
        CambioBase.SetRange("Recurring System", CambioBase."Recurring System"::" ");
        CambioBase.SetRange(Date, Fecha);
        CambioBase.SetRange(Nonworking, false);
        exit(not CambioBase.IsEmpty());
    end;

    #endregion

    local procedure LeerConfiguracion()
    begin
        if ConfiguracionLeida then
            exit;
        Configuracion.LeerConfiguracion();
        ConfiguracionLeida := true;
    end;
}
