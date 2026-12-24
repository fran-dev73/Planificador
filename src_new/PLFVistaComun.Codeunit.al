namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Lo común a las cuatro vistas del planificador: el sobre del JSON (hoy, último cálculo, aviso de
/// desactualizado, periodo y acciones), el paso de fechas entre BC y la pantalla (aaaa-mm-dd) y el
/// de los valores de enum: en la pantalla cada valor es su nombre en minúsculas, sin espacios ni
/// signos (PLF Estado Material "Sin LM" es «sinlm»).
/// </summary>
codeunit 53010 "PLF Vista Comun"
{
    var
        ElijaProductoErr: Label 'Elija primero un producto con un clic.';
        ElijaSemanaErr: Label 'Elija primero la semana con un clic en su casilla.';
        AccionDesconocidaErr: Label 'La acción %1 no existe en el planificador.', Comment = '%1 = identificador de la acción';
        SignosTok: Label ' .-_/()', Locked = true;

    /// <summary>
    /// Sobre común de una vista: nombre, hoy, cuándo se calculó el plan, si está desactualizado, el
    /// periodo que se ve con el anterior y el siguiente, y una lista de acciones vacía.
    /// </summary>
    procedure Sobre(Vista: Enum "PLF Vista"; Desde: Date; Hasta: Date; Anterior: Date; Siguiente: Date; Etiqueta: Text) Datos: JsonObject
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
        Datos.Add('vista', Identificador(Vista));
        Datos.Add('hoy', TextoFecha(WorkDate()));
        Datos.Add('calculadoEl', Format(Configuracion."Plan Calculado El", 0, 9));
        Datos.Add('desactualizado', CalculoPlan.Desactualizado());
        Datos.Add('periodo', Periodo);
        Datos.Add('acciones', Acciones);
    end;

    /// <summary>
    /// Sobre común de una vista que enseña una semana: la semana ISO de la fecha.
    /// </summary>
    procedure SobreSemana(Vista: Enum "PLF Vista"; Fecha: Date): JsonObject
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
    procedure AnadirAccion(var Datos: JsonObject; Accion: Enum "PLF Accion Vista"; Texto: Text; RequiereSeleccion: Boolean)
    var
        AccionJson: JsonObject;
        Token: JsonToken;
    begin
        AccionJson.Add('id', Identificador(Accion));
        AccionJson.Add('texto', Texto);
        AccionJson.Add('requiereSeleccion', RequiereSeleccion);
        Datos.Get('acciones', Token);
        Token.AsArray().Add(AccionJson);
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
    /// «semanas» lleva todas las semanas del horizonte con su temporada. En Insumos, el horizonte es
    /// el de sus semanas de la configuración.
    /// </summary>
    procedure SobreHorizonte(Vista: Enum "PLF Vista"; Fecha: Date) Datos: JsonObject
    var
        PrimerLunesVisto: Date;
        UltimoLunesVisto: Date;
    begin
        Datos := SobreHorizonte(Vista, Fecha, 0, PrimerLunesVisto, UltimoLunesVisto);
    end;

    /// <summary>
    /// Como SobreHorizonte, pero «semanas» lleva solo NumSemanas semanas (0 = todas) desde el foco, o
    /// las últimas del horizonte si no caben; devuelve la primera y la última que van.
    /// </summary>
    procedure SobreHorizonte(Vista: Enum "PLF Vista"; Fecha: Date; NumSemanas: Integer; var PrimerLunesVisto: Date; var UltimoLunesVisto: Date) Datos: JsonObject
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
        if Vista = Vista::Insumos then
            CalculoPlan.ConstruirHorizonteInsumos(TempHorizonte)
        else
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
        PrimerLunesVisto := Primero;
        UltimoLunesVisto := Ultimo;
        if NumSemanas > 0 then begin
            PrimerLunesVisto := Foco;
            if PrimerLunesVisto + 7 * (NumSemanas - 1) > Ultimo then
                PrimerLunesVisto := Ultimo - 7 * (NumSemanas - 1);
            if PrimerLunesVisto < Primero then
                PrimerLunesVisto := Primero;
            UltimoLunesVisto := PrimerLunesVisto + 7 * (NumSemanas - 1);
            if UltimoLunesVisto > Ultimo then
                UltimoLunesVisto := Ultimo;
        end;
        TempHorizonte.SetRange(Lunes, PrimerLunesVisto, UltimoLunesVisto);
        if TempHorizonte.FindSet() then
            repeat
                Clear(Semana);
                Semana.Add('lunes', TextoFecha(TempHorizonte.Lunes));
                Semana.Add('etiqueta', Calendario.EtiquetaSemana(TempHorizonte.Lunes));
                Semana.Add('temporada', Identificador(TempHorizonte.Temporada));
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

    #region Valores de enum en la pantalla

    procedure Identificador(Valor: Enum "PLF Vista"): Text
    begin
        exit(IdentificadorValor(Valor.AsInteger(), Valor.Names(), Valor.Ordinals()));
    end;

    procedure Identificador(Valor: Enum "PLF Accion Vista"): Text
    begin
        exit(IdentificadorValor(Valor.AsInteger(), Valor.Names(), Valor.Ordinals()));
    end;

    procedure Identificador(Valor: Enum "PLF Tipo Fabricacion"): Text
    begin
        exit(IdentificadorValor(Valor.AsInteger(), Valor.Names(), Valor.Ordinals()));
    end;

    procedure Identificador(Valor: Enum "PLF Origen Fabricacion"): Text
    begin
        exit(IdentificadorValor(Valor.AsInteger(), Valor.Names(), Valor.Ordinals()));
    end;

    procedure Identificador(Valor: Enum "PLF Estado Material"): Text
    begin
        exit(IdentificadorValor(Valor.AsInteger(), Valor.Names(), Valor.Ordinals()));
    end;

    procedure Identificador(Valor: Enum "PLF Estado Granel"): Text
    begin
        exit(IdentificadorValor(Valor.AsInteger(), Valor.Names(), Valor.Ordinals()));
    end;

    procedure Identificador(Valor: Enum "PLF Politica Plan"): Text
    begin
        exit(IdentificadorValor(Valor.AsInteger(), Valor.Names(), Valor.Ordinals()));
    end;

    procedure Identificador(Valor: Enum "PLF Temporada"): Text
    begin
        exit(IdentificadorValor(Valor.AsInteger(), Valor.Names(), Valor.Ordinals()));
    end;

    procedure Identificador(Valor: Enum "PLF Tipo Mensaje"): Text
    begin
        exit(IdentificadorValor(Valor.AsInteger(), Valor.Names(), Valor.Ordinals()));
    end;

    /// <summary>
    /// Pestaña que llega de la pantalla. Si no se conoce, la del plan.
    /// </summary>
    procedure LeerVista(Texto: Text) Vista: Enum "PLF Vista"
    var
        Ordinal: Integer;
    begin
        if LeerIdentificador(Texto, Vista.Names(), Vista.Ordinals(), Ordinal) then
            exit(Enum::"PLF Vista".FromInteger(Ordinal));
        exit(Vista::Plan);
    end;

    /// <summary>
    /// Si la acción solo consulta (por qué, detalle de material, abrir): no cambia datos, así que la
    /// pestaña no se vuelve a montar.
    /// </summary>
    procedure SoloConsulta(Accion: Enum "PLF Accion Vista"): Boolean
    begin
        exit(Accion in [Accion::PorQue, Accion::Abrir, Accion::DetalleMaterial, Accion::Detalle, Accion::AbrirCompras, Accion::AbrirPedidos, Accion::SinColocar]);
    end;

    /// <summary>
    /// Acción que llega de la pantalla. Da error si no se conoce.
    /// </summary>
    procedure LeerAccion(Texto: Text) Accion: Enum "PLF Accion Vista"
    var
        Ordinal: Integer;
    begin
        if not LeerIdentificador(Texto, Accion.Names(), Accion.Ordinals(), Ordinal) then
            Error(AccionDesconocidaErr, Texto);
        exit(Enum::"PLF Accion Vista".FromInteger(Ordinal));
    end;

    local procedure IdentificadorValor(Ordinal: Integer; Nombres: List of [Text]; Ordinales: List of [Integer]): Text
    begin
        exit(IdentificadorNombre(Nombres.Get(Ordinales.IndexOf(Ordinal))));
    end;

    local procedure LeerIdentificador(Texto: Text; Nombres: List of [Text]; Ordinales: List of [Integer]; var Ordinal: Integer): Boolean
    var
        Indice: Integer;
    begin
        for Indice := 1 to Nombres.Count() do
            if IdentificadorNombre(Nombres.Get(Indice)) = Texto then begin
                Ordinal := Ordinales.Get(Indice);
                exit(true);
            end;
        exit(false);
    end;

    local procedure IdentificadorNombre(Nombre: Text): Text
    begin
        exit(DelChr(Nombre, '=', SignosTok).ToLower());
    end;

    #endregion
}
