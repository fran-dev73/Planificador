namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;
using Microsoft.Foundation.Calendar;
using Microsoft.Foundation.Company;
using Microsoft.Projects.Resources.Resource;

/// <summary>
/// Semanas ISO, días laborables (calendario base de la empresa), semanas del perfil de la previsión
/// (días hábiles, Pascua y clave de perfil) y líneas de embotellado (recursos de BC) con sus
/// minutos de cada día. Guarda en memoria lo leído: conviene usar una sola instancia por cálculo.
/// </summary>
codeunit 53000 "PLF Calendario"
{
    var
        Configuracion: Record "PLF Configuracion";
        CambioCalendario: Record "Customized Calendar Change";
        GestionCalendario: Codeunit "Calendar Management";
        HabilesCache: Dictionary of [Date, Decimal];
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
    /// Si el día se trabaja según el calendario base de la empresa y sus cambios. Sin calendario
    /// base, como en BC, todos los días son laborables.
    /// </summary>
    procedure EsLaborable(Fecha: Date): Boolean
    begin
        LeerCalendario();
        if CodCalendarioBase = '' then
            exit(true);
        exit(not GestionCalendario.IsNonworkingDay(Fecha, CambioCalendario));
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
    begin
        if CalendarioLeido then
            exit;
        InformacionEmpresa.SetLoadFields("Base Calendar Code");
        if InformacionEmpresa.Get() then
            CodCalendarioBase := InformacionEmpresa."Base Calendar Code";
        if CodCalendarioBase <> '' then
            GestionCalendario.SetSource(InformacionEmpresa, CambioCalendario);
        CalendarioLeido := true;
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
    /// Las líneas de embotellado: recursos de tipo máquina, no bloqueados, del grupo de recursos de
    /// la configuración, por código. Da error si un código no cabe en la línea de fabricación del
    /// pedido de ensamblado.
    /// </summary>
    procedure Lineas(var ListaLineas: List of [Code[20]])
    var
        Recurso: Record Resource;
        CabEnsamblado: Record "Assembly Header";
        LineaLargaErr: Label 'El recurso %1 tiene más de %2 caracteres y no cabe en la línea de fabricación del pedido de ensamblado. Use un código más corto para las líneas de embotellado.', Comment = '%1 = código del recurso, %2 = longitud máxima';
    begin
        Clear(ListaLineas);
        LeerConfiguracion();
        Configuracion.TestField("Grupo Recursos Lineas");
        Recurso.SetRange(Type, Recurso.Type::Machine);
        Recurso.SetRange("Resource Group No.", Configuracion."Grupo Recursos Lineas");
        Recurso.SetRange(Blocked, false);
        Recurso.SetLoadFields("No.");
        if Recurso.FindSet() then
            repeat
                if StrLen(Recurso."No.") > MaxStrLen(CabEnsamblado."Linea Fabricacion") then
                    Error(LineaLargaErr, Recurso."No.", MaxStrLen(CabEnsamblado."Linea Fabricacion"));
                ListaLineas.Add(Recurso."No.");
            until Recurso.Next() = 0;
    end;

    /// <summary>
    /// Minutos que se pueden fabricar en una línea un día: capacidad del recurso ese día (horas)
    /// × 60 × % de capacidad útil de la configuración, redondeado hacia abajo. 0 si el día no es
    /// laborable en el calendario de la empresa o la línea no existe.
    /// </summary>
    procedure MinutosLinea(Linea: Code[20]; Fecha: Date): Integer
    var
        Recurso: Record Resource;
    begin
        if not EsLaborable(Fecha) then
            exit(0);
        LeerConfiguracion();
        Recurso.SetLoadFields("No.");
        if not Recurso.Get(Linea) then
            exit(0);
        Recurso.SetRange("Date Filter", Fecha);
        Recurso.CalcFields(Capacity);
        if Recurso.Capacity <= 0 then
            exit(0);
        exit(Round(Recurso.Capacity * 60 * Configuracion."% Capacidad Util" / 100, 1, '<'));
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
