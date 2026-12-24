namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Motor de secuenciación, sin lecturas ni escrituras en la base de datos: puntuación de cada
/// fabricación, minutos que ocupa, coste de cada hueco y colocación en líneas y días. Lo usa
/// PLF Gestion Secuenciacion, que le da los grupos y los huecos.
/// </summary>
codeunit 53003 "PLF Secuenciador"
{
    /// <summary>
    /// Puntúa cada fabricación y las coloca en su línea: primero las que hacen falta para pedidos de
    /// venta, por la fecha del pedido, y después las demás; a igualdad, de mayor a menor puntuación y
    /// por orden de entrada. Cada fabricación trae su línea (la del formato) y sus minutos; sale con
    /// el estado y, si se coloca, con el día y el orden. Hasta UltimoLunes se elige el hueco de menor
    /// coste; las semanas de después solo se usan si no cabe antes.
    /// </summary>
    procedure Secuenciar(var TempFabricacion: Record "PLF Fabricacion" temporary; var TempHueco: Record "PLF Hueco Linea" temporary; UltimoLunes: Date; Configuracion: Record "PLF Configuracion"; var Progreso: Codeunit "PLF Progreso")
    var
        Pasada: Integer;
        PasoColocarTxt: Label 'Colocando las fabricaciones en las líneas';
    begin
        TempFabricacion.Reset();
        if TempFabricacion.FindSet() then
            repeat
                TempFabricacion.Puntuacion := CalcularPuntuacion(TempFabricacion, Configuracion);
                TempFabricacion.Modify();
            until TempFabricacion.Next() = 0;

        TempFabricacion.SetCurrentKey("Fecha Limite Pedido", Puntuacion, "No. Mov.");
        TempFabricacion.SetAscending(Puntuacion, false);
        Progreso.Paso(PasoColocarTxt, TempFabricacion.Count());
        for Pasada := 1 to 2 do begin
            TempFabricacion.SetRange("Falta Pedido Venta", Pasada = 1);
            if TempFabricacion.FindSet() then
                repeat
                    Colocar(TempFabricacion, TempHueco, UltimoLunes, Configuracion);
                    TempFabricacion.Modify();
                    Progreso.Avanzar();
                until TempFabricacion.Next() = 0;
        end;
        TempFabricacion.Reset();
    end;

    /// <summary>
    /// Minutos de línea que ocupa una cantidad: cantidad / botellas por hora × 60, redondeado hacia
    /// arriba y, si ConMinimo, con el mínimo por fabricación de la configuración. Un pedido de
    /// ensamblado ya existe y ocupa lo que dura, sin mínimo. 0 si no hay velocidad o cantidad.
    /// </summary>
    procedure CalcularMinutos(CantidadBase: Decimal; BotellasHora: Decimal; ConMinimo: Boolean; Configuracion: Record "PLF Configuracion"): Integer
    var
        MinutosFabricacion: Integer;
    begin
        if (BotellasHora <= 0) or (CantidadBase <= 0) then
            exit(0);
        MinutosFabricacion := Round(CantidadBase / BotellasHora * 60, 1, '>');
        if ConMinimo and (MinutosFabricacion < Configuracion."Min. Minimos Fabricacion") then
            exit(Configuracion."Min. Minimos Fabricacion");
        exit(MinutosFabricacion);
    end;

    /// <summary>
    /// Mete la fabricación al final del hueco y devuelve su orden en el día: el que ya traía si es
    /// posterior a los del hueco; si no, el siguiente. Un pedido de ensamblado suma solo sus minutos
    /// (los cambios entre pedidos ya están hechos); una propuesta suma también el cambio de formato y
    /// la limpieza si no es del formato del bloque. La primera con formato fija el formato y el
    /// granel del bloque; las siguientes no lo cambian.
    /// </summary>
    procedure Ocupar(var TempHueco: Record "PLF Hueco Linea" temporary; TempFabricacion: Record "PLF Fabricacion" temporary; Configuracion: Record "PLF Configuracion"): Integer
    var
        HayQuePartir: Boolean;
    begin
        TempHueco."Ocupado Min" += TempFabricacion.Minutos;
        if TempFabricacion.Tipo <> TempFabricacion.Tipo::Pedido then
            TempHueco."Ocupado Min" += MinutosEntrada(TempHueco, TempFabricacion, Configuracion, HayQuePartir);
        if (TempHueco."Formato Bloque" = '') and (TempFabricacion."Cod. Formato" <> '') then begin
            TempHueco."Formato Bloque" := TempFabricacion."Cod. Formato";
            TempHueco."Granel Bloque" := TempFabricacion.Granel;
        end;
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
    /// Coloca la fabricación en el hueco de menor coste de su línea donde quepa hasta UltimoLunes o, si
    /// no cabe, en la primera semana posterior con hueco. Si hace falta para un pedido de venta, antes
    /// de su fecha; si no cabe antes, el primer día con hueco. A igual coste gana el primer día.
    /// </summary>
    local procedure Colocar(var TempFabricacion: Record "PLF Fabricacion" temporary; var TempHueco: Record "PLF Hueco Linea" temporary; UltimoLunes: Date; Configuracion: Record "PLF Configuracion")
    var
        HayQuePartir: Boolean;
        Encontrado: Boolean;
        FueraDePlazo: Boolean;
        Fin: Boolean;
        MinExtra: Integer;
        Coste: Decimal;
        MejorCoste: Decimal;
        MejorDia: Date;
        MejorLunes: Date;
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
        MejorLunes := 0D;
        TempHueco.Reset();
        TempHueco.SetCurrentKey(Dia, Linea);
        TempHueco.SetRange(Linea, TempFabricacion.Linea);
        if TempHueco.FindSet() then
            repeat
                FueraDePlazo := (TempFabricacion."Fecha Limite Pedido" <> 0D) and (TempHueco.Dia >= TempFabricacion."Fecha Limite Pedido");
                Fin := Encontrado and (FueraDePlazo or ((TempHueco.Lunes > UltimoLunes) and (TempHueco.Lunes > MejorLunes)));
                MinExtra := MinutosEntrada(TempHueco, TempFabricacion, Configuracion, HayQuePartir);
                if not Fin and (not HayQuePartir or Configuracion."Permitir Partir Bloque") and
                   (TempHueco."Capacidad Min" - TempHueco."Ocupado Min" >= TempFabricacion.Minutos + MinExtra)
                then begin
                    Coste := CosteHueco(TempHueco, TempFabricacion, Configuracion, HayQuePartir, MinExtra);
                    if not Encontrado or (Coste < MejorCoste) then begin
                        Encontrado := true;
                        MejorCoste := Coste;
                        MejorDia := TempHueco.Dia;
                        MejorLunes := TempHueco.Lunes;
                    end;
                end;
            until Fin or (TempHueco.Next() = 0);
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
    /// Minutos extra de entrar en el día de la línea. Otro formato que el del bloque es partir el
    /// bloque: cambio de formato y, si el granel cambia o no se sabe, limpieza. El mismo formato no
    /// cuesta nada, aunque cambie el granel. Entrar en un día sin formato no cuesta: el cambio entre
    /// días queda fuera de la jornada.
    /// </summary>
    local procedure MinutosEntrada(TempHueco: Record "PLF Hueco Linea" temporary; TempFabricacion: Record "PLF Fabricacion" temporary; Configuracion: Record "PLF Configuracion"; var HayQuePartir: Boolean): Integer
    begin
        HayQuePartir := (TempHueco."Formato Bloque" <> '') and (TempHueco."Formato Bloque" <> TempFabricacion."Cod. Formato");
        if not HayQuePartir then
            exit(0);
        if (TempHueco."Granel Bloque" = '') or (TempHueco."Granel Bloque" <> TempFabricacion.Granel) then
            exit(Configuracion."Min. Cambio Formato" + Configuracion."Min. Limpieza");
        exit(Configuracion."Min. Cambio Formato");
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
        if (TempHueco."Granel Bloque" <> '') and (TempHueco."Granel Bloque" = TempFabricacion.Granel) then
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
