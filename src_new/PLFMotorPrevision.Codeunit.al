namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;
using System.IO;
using System.Utilities;

/// <summary>
/// Motor de previsión: ventas propias de BC (sin las del cliente distribuidora) y ventas de la
/// distribuidora importadas de su Excel → nivel, tendencia y perfil por semana → base → ajustes →
/// PLF Prevision Semanal. Cada lado (venta propia y distribuidora) se calcula por separado.
/// Ejecutada por un usuario, pregunta antes de sustituir la previsión; desde la cola de proyectos
/// (sin interfaz), recalcula todo sin preguntar.
/// </summary>
codeunit 53001 "PLF Motor Prevision"
{
    trigger OnRun()
    var
        Mensaje: Text;
    begin
        if not GuiAllowed() then begin
            RecalcularTodo();
            exit;
        end;
        Mensaje := RecalcularConfirmando();
        if Mensaje <> '' then
            Message(Mensaje);
    end;

    var
        Configuracion: Record "PLF Configuracion";
        // Venta pasada por semana: «Base Propia» = venta propia, «Base DT» = venta de la distribuidora.
        // La línea con producto vacío es la suma de todos los productos del plan (el grupo).
        TempHistoria: Record "PLF Prevision Semanal" temporary;
        TempAjuste: Record "PLF Ajuste Prevision" temporary;
        Calendario: Codeunit "PLF Calendario";
        // Semana del año móvil (1..52) que da el peso a cada semana de los años previstos; 0 = peso medio.
        IndiceVentana: Dictionary of [Date, Integer];
        LunesHoy: Date;
        InicioHistoria: Date;
        AnioInicial: Integer;
        NumAnios: Integer;
        PesoMezcla: Decimal;
        // Perfil del grupo en el año móvil y su denominador en cada año previsto.
        RatioGrupo: array[52] of Decimal;
        NeutroGrupo: Decimal;
        DenGrupo: array[4] of Decimal;
        // Lado 1 = venta propia, lado 2 = distribuidora. Los prepara PrepararLado para cada producto.
        Ratio: array[2, 52] of Decimal;
        Vivida: array[2, 52] of Boolean;
        Neutro: array[2] of Decimal;
        Nivel: array[2] of Decimal;
        FactorTendencia: array[2] of Decimal;
        DenPropio: array[2, 4] of Decimal;
        DenMezcla: array[2, 4] of Decimal;
        SinHorizonteErr: Label 'No hay semanas que prever. Revise las semanas a planificar en la configuración del planificador de fábrica.';
        SeleccionarFicheroLbl: Label 'Seleccione el fichero Excel de la distribuidora';
        FiltroExcelTok: Label 'Excel (*.xlsx)|*.xlsx', Locked = true;
        HojaSalidasTok: Label 'Historico de salidas', Locked = true;
        HojaSalidasAliasTok: Label 'HistoricoSalidas', Locked = true;
        HojaEstadoTok: Label 'EstadoProductos', Locked = true;
        ColSemanaTok: Label 'CalendarYearWeek', Locked = true;
        ColProductoTok: Label 'Cod_prod_AND', Locked = true;
        ColSalidasTok: Label 'Salidas_DT', Locked = true;
        ColCodProductoTok: Label 'CodProdAND', Locked = true;
        ColCodDTTok: Label 'CodProdDT', Locked = true;
        ColEstadoTok: Label 'EstadoDT', Locked = true;
        EstadoAltaTok: Label 'alta', Locked = true;
        HojaNoEncontradaErr: Label 'El fichero no tiene la hoja «%1».', Comment = '%1 = nombre de la hoja';
        ColumnaNoEncontradaErr: Label 'La hoja «%1» no tiene la columna «%2».', Comment = '%1 = hoja, %2 = columna';
        SemanaInvalidaErr: Label 'Fila %1: la semana «%2» no es válida (AAAA-S). No se ha importado nada.', Comment = '%1 = fila, %2 = texto de la semana';
        CantidadInvalidaErr: Label 'Fila %1: la cantidad «%2» no es un número. No se ha importado nada.', Comment = '%1 = fila, %2 = texto de la cantidad';
        FilaRepetidaErr: Label 'Fila %1: el producto %2 en la semana %3 está repetido. No se ha importado nada.', Comment = '%1 = fila, %2 = producto, %3 = semana';
        SalidasImportadasMsg: Label 'Ventas de la distribuidora importadas: %1 filas. Filas de productos que no existen en BC: %2. Filas sin producto: %3. Filas de la semana en curso o futuras, no importadas: %4.\Recalcule la previsión para tenerlas en cuenta.', Comment = '%1 = filas importadas, %2 = filas de productos desconocidos, %3 = filas sin producto, %4 = filas omitidas';
        EstadoImportadoMsg: Label 'Estados de la distribuidora importados: %1 productos. Productos que no existen en BC: %2.\Recalcule la previsión para tenerlos en cuenta.', Comment = '%1 = productos importados, %2 = productos desconocidos';

    #region Recálculo

    /// <summary>
    /// Recalcula la previsión de todos los productos del plan en todas las semanas del horizonte y
    /// anota la fecha de cálculo en la configuración.
    /// </summary>
    procedure RecalcularTodo()
    var
        Producto: Record Item;
        PrevisionSemanal: Record "PLF Prevision Semanal";
        TempSemana: Record "PLF Plan Semanal" temporary;
        CalculoPlan: Codeunit "PLF Calculo Plan";
    begin
        Configuracion.LeerConfiguracion();
        CalculoPlan.ConstruirHorizontePrevision(TempSemana);
        if TempSemana.IsEmpty() then
            Error(SinHorizonteErr);
        LunesHoy := Calendario.LunesSemana(WorkDate());
        InicioHistoria := LunesHoy - 7 * Configuracion."Semanas Historia";
        PesoMezcla := Acotar(Configuracion."Peso Perfil Grupo", 0, 1);

        CargarHistoria();
        PrepararVentana(TempSemana);
        CargarAjustes();

        if not PrevisionSemanal.IsEmpty() then
            PrevisionSemanal.DeleteAll();
        Producto.PLFFiltrarUniverso();
        Producto.SetLoadFields("No.", "Tipo Familia");
        if Producto.FindSet() then
            repeat
                CalcularProducto(Producto."No.", Producto."Tipo Familia", TempSemana);
            until Producto.Next() = 0;

        Configuracion.Get();
        Configuracion."Prevision Calculada El" := CurrentDateTime();
        Configuracion.Modify();
    end;

    /// <summary>
    /// Pregunta y, si se acepta, recalcula la previsión. Devuelve el mensaje para el usuario, o
    /// vacío si no se ha recalculado.
    /// </summary>
    procedure RecalcularConfirmando(): Text
    var
        RecalcularQst: Label 'Se va a recalcular la previsión de todos los productos del plan con las ventas hasta la semana pasada y los ajustes vigentes.\\Sí: se sustituye la previsión actual. El plan de fabricación no cambia hasta que se recalcule.\No: la previsión se queda como está.\\¿Recalcular la previsión?';
        RecalculadaMsg: Label 'Previsión recalculada. Recalcule el plan de fabricación para tenerla en cuenta.';
    begin
        if not Confirm(RecalcularQst) then
            exit('');
        RecalcularTodo();
        exit(RecalculadaMsg);
    end;

    /// <summary>
    /// Venta semanal de los productos del plan desde el inicio de la historia hasta la semana
    /// anterior a la de hoy: la propia de los movimientos de producto (sin el cliente distribuidora)
    /// y la de la distribuidora importada. Las semanas negativas quedan a 0. Suma además el grupo.
    /// </summary>
    local procedure CargarHistoria()
    var
        Producto: Record Item;
        SalidaDT: Record "PLF Salida DT";
        VentasProducto: Query "PLF Ventas Producto";
        Lunes: Date;
        EnUniverso: Boolean;
    begin
        TempHistoria.Reset();
        TempHistoria.DeleteAll();

        VentasProducto.SetRange(Posting_Date, InicioHistoria, LunesHoy - 1);
        if Configuracion."Cliente DT" <> '' then
            VentasProducto.SetFilter(Source_No, '<>%1', Configuracion."Cliente DT");
        VentasProducto.Open();
        while VentasProducto.Read() do begin
            if VentasProducto.Item_No <> Producto."No." then begin
                Producto."No." := VentasProducto.Item_No;
                EnUniverso := Producto.PLFEnUniverso();
            end;
            if EnUniverso then
                SumarHistoria(VentasProducto.Item_No, Calendario.LunesSemana(VentasProducto.Posting_Date), -VentasProducto.Quantity, 0);
        end;
        VentasProducto.Close();
        TempHistoria.SetFilter("Base Propia", '<0');
        TempHistoria.ModifyAll("Base Propia", 0);
        TempHistoria.Reset();

        Clear(Producto);
        SalidaDT.SetRange(Lunes, InicioHistoria, LunesHoy - 1);
        SalidaDT.SetFilter(Cantidad, '>0');
        SalidaDT.SetLoadFields("No. Producto", Lunes, Cantidad);
        if SalidaDT.FindSet() then
            repeat
                if SalidaDT."No. Producto" <> Producto."No." then begin
                    Producto."No." := SalidaDT."No. Producto";
                    EnUniverso := Producto.PLFEnUniverso();
                end;
                if EnUniverso then
                    SumarHistoria(SalidaDT."No. Producto", SalidaDT.Lunes, 0, SalidaDT.Cantidad);
            until SalidaDT.Next() = 0;

        TempHistoria.SetCurrentKey(Lunes);
        Lunes := InicioHistoria;
        while Lunes < LunesHoy do begin
            TempHistoria.SetRange(Lunes, Lunes);
            TempHistoria.CalcSums("Base Propia", "Base DT");
            if TempHistoria."Base Propia" + TempHistoria."Base DT" > 0 then
                SumarHistoria('', Lunes, TempHistoria."Base Propia", TempHistoria."Base DT");
            Lunes += 7;
        end;
        TempHistoria.Reset();
    end;

    local procedure SumarHistoria(NoProducto: Code[20]; Lunes: Date; Propia: Decimal; DT: Decimal)
    begin
        if TempHistoria.Get(NoProducto, Lunes) then begin
            TempHistoria."Base Propia" += Propia;
            TempHistoria."Base DT" += DT;
            TempHistoria.Modify();
        end else begin
            TempHistoria.Init();
            TempHistoria."No. Producto" := NoProducto;
            TempHistoria.Lunes := Lunes;
            TempHistoria."Base Propia" := Propia;
            TempHistoria."Base DT" := DT;
            TempHistoria.Insert();
        end;
    end;

    /// <summary>
    /// Año móvil (las 52 semanas anteriores a la de hoy): la clave de perfil de cada semana y el
    /// perfil del grupo. Para cada semana de los años previstos, qué semana del año móvil le da el
    /// peso: la de su misma clave (semana ISO o semana de Pascua) o, si no está, la de su mismo
    /// número. Y el denominador del grupo de cada año.
    /// </summary>
    local procedure PrepararVentana(var TempSemana: Record "PLF Plan Semanal" temporary)
    var
        Claves: List of [Text];
        Numeros: List of [Integer];
        LunesVentana: Date;
        Lunes: Date;
        Suma: Decimal;
        Anio: Integer;
        Semana: Integer;
        Indice: Integer;
    begin
        for Indice := 1 to ArrayLen(RatioGrupo) do begin
            LunesVentana := LunesVentanaDe(Indice);
            Claves.Add(Calendario.ClavePerfil(LunesVentana));
            Numeros.Add(Date2DWY(LunesVentana, 2));
            RatioGrupo[Indice] := 0;
            if TempHistoria.Get('', LunesVentana) then
                RatioGrupo[Indice] := (TempHistoria."Base Propia" + TempHistoria."Base DT") / Calendario.DiasHabilesSemana(LunesVentana);
            Suma += RatioGrupo[Indice];
        end;
        NeutroGrupo := Suma / ArrayLen(RatioGrupo);

        Clear(IndiceVentana);
        Clear(DenGrupo);
        TempSemana.FindFirst();
        AnioInicial := Date2DWY(TempSemana.Lunes, 3);
        TempSemana.FindLast();
        NumAnios := Date2DWY(TempSemana.Lunes, 3) - AnioInicial + 1;
        for Anio := 1 to NumAnios do
            for Semana := 1 to Calendario.SemanasAnioIso(AnioInicial + Anio - 1) do begin
                Lunes := Calendario.LunesDeClave((AnioInicial + Anio - 1) * 100 + Semana);
                Indice := Claves.LastIndexOf(Calendario.ClavePerfil(Lunes));
                if Indice = 0 then
                    Indice := Numeros.LastIndexOf(Semana);
                IndiceVentana.Add(Lunes, Indice);
                DenGrupo[Anio] += PesoGrupo(Indice) * Calendario.DiasHabilesSemana(Lunes);
            end;
    end;

    local procedure LunesVentanaDe(Indice: Integer): Date
    begin
        exit(LunesHoy - 7 * (ArrayLen(RatioGrupo) - Indice + 1));
    end;

    local procedure CargarAjustes()
    var
        AjustePrevision: Record "PLF Ajuste Prevision";
    begin
        TempAjuste.Reset();
        TempAjuste.DeleteAll();
        if AjustePrevision.FindSet() then
            repeat
                TempAjuste := AjustePrevision;
                TempAjuste.Insert();
            until AjustePrevision.Next() = 0;
    end;

    #endregion

    #region Previsión de un producto

    /// <summary>
    /// Escribe la previsión del producto en cada semana del horizonte: base de cada lado, ajuste
    /// vigente y suma. El lado de la distribuidora es 0 si el producto no está de alta en ella.
    /// </summary>
    local procedure CalcularProducto(NoProducto: Code[20]; Familia: Code[20]; var TempSemana: Record "PLF Plan Semanal" temporary)
    var
        CorrespondenciaDT: Record "PLF Correspondencia DT";
        PrevisionSemanal: Record "PLF Prevision Semanal";
        DeAltaDT: Boolean;
        Ajustada: Boolean;
    begin
        DeAltaDT := CorrespondenciaDT.DeAltaEnDT(NoProducto);
        PrepararLado(1, NoProducto);
        if DeAltaDT then
            PrepararLado(2, NoProducto);
        TempSemana.FindSet();
        repeat
            PrevisionSemanal.Init();
            PrevisionSemanal."No. Producto" := NoProducto;
            PrevisionSemanal.Lunes := TempSemana.Lunes;
            PrevisionSemanal."Base Propia" := Base(1, TempSemana.Lunes);
            PrevisionSemanal."Prevision Propia" := Ajustar(1, NoProducto, Familia, TempSemana.Lunes, PrevisionSemanal."Base Propia", Ajustada);
            PrevisionSemanal."Tiene Ajuste" := Ajustada;
            if DeAltaDT then begin
                PrevisionSemanal."Base DT" := Base(2, TempSemana.Lunes);
                PrevisionSemanal."Prevision DT" := Ajustar(2, NoProducto, Familia, TempSemana.Lunes, PrevisionSemanal."Base DT", Ajustada);
                PrevisionSemanal."Tiene Ajuste" := PrevisionSemanal."Tiene Ajuste" or Ajustada;
            end;
            PrevisionSemanal.Prevision := PrevisionSemanal."Prevision Propia" + PrevisionSemanal."Prevision DT";
            PrevisionSemanal.Insert();
        until TempSemana.Next() = 0;
    end;

    /// <summary>
    /// Nivel, tendencia y perfil de un lado del producto. Nivel = venta de las últimas 52 semanas.
    /// Tendencia: G2 = últimas 52 / 52 anteriores y G1 = 52 anteriores / las 52 de antes, cada una
    /// solo si el producto ya vendía al empezar el bloque. Perfil: venta / días hábiles de cada
    /// semana del año móvil que el producto ha vivido; las no vividas toman el peso medio. Después,
    /// el denominador de la cuota de cada año previsto, propio y del grupo sin los ceros propios.
    /// </summary>
    local procedure PrepararLado(Lado: Integer; NoProducto: Code[20])
    var
        Arranque: Date;
        Lunes: Date;
        Suma: Decimal;
        Reciente: Decimal;
        Anterior: Decimal;
        Antiguo: Decimal;
        G1: Decimal;
        G2: Decimal;
        Vividas: Integer;
        Indice: Integer;
        Anio: Integer;
        Semana: Integer;
        TieneG1: Boolean;
        TieneG2: Boolean;
    begin
        TempHistoria.Reset();
        TempHistoria.SetRange("No. Producto", NoProducto);
        if Lado = 1 then
            TempHistoria.SetFilter("Base Propia", '>0')
        else
            TempHistoria.SetFilter("Base DT", '>0');
        Arranque := 0D;
        if TempHistoria.FindFirst() then
            Arranque := TempHistoria.Lunes;
        TempHistoria.SetRange("Base Propia");
        TempHistoria.SetRange("Base DT");

        Reciente := VentaEntre(Lado, LunesHoy - 364, LunesHoy - 1);
        Anterior := VentaEntre(Lado, LunesHoy - 728, LunesHoy - 365);
        Antiguo := VentaEntre(Lado, LunesHoy - 1092, LunesHoy - 729);
        Nivel[Lado] := Reciente;
        TieneG2 := BloqueVivido(Arranque, LunesHoy - 728) and (Anterior > 0);
        if TieneG2 then
            G2 := Reciente / Anterior;
        TieneG1 := BloqueVivido(Arranque, LunesHoy - 1092) and (Antiguo > 0);
        if TieneG1 then
            G1 := Anterior / Antiguo;
        FactorTendencia[Lado] := FactorDeTendencia(G1, TieneG1, G2, TieneG2);

        for Indice := 1 to ArrayLen(RatioGrupo) do begin
            Ratio[Lado, Indice] := 0;
            Vivida[Lado, Indice] := (Arranque <> 0D) and (LunesVentanaDe(Indice) >= Arranque);
        end;
        TempHistoria.SetRange(Lunes, LunesVentanaDe(1), LunesHoy - 1);
        if TempHistoria.FindSet() then
            repeat
                Indice := (TempHistoria.Lunes - LunesVentanaDe(1)) div 7 + 1;
                Ratio[Lado, Indice] := VentaLado(Lado) / Calendario.DiasHabilesSemana(TempHistoria.Lunes);
            until TempHistoria.Next() = 0;
        for Indice := 1 to ArrayLen(RatioGrupo) do
            if Vivida[Lado, Indice] then begin
                Suma += Ratio[Lado, Indice];
                Vividas += 1;
            end;
        Neutro[Lado] := 0;
        if Vividas > 0 then
            Neutro[Lado] := Suma / Vividas;

        for Anio := 1 to NumAnios do begin
            DenPropio[Lado, Anio] := 0;
            DenMezcla[Lado, Anio] := 0;
            for Semana := 1 to Calendario.SemanasAnioIso(AnioInicial + Anio - 1) do begin
                Lunes := Calendario.LunesDeClave((AnioInicial + Anio - 1) * 100 + Semana);
                Indice := IndiceVentana.Get(Lunes);
                DenPropio[Lado, Anio] += PesoProducto(Lado, Indice) * Calendario.DiasHabilesSemana(Lunes);
                if not CeroEstructural(Lado, Indice) then
                    DenMezcla[Lado, Anio] += PesoGrupo(Indice) * Calendario.DiasHabilesSemana(Lunes);
            end;
        end;
    end;

    local procedure VentaEntre(Lado: Integer; Desde: Date; Hasta: Date): Decimal
    begin
        TempHistoria.SetRange(Lunes, Desde, Hasta);
        TempHistoria.CalcSums("Base Propia", "Base DT");
        exit(VentaLado(Lado));
    end;

    local procedure VentaLado(Lado: Integer): Decimal
    begin
        if Lado = 1 then
            exit(TempHistoria."Base Propia");
        exit(TempHistoria."Base DT");
    end;

    local procedure BloqueVivido(Arranque: Date; InicioBloque: Date): Boolean
    begin
        exit((Arranque <> 0D) and (Arranque <= InicioBloque) and (InicioHistoria <= InicioBloque));
    end;

    /// <summary>
    /// Factor de tendencia: G = (G1 + 2·G2) / 3, o la que exista; acotar(1 + amortiguación·(G − 1),
    /// crecimiento mínimo, crecimiento máximo). Sin G1 ni G2, 1.
    /// </summary>
    local procedure FactorDeTendencia(G1: Decimal; TieneG1: Boolean; G2: Decimal; TieneG2: Boolean): Decimal
    var
        G: Decimal;
    begin
        case true of
            TieneG1 and TieneG2:
                G := (G1 + 2 * G2) / 3;
            TieneG2:
                G := G2;
            TieneG1:
                G := G1;
            else
                exit(1);
        end;
        exit(Acotar(1 + Configuracion."Amortiguacion Tendencia" * (G - 1), Configuracion."Crecimiento Minimo", Configuracion."Crecimiento Maximo"));
    end;

    /// <summary>
    /// Base del lado en la semana: nivel · tendencia · cuota de la semana, redondeada a 2
    /// decimales. La cuota es el peso propio de la semana por sus días hábiles entre el total del
    /// año, mezclada con el perfil del grupo salvo en un cero propio.
    /// </summary>
    local procedure Base(Lado: Integer; Lunes: Date): Decimal
    var
        Indice: Integer;
        Anio: Integer;
        Habiles: Decimal;
        Cuota: Decimal;
    begin
        Anio := Date2DWY(Lunes, 3) - AnioInicial + 1;
        if (Nivel[Lado] <= 0) or (DenPropio[Lado, Anio] <= 0) then
            exit(0);
        Indice := IndiceVentana.Get(Lunes);
        Habiles := Calendario.DiasHabilesSemana(Lunes);
        Cuota := PesoProducto(Lado, Indice) * Habiles / DenPropio[Lado, Anio];
        if (PesoMezcla > 0) and (DenMezcla[Lado, Anio] > 0) and not CeroEstructural(Lado, Indice) then
            Cuota := (1 - PesoMezcla) * Cuota + PesoMezcla * PesoGrupo(Indice) * Habiles / DenMezcla[Lado, Anio];
        exit(Round(Nivel[Lado] * FactorTendencia[Lado] * Cuota, 0.01));
    end;

    /// <summary>
    /// Aplica a la base del lado el ajuste vigente en la semana: la cantidad anual repartida con el
    /// perfil del grupo o la base por el factor, redondeado a 2 decimales.
    /// </summary>
    local procedure Ajustar(Lado: Integer; NoProducto: Code[20]; Familia: Code[20]; Lunes: Date; BaseLado: Decimal; var Ajustada: Boolean): Decimal
    var
        Anio: Integer;
    begin
        Ajustada := TempAjuste.BuscarVigente(NoProducto, Familia, Lunes, Lado = 2);
        if not Ajustada then
            exit(BaseLado);
        if TempAjuste."Cantidad Anual" <= 0 then
            exit(Round(BaseLado * TempAjuste.Factor, 0.01));
        Anio := Date2DWY(Lunes, 3) - AnioInicial + 1;
        if DenGrupo[Anio] <= 0 then
            exit(0);
        exit(Round(TempAjuste."Cantidad Anual" * PesoGrupo(IndiceVentana.Get(Lunes)) * Calendario.DiasHabilesSemana(Lunes) / DenGrupo[Anio], 0.01));
    end;

    local procedure PesoProducto(Lado: Integer; Indice: Integer): Decimal
    begin
        if Indice > 0 then
            if Vivida[Lado, Indice] then
                exit(Ratio[Lado, Indice]);
        exit(Neutro[Lado]);
    end;

    local procedure PesoGrupo(Indice: Integer): Decimal
    begin
        if Indice > 0 then
            exit(RatioGrupo[Indice]);
        exit(NeutroGrupo);
    end;

    /// <summary>
    /// Semana que el producto vivió sin vender: no se le mezcla el perfil del grupo.
    /// </summary>
    local procedure CeroEstructural(Lado: Integer; Indice: Integer): Boolean
    begin
        if Indice = 0 then
            exit(false);
        exit(Vivida[Lado, Indice] and (Ratio[Lado, Indice] = 0));
    end;

    local procedure Acotar(Valor: Decimal; Minimo: Decimal; Maximo: Decimal): Decimal
    begin
        if Valor < Minimo then
            exit(Minimo);
        if Valor > Maximo then
            exit(Maximo);
        exit(Valor);
    end;

    #endregion

    #region Excel de la distribuidora

    /// <summary>
    /// Pide el Excel de salidas de la distribuidora (hoja «Historico de salidas», columnas
    /// CalendarYearWeek, Cod_prod_AND y Salidas_DT) y guarda su venta por producto y semana ISO en
    /// PLF Salida DT. Cada semana del Excel se suma a la semana ISO de su primer día. Reemplaza las
    /// semanas que trae el fichero; la semana en curso y las futuras no se importan. Una semana mal
    /// escrita o una fila repetida rechazan el fichero entero.
    /// </summary>
    procedure ImportarSalidasDT()
    var
        TempExcel: Record "Excel Buffer" temporary;
        TempLeida: Record "PLF Salida DT" temporary;
        SalidaDT: Record "PLF Salida DT";
        Producto: Record Item;
        SemanaTexto: Text;
        CodProducto: Code[20];
        PrimerDia: Date;
        Desde: Date;
        Hasta: Date;
        ColSemana: Integer;
        ColProducto: Integer;
        ColCantidad: Integer;
        Fila: Integer;
        Importadas: Integer;
        Desconocidas: Integer;
        SinProducto: Integer;
        Omitidas: Integer;
        ExisteProducto: Boolean;
    begin
        if not AbrirHoja(TempExcel, HojaSalidasTok, HojaSalidasAliasTok) then
            exit;
        ColSemana := BuscarColumna(TempExcel, HojaSalidasTok, ColSemanaTok);
        ColProducto := BuscarColumna(TempExcel, HojaSalidasTok, ColProductoTok);
        ColCantidad := BuscarColumna(TempExcel, HojaSalidasTok, ColSalidasTok);
        LunesHoy := Calendario.LunesSemana(WorkDate());
        Desde := 0D;
        Hasta := 0D;

        // Cada fila del Excel se guarda por el primer día de su semana: así se detectan las repetidas.
        for Fila := 2 to UltimaFila(TempExcel) do begin
            CodProducto := CopyStr(ValorCelda(TempExcel, Fila, ColProducto), 1, MaxStrLen(CodProducto));
            SemanaTexto := ValorCelda(TempExcel, Fila, ColSemana);
            if CodProducto = '' then begin
                if SemanaTexto <> '' then
                    SinProducto += 1;
            end else begin
                if not PrimerDiaSemanaExcel(SemanaTexto, PrimerDia) then
                    Error(SemanaInvalidaErr, Fila, SemanaTexto);
                if TempLeida.Get(CodProducto, PrimerDia) then
                    Error(FilaRepetidaErr, Fila, CodProducto, SemanaTexto);
                TempLeida.Init();
                TempLeida."No. Producto" := CodProducto;
                TempLeida.Lunes := PrimerDia;
                TempLeida.Cantidad := LeerCantidad(ValorCelda(TempExcel, Fila, ColCantidad), Fila);
                TempLeida.Insert();
                if (Desde = 0D) or (PrimerDia < Desde) then
                    Desde := PrimerDia;
                if PrimerDia > Hasta then
                    Hasta := PrimerDia;
            end;
        end;
        if Desde = 0D then
            exit;

        Hasta := Calendario.LunesSemana(Hasta);
        if Hasta >= LunesHoy then
            Hasta := LunesHoy - 7;
        SalidaDT.SetRange(Lunes, Calendario.LunesSemana(Desde), Hasta);
        if not SalidaDT.IsEmpty() then
            SalidaDT.DeleteAll();

        Producto.SetLoadFields("No.");
        TempLeida.FindSet();
        repeat
            if TempLeida."No. Producto" <> Producto."No." then
                ExisteProducto := Producto.Get(TempLeida."No. Producto");
            case true of
                Calendario.LunesSemana(TempLeida.Lunes) >= LunesHoy:
                    Omitidas += 1;
                not ExisteProducto:
                    Desconocidas += 1;
                else begin
                    SalidaDT.Sumar(TempLeida."No. Producto", Calendario.LunesSemana(TempLeida.Lunes), TempLeida.Cantidad);
                    Importadas += 1;
                end;
            end;
        until TempLeida.Next() = 0;

        Message(SalidasImportadasMsg, Importadas, Desconocidas, SinProducto, Omitidas);
    end;

    /// <summary>
    /// Pide el Excel de productos de la distribuidora (hoja «EstadoProductos», columnas CodProdAND,
    /// CodProdDT y EstadoDT) y guarda en PLF Correspondencia DT su código y si están de alta. Añade o
    /// actualiza; no borra los productos que no vienen en el fichero.
    /// </summary>
    procedure ImportarEstadoDT()
    var
        TempExcel: Record "Excel Buffer" temporary;
        CorrespondenciaDT: Record "PLF Correspondencia DT";
        Producto: Record Item;
        CodProducto: Code[20];
        ColProducto: Integer;
        ColCodDT: Integer;
        ColEstado: Integer;
        Fila: Integer;
        Importados: Integer;
        Desconocidos: Integer;
    begin
        if not AbrirHoja(TempExcel, HojaEstadoTok, HojaEstadoTok) then
            exit;
        ColProducto := BuscarColumna(TempExcel, HojaEstadoTok, ColCodProductoTok);
        ColCodDT := BuscarColumna(TempExcel, HojaEstadoTok, ColCodDTTok);
        ColEstado := BuscarColumna(TempExcel, HojaEstadoTok, ColEstadoTok);
        Producto.SetLoadFields("No.");
        for Fila := 2 to UltimaFila(TempExcel) do begin
            CodProducto := CopyStr(ValorCelda(TempExcel, Fila, ColProducto), 1, MaxStrLen(CodProducto));
            if CodProducto <> '' then
                if Producto.Get(CodProducto) then begin
                    CorrespondenciaDT.Actualizar(CodProducto, ValorCelda(TempExcel, Fila, ColCodDT), ValorCelda(TempExcel, Fila, ColEstado).ToLower() = EstadoAltaTok);
                    Importados += 1;
                end else
                    Desconocidos += 1;
        end;
        Message(EstadoImportadoMsg, Importados, Desconocidos);
    end;

    /// <summary>
    /// Primer día de una semana del Excel de la distribuidora (AAAA-S): semanas de lunes a domingo
    /// cortadas por el año civil; la 1 va del 1 de enero al primer domingo. Cada una cae entera
    /// dentro de una semana ISO.
    /// </summary>
    local procedure PrimerDiaSemanaExcel(SemanaTexto: Text; var PrimerDia: Date): Boolean
    var
        Partes: List of [Text];
        Anio: Integer;
        Semana: Integer;
    begin
        Partes := SemanaTexto.Trim().Split('-');
        if Partes.Count() <> 2 then
            exit(false);
        if StrLen(Partes.Get(1)) <> 4 then
            exit(false);
        if not Evaluate(Anio, Partes.Get(1)) then
            exit(false);
        if not Evaluate(Semana, Partes.Get(2)) then
            exit(false);
        if (Anio < 1900) or (Semana < 1) then
            exit(false);
        PrimerDia := DMY2Date(1, 1, Anio);
        if Semana > 1 then
            PrimerDia := Calendario.LunesSemana(PrimerDia) + 7 * (Semana - 1);
        exit(PrimerDia <= DMY2Date(31, 12, Anio));
    end;

    local procedure LeerCantidad(Valor: Text; Fila: Integer): Decimal
    var
        Cantidad: Decimal;
    begin
        if Valor = '' then
            exit(0);
        if not Evaluate(Cantidad, Valor) then
            if not Evaluate(Cantidad, Valor, 9) then
                Error(CantidadInvalidaErr, Fila, Valor);
        if Cantidad < 0 then
            exit(0);
        exit(Cantidad);
    end;

    /// <summary>
    /// Pide el fichero y lee la hoja (o la de su otro nombre). Falso si se cancela.
    /// </summary>
    local procedure AbrirHoja(var TempExcel: Record "Excel Buffer" temporary; NombreHoja: Text; OtroNombre: Text): Boolean
    var
        Fichero: Codeunit "Temp Blob";
        FicheroEntrada: InStream;
        CopiaSalida: OutStream;
        NombreFichero: Text;
    begin
        if not UploadIntoStream(SeleccionarFicheroLbl, '', FiltroExcelTok, NombreFichero, FicheroEntrada) then
            exit(false);
        Fichero.CreateOutStream(CopiaSalida);
        CopyStream(CopiaSalida, FicheroEntrada);
        if not IntentarAbrirHoja(TempExcel, Fichero, NombreHoja) then
            if (OtroNombre = NombreHoja) or not IntentarAbrirHoja(TempExcel, Fichero, OtroNombre) then
                Error(HojaNoEncontradaErr, NombreHoja);
        TempExcel.ReadSheet();
        exit(true);
    end;

    [TryFunction]
    local procedure IntentarAbrirHoja(var TempExcel: Record "Excel Buffer" temporary; var Fichero: Codeunit "Temp Blob"; NombreHoja: Text)
    var
        HojaEntrada: InStream;
    begin
        Fichero.CreateInStream(HojaEntrada);
        TempExcel.OpenBookStream(HojaEntrada, NombreHoja);
    end;

    local procedure BuscarColumna(var TempExcel: Record "Excel Buffer" temporary; NombreHoja: Text; NombreColumna: Text): Integer
    begin
        TempExcel.Reset();
        TempExcel.SetRange("Row No.", 1);
        if TempExcel.FindSet() then
            repeat
                if TempExcel."Cell Value as Text".Trim().ToLower() = NombreColumna.ToLower() then
                    exit(TempExcel."Column No.");
            until TempExcel.Next() = 0;
        Error(ColumnaNoEncontradaErr, NombreHoja, NombreColumna);
    end;

    local procedure UltimaFila(var TempExcel: Record "Excel Buffer" temporary): Integer
    begin
        TempExcel.Reset();
        if TempExcel.FindLast() then
            exit(TempExcel."Row No.");
    end;

    local procedure ValorCelda(var TempExcel: Record "Excel Buffer" temporary; Fila: Integer; Columna: Integer): Text
    begin
        if TempExcel.Get(Fila, Columna) then
            exit(TempExcel."Cell Value as Text".Trim());
        exit('');
    end;

    #endregion
}
