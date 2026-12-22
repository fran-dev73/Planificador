namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Motor de secuenciación, sin lecturas ni escrituras en la base de datos: puntuación de cada
/// fabricación, minutos que ocupa, coste de cada hueco y colocación en líneas y días. Lo usa
/// PLF Gestion Secuenciacion, que le da los grupos y los huecos.
/// </summary>
codeunit 53003 "PLF Secuenciador"
{
    /// <summary>
    /// Puntúa cada fabricación y las coloca de mayor a menor puntuación (a igual puntuación, por
    /// orden de entrada) en el hueco de menor coste de su línea. Cada fabricación trae su línea
    /// (la del formato) y sus minutos; sale con el estado y, si se coloca, con el día y el orden.
    /// </summary>
    procedure Secuenciar(var TempFabricacion: Record "PLF Fabricacion" temporary; var TempHueco: Record "PLF Hueco Linea" temporary; Configuracion: Record "PLF Configuracion")
    begin
        TempFabricacion.Reset();
        if TempFabricacion.FindSet() then
            repeat
                TempFabricacion.Puntuacion := CalcularPuntuacion(TempFabricacion, Configuracion);
                TempFabricacion.Modify();
            until TempFabricacion.Next() = 0;

        TempFabricacion.SetCurrentKey(Puntuacion, "No. Mov.");
        TempFabricacion.SetAscending(Puntuacion, false);
        if TempFabricacion.FindSet() then
            repeat
                Colocar(TempFabricacion, TempHueco, Configuracion);
                TempFabricacion.Modify();
            until TempFabricacion.Next() = 0;
        TempFabricacion.Reset();
    end;

    /// <summary>
    /// Minutos de línea que ocupa una cantidad: cantidad / botellas por hora × 60, redondeado hacia
    /// arriba y con el mínimo por fabricación de la configuración. 0 si no hay velocidad o cantidad.
    /// </summary>
    procedure CalcularMinutos(CantidadBase: Decimal; BotellasHora: Decimal; Configuracion: Record "PLF Configuracion"): Integer
    var
        MinutosFabricacion: Integer;
    begin
        if (BotellasHora <= 0) or (CantidadBase <= 0) then
            exit(0);
        MinutosFabricacion := Round(CantidadBase / BotellasHora * 60, 1, '>');
        if MinutosFabricacion < Configuracion."Min. Minimos Fabricacion" then
            exit(Configuracion."Min. Minimos Fabricacion");
        exit(MinutosFabricacion);
    end;

    /// <summary>
    /// Mete la fabricación al final del hueco: suma sus minutos y los del cambio de formato o la
    /// limpieza, y deja su formato y su granel como los últimos del día. Devuelve su orden en el
    /// día: el que ya traía si es posterior a los del hueco; si no, el siguiente.
    /// </summary>
    procedure Ocupar(var TempHueco: Record "PLF Hueco Linea" temporary; TempFabricacion: Record "PLF Fabricacion" temporary; Configuracion: Record "PLF Configuracion"): Integer
    var
        HayQuePartir: Boolean;
    begin
        TempHueco."Ocupado Min" += TempFabricacion.Minutos + MinutosEntrada(TempHueco, TempFabricacion, Configuracion, HayQuePartir);
        TempHueco."Ultimo Formato" := TempFabricacion."Cod. Formato";
        TempHueco."Ultimo Granel" := TempFabricacion.Granel;
        TempHueco."Num. Fabricaciones" += 1;
        if TempFabricacion."Orden Dia" > TempHueco."Num. Fabricaciones" then
            TempHueco."Num. Fabricaciones" := TempFabricacion."Orden Dia";
        TempHueco.Modify();
        exit(TempHueco."Num. Fabricaciones");
    end;

    local procedure CalcularPuntuacion(TempFabricacion: Record "PLF Fabricacion" temporary; Configuracion: Record "PLF Configuracion") Resultado: Decimal
    begin
        if TempFabricacion."Falta Pedido Venta" then
            Resultado += Configuracion."Peso Falta Pedido";
        if TempFabricacion.Deficit then
            Resultado += Configuracion."Peso Deficit";
        if TempFabricacion."Semanas Juntas" > 1 then
            Resultado += (TempFabricacion."Semanas Juntas" - 1) * Configuracion."Peso Agregar Producto";
        // La cantidad cuenta en decenas de millar para que su peso sea comparable con los otros.
        Resultado += TempFabricacion."Cantidad Base" / 10000 * Configuracion."Peso Lote Grande";
    end;

    /// <summary>
    /// Coloca la fabricación en el hueco de menor coste de su línea donde quepa. A igual coste gana
    /// el primero por día (y así por semana) y línea.
    /// </summary>
    local procedure Colocar(var TempFabricacion: Record "PLF Fabricacion" temporary; var TempHueco: Record "PLF Hueco Linea" temporary; Configuracion: Record "PLF Configuracion")
    var
        HayQuePartir: Boolean;
        Encontrado: Boolean;
        MinExtra: Integer;
        Coste: Decimal;
        MejorCoste: Decimal;
        MejorDia: Date;
    begin
        if TempFabricacion.Linea = '' then begin
            TempFabricacion.Estado := TempFabricacion.Estado::"Sin linea";
            exit;
        end;
        if TempFabricacion.Minutos <= 0 then begin
            TempFabricacion.Estado := TempFabricacion.Estado::"Sin velocidad";
            exit;
        end;

        MejorCoste := 0;
        TempHueco.Reset();
        TempHueco.SetCurrentKey(Dia, Linea);
        TempHueco.SetRange(Linea, TempFabricacion.Linea);
        if TempHueco.FindSet() then
            repeat
                MinExtra := MinutosEntrada(TempHueco, TempFabricacion, Configuracion, HayQuePartir);
                if (not HayQuePartir or Configuracion."Permitir Partir Bloque") and
                   (TempHueco."Capacidad Min" - TempHueco."Ocupado Min" >= TempFabricacion.Minutos + MinExtra)
                then begin
                    Coste := CosteHueco(TempHueco, TempFabricacion, Configuracion, HayQuePartir, MinExtra);
                    if not Encontrado or (Coste < MejorCoste) then begin
                        Encontrado := true;
                        MejorCoste := Coste;
                        MejorDia := TempHueco.Dia;
                    end;
                end;
            until TempHueco.Next() = 0;
        TempHueco.Reset();

        if not Encontrado then begin
            TempFabricacion.Estado := TempFabricacion.Estado::"Sin capacidad";
            exit;
        end;
        TempHueco.Get(TempFabricacion.Linea, MejorDia);
        TempFabricacion."Orden Dia" := 0;
        TempFabricacion."Orden Dia" := Ocupar(TempHueco, TempFabricacion, Configuracion);
        TempFabricacion.Dia := MejorDia;
        TempFabricacion.Fecha := MejorDia;
        TempFabricacion.Estado := TempFabricacion.Estado::Colocada;
    end;

    /// <summary>
    /// Minutos extra de entrar en el día de la línea detrás de lo que ya tiene. Otro formato es partir
    /// el bloque: cambio de formato y, si el granel cambia o no se sabe, limpieza. El mismo formato
    /// con otro granel conocido solo suma la limpieza. Entrar en un día vacío no cuesta: el cambio
    /// entre días queda fuera de la jornada.
    /// </summary>
    local procedure MinutosEntrada(TempHueco: Record "PLF Hueco Linea" temporary; TempFabricacion: Record "PLF Fabricacion" temporary; Configuracion: Record "PLF Configuracion"; var HayQuePartir: Boolean): Integer
    begin
        HayQuePartir := false;
        if TempHueco."Num. Fabricaciones" = 0 then
            exit(0);
        if TempHueco."Ultimo Formato" <> TempFabricacion."Cod. Formato" then begin
            HayQuePartir := true;
            if (TempHueco."Ultimo Granel" = '') or (TempHueco."Ultimo Granel" <> TempFabricacion.Granel) then
                exit(Configuracion."Min. Cambio Formato" + Configuracion."Min. Limpieza");
            exit(Configuracion."Min. Cambio Formato");
        end;
        if (TempHueco."Ultimo Granel" <> '') and (TempFabricacion.Granel <> '') and (TempHueco."Ultimo Granel" <> TempFabricacion.Granel) then
            exit(Configuracion."Min. Limpieza");
        exit(0);
    end;

    /// <summary>
    /// Coste del hueco: semanas que se retrasa, premio por juntar el mismo granel y saturación del
    /// día. Partir el bloque suma su penalización, los minutos perdidos, la penalización si no hay
    /// falta de pedido de venta y el peso de agrupar granel (anula el premio o penaliza otro granel).
    /// </summary>
    local procedure CosteHueco(TempHueco: Record "PLF Hueco Linea" temporary; TempFabricacion: Record "PLF Fabricacion" temporary; Configuracion: Record "PLF Configuracion"; HayQuePartir: Boolean; MinExtra: Integer) Coste: Decimal
    var
        SemanasRetraso: Integer;
    begin
        SemanasRetraso := (TempHueco.Lunes - TempFabricacion.Lunes) div 7;
        if SemanasRetraso > 0 then
            Coste += SemanasRetraso * Configuracion."Peso Desplazar Semana";
        if (TempHueco."Ultimo Granel" <> '') and (TempHueco."Ultimo Granel" = TempFabricacion.Granel) then
            Coste -= Configuracion."Peso Agrupar Granel";
        Coste += (TempHueco."Ocupado Min" + MinExtra) / TempHueco."Capacidad Min" * Configuracion."Peso Equilibrio";
        if not HayQuePartir then
            exit;
        Coste += Configuracion."Penalizacion Partir" + Configuracion."Peso Agrupar Granel";
        if Configuracion."Min. Por Punto" > 0 then
            Coste += MinExtra / Configuracion."Min. Por Punto";
        if not TempFabricacion."Falta Pedido Venta" then
            Coste += Configuracion."Penalizacion No Urgente";
    end;
}
