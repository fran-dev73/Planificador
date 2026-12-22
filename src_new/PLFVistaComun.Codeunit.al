namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Lo común a las cuatro vistas del planificador: el sobre del JSON (hoy, último cálculo, aviso de
/// desactualizado, periodo y acciones) y el paso de fechas entre BC y la pantalla (aaaa-mm-dd).
/// </summary>
codeunit 53010 "PLF Vista Comun"
{
    var
        ElijaProductoErr: Label 'Elija primero un producto con un clic.';
        ElijaSemanaErr: Label 'Elija primero la semana con un clic en su casilla.';

    /// <summary>
    /// Sobre común de una vista: nombre, hoy, cuándo se calculó el plan, si está desactualizado, el
    /// periodo que se ve con el anterior y el siguiente, y una lista de acciones vacía.
    /// </summary>
    procedure Sobre(Vista: Text; Desde: Date; Hasta: Date; Anterior: Date; Siguiente: Date; Etiqueta: Text) Datos: JsonObject
    var
        Configuracion: Record "PLF Configuracion";
        CalculoPlan: Codeunit "PLF Calculo Plan";
        Periodo: JsonObject;
        Acciones: JsonArray;
    begin
        Configuracion.LeerConfiguracion();
        Periodo.Add('desde', TextoFecha(Desde));
        Periodo.Add('hasta', TextoFecha(Hasta));
        Periodo.Add('anterior', TextoFecha(Anterior));
        Periodo.Add('siguiente', TextoFecha(Siguiente));
        Periodo.Add('etiqueta', Etiqueta);
        Datos.Add('vista', Vista);
        Datos.Add('hoy', TextoFecha(WorkDate()));
        Datos.Add('calculadoEl', Format(Configuracion."Plan Calculado El", 0, 9));
        Datos.Add('desactualizado', CalculoPlan.Desactualizado());
        Datos.Add('periodo', Periodo);
        Datos.Add('acciones', Acciones);
    end;

    /// <summary>
    /// Sobre común de una vista que enseña una semana: la semana ISO de la fecha.
    /// </summary>
    procedure SobreSemana(Vista: Text; Fecha: Date): JsonObject
    var
        Calendario: Codeunit "PLF Calendario";
        Lunes: Date;
    begin
        Lunes := Calendario.LunesSemana(Fecha);
        exit(Sobre(Vista, Lunes, Lunes + 6, Lunes - 7, Lunes + 7, Calendario.EtiquetaSemana(Lunes)));
    end;

    /// <summary>
    /// Añade una acción a la barra de la vista. Con RequiereSeleccion, el botón solo se activa con un
    /// elemento elegido y su clave llega con la acción.
    /// </summary>
    procedure AnadirAccion(var Datos: JsonObject; Id: Text; Texto: Text; RequiereSeleccion: Boolean)
    var
        Accion: JsonObject;
        Token: JsonToken;
    begin
        Accion.Add('id', Id);
        Accion.Add('texto', Texto);
        Accion.Add('requiereSeleccion', RequiereSeleccion);
        Datos.Get('acciones', Token);
        Token.AsArray().Add(Accion);
    end;

    /// <summary>
    /// Fecha para la pantalla: aaaa-mm-dd; vacía si no hay fecha.
    /// </summary>
    procedure TextoFecha(Fecha: Date): Text
    begin
        if Fecha = 0D then
            exit('');
        exit(Format(Fecha, 0, 9));
    end;

    /// <summary>
    /// Fecha que llega de la pantalla (aaaa-mm-dd). Vacía o no válida: sin fecha (0D).
    /// </summary>
    procedure LeerFecha(Texto: Text): Date
    var
        Fecha: Date;
    begin
        if Texto = '' then
            exit(0D);
        if not Evaluate(Fecha, Texto, 9) then
            exit(0D);
        exit(Fecha);
    end;

    /// <summary>
    /// Sobre común de una vista que enseña el horizonte del plan por semanas: el periodo es la semana
    /// de la fecha (el foco, dentro del horizonte), anterior y siguiente mueven el foco una semana y
    /// «semanas» lleva todas las semanas del horizonte con su temporada.
    /// </summary>
    procedure SobreHorizonte(Vista: Text; Fecha: Date) Datos: JsonObject
    var
        TempHorizonte: Record "PLF Plan Semanal" temporary;
        CalculoPlan: Codeunit "PLF Calculo Plan";
        Calendario: Codeunit "PLF Calendario";
        Semana: JsonObject;
        Semanas: JsonArray;
        Primero: Date;
        Ultimo: Date;
        Foco: Date;
        Anterior: Date;
        Siguiente: Date;
    begin
        CalculoPlan.ConstruirHorizonte(TempHorizonte);
        Foco := Calendario.LunesSemana(Fecha);
        if TempHorizonte.FindFirst() then begin
            Primero := TempHorizonte.Lunes;
            TempHorizonte.FindLast();
            Ultimo := TempHorizonte.Lunes;
            if Foco < Primero then
                Foco := Primero;
            if Foco > Ultimo then
                Foco := Ultimo;
            if Foco > Primero then
                Anterior := Foco - 7;
            if Foco < Ultimo then
                Siguiente := Foco + 7;
        end;
        Datos := Sobre(Vista, Foco, Foco + 6, Anterior, Siguiente, Calendario.EtiquetaSemana(Foco));
        if TempHorizonte.FindSet() then
            repeat
                Clear(Semana);
                Semana.Add('lunes', TextoFecha(TempHorizonte.Lunes));
                Semana.Add('etiqueta', Calendario.EtiquetaSemana(TempHorizonte.Lunes));
                Semana.Add('temporada', TextoTemporada(TempHorizonte.Temporada));
                Semanas.Add(Semana);
            until TempHorizonte.Next() = 0;
        Datos.Add('semanas', Semanas);
    end;

    /// <summary>
    /// Lee la clave producto|lunes que manda la pantalla. Sin producto, o sin semana si se exige, da
    /// error. El lunes se pasa al lunes de su semana.
    /// </summary>
    procedure LeerClave(Clave: Text; ExigirSemana: Boolean; var NoProducto: Code[20]; var Lunes: Date)
    var
        Calendario: Codeunit "PLF Calendario";
        Partes: List of [Text];
    begin
        Partes := Clave.Split('|');
        NoProducto := CopyStr(Partes.Get(1), 1, MaxStrLen(NoProducto));
        Lunes := 0D;
        if Partes.Count() > 1 then
            Lunes := LeerFecha(Partes.Get(2));
        if NoProducto = '' then
            Error(ElijaProductoErr);
        if Lunes <> 0D then
            Lunes := Calendario.LunesSemana(Lunes);
        if ExigirSemana and (Lunes = 0D) then
            Error(ElijaSemanaErr);
    end;

    local procedure TextoTemporada(Temporada: Enum "PLF Temporada"): Text
    begin
        if Temporada = Temporada::Alta then
            exit('alta');
        exit('baja');
    end;
}
