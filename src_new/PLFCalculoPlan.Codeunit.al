namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Ledger;

/// <summary>
/// Plan de fabricación (MPS) por producto y semana del horizonte: stock, pedidos de ensamblado
/// abiertos, previsión y reglas (se compra, stock fijo, bajo pedido, cobertura) → PLF Plan Semanal.
/// Cuando cambia un pedido de ensamblado del almacén, recalcula su producto o marca el plan como
/// desactualizado, según la configuración. Ejecutada desde la cola de proyectos, recalcula todo.
/// </summary>
codeunit 53002 "PLF Calculo Plan"
{
    trigger OnRun()
    begin
        RecalcularTodo();
    end;

    var
        Configuracion: Record "PLF Configuracion";
        Calendario: Codeunit "PLF Calendario";
        ConfiguracionLeida: Boolean;
        CompraTxt: Label 'Se compra: el plan no propone fabricarlo.';
        CanceladaTxt: Label 'Propuesta cancelada por el planificador.';
        StockFijoSiTxt: Label 'Stock fijo: el stock al empezar (%1) está por debajo del punto de pedido (%2); se propone la cantidad de pedido (%3).', Comment = '%1 = stock al empezar la semana, %2 = punto de pedido, %3 = cantidad de pedido';
        StockFijoNoTxt: Label 'Stock fijo: el stock al empezar (%1) no está por debajo del punto de pedido (%2).', Comment = '%1 = stock al empezar la semana, %2 = punto de pedido';
        BajoPedidoSiTxt: Label 'Bajo pedido de venta: faltan %1 para servir los pedidos de venta (pendiente %2, stock %3).', Comment = '%1 = cantidad que falta, %2 = pendiente de los pedidos de venta, %3 = stock';
        BajoPedidoCubiertoTxt: Label 'Bajo pedido de venta: el stock cubre los pedidos de venta.';
        BajoPedidoSoloPrimeraTxt: Label 'Bajo pedido de venta: solo se propone, en la primera semana, lo que falta para servir los pedidos de venta.';
        CoberturaNoTxt: Label 'Cobertura: la previsión de %1 sem. de seguridad (%2) no supera el stock al empezar (%3).', Comment = '%1 = semanas de seguridad, %2 = previsión de esas semanas, %3 = stock al empezar la semana';
        CoberturaSiTxt: Label 'Cobertura: la previsión de %1 sem. de seguridad (%2) supera el stock al empezar (%3); se cubre la previsión de %4 sem. (%5) menos el stock = %6.', Comment = '%1 = semanas de seguridad, %2 = previsión de esas semanas, %3 = stock al empezar la semana, %4 = semanas de cobertura, %5 = previsión de esas semanas, %6 = diferencia';
        LoteMinimoTxt: Label '%1 Es menos que el lote mínimo (%2): se propone el lote mínimo.', Comment = '%1 = explicación anterior, %2 = lote mínimo';
        ImputadaTxt: Label '%1 La semana tiene %2 en pedidos de ensamblado, que es lo que cuenta para el stock.', Comment = '%1 = explicación anterior, %2 = cantidad en pedidos de ensamblado';
        SemanaNoEnPlanErr: Label 'El producto %1 no tiene plan en la semana del %2. Recalcule el plan.', Comment = '%1 = nº de producto, %2 = lunes de la semana';

    #region Recalcular

    /// <summary>
    /// Recalcula el plan de todos los productos del plan, respetando las semanas canceladas, y anota
    /// la fecha de cálculo en la configuración.
    /// </summary>
    procedure RecalcularTodo()
    var
        Producto: Record Item;
        TempHorizonte: Record "PLF Plan Semanal" temporary;
        TempCancelada: Record "PLF Plan Semanal" temporary;
        CalculadoEl: DateTime;
    begin
        LeerConfiguracion();
        Configuracion.TestField(Almacen);
        // La hora de antes de calcular: lo que cambie mientras se calcula deja el plan desactualizado.
        CalculadoEl := CurrentDateTime();
        ConstruirHorizonte(TempHorizonte);
        RetirarPlan('', TempCancelada);
        PrepararProducto(Producto);
        Producto.PLFFiltrarUniverso();
        if Producto.FindSet() then
            repeat
                CalcularProducto(Producto, TempHorizonte, TempCancelada);
            until Producto.Next() = 0;
        Configuracion.Get();
        Configuracion."Plan Calculado El" := CalculadoEl;
        Configuracion."Plan Desactualizado" := false;
        Configuracion.Modify();
    end;

    /// <summary>
    /// Recalcula el plan de un producto, respetando sus semanas canceladas. Si el producto ya no está
    /// en el plan, borra su plan.
    /// </summary>
    procedure RecalcularProducto(NoProducto: Code[20])
    var
        Producto: Record Item;
        TempHorizonte: Record "PLF Plan Semanal" temporary;
        TempCancelada: Record "PLF Plan Semanal" temporary;
    begin
        LeerConfiguracion();
        Configuracion.TestField(Almacen);
        RetirarPlan(NoProducto, TempCancelada);
        PrepararProducto(Producto);
        Producto.PLFFiltrarUniverso();
        Producto.SetRange("No.", NoProducto);
        if not Producto.FindFirst() then
            exit;
        ConstruirHorizonte(TempHorizonte);
        CalcularProducto(Producto, TempHorizonte, TempCancelada);
    end;

    /// <summary>
    /// Cancela la propuesta de la semana del producto o, si ya estaba cancelada, la recupera; después
    /// recalcula el producto.
    /// </summary>
    procedure CambiarCancelada(NoProducto: Code[20]; Lunes: Date)
    var
        PlanSemanal: Record "PLF Plan Semanal";
    begin
        Lunes := Calendario.LunesSemana(Lunes);
        if not PlanSemanal.Get(NoProducto, Lunes) then
            Error(SemanaNoEnPlanErr, NoProducto, Lunes);
        PlanSemanal."Propuesta Cancelada" := not PlanSemanal."Propuesta Cancelada";
        PlanSemanal.Modify();
        RecalcularProducto(NoProducto);
    end;

    /// <summary>
    /// Llena TempSemana con una línea por semana del horizonte (producto vacío): lunes y temporada.
    /// Empieza en la semana de la fecha de trabajo y dura las semanas de la configuración (0 = las
    /// del año ISO).
    /// </summary>
    procedure ConstruirHorizonte(var TempSemana: Record "PLF Plan Semanal" temporary)
    var
        NumSemanas: Integer;
    begin
        LeerConfiguracion();
        TempSemana.Reset();
        TempSemana.DeleteAll();
        NumSemanas := Configuracion."Semanas Horizonte";
        if NumSemanas = 0 then
            NumSemanas := Calendario.SemanasAnioIso(Date2DWY(WorkDate(), 3));
        AnadirSemanas(TempSemana, Calendario.LunesSemana(WorkDate()), NumSemanas);
    end;

    /// <summary>
    /// Semanas de las que hace falta previsión: el horizonte, como mínimo 52 semanas (previsión anual
    /// del bajo pedido automático y del lote mínimo), más las semanas de cobertura más largas de la
    /// configuración y los formatos, para que las últimas semanas del horizonte cubran entero.
    /// </summary>
    procedure ConstruirHorizontePrevision(var TempSemana: Record "PLF Plan Semanal" temporary)
    var
        Formato: Record "PLF Formato";
        NumSemanas: Integer;
        SemanasCobertura: Decimal;
    begin
        ConstruirHorizonte(TempSemana);
        NumSemanas := TempSemana.Count();
        if NumSemanas < 52 then
            NumSemanas := 52;
        SemanasCobertura := MayorDe(Configuracion."Sem. Cobertura Alta", Configuracion."Sem. Cobertura Baja");
        Formato.SetLoadFields("Sem. Cobertura Alta", "Sem. Cobertura Baja");
        if Formato.FindSet() then
            repeat
                SemanasCobertura := MayorDe(SemanasCobertura, MayorDe(Formato."Sem. Cobertura Alta", Formato."Sem. Cobertura Baja"));
            until Formato.Next() = 0;
        NumSemanas += Round(SemanasCobertura, 1, '>') - TempSemana.Count();
        TempSemana.FindLast();
        AnadirSemanas(TempSemana, TempSemana.Lunes + 7, NumSemanas);
    end;

    local procedure AnadirSemanas(var TempSemana: Record "PLF Plan Semanal" temporary; Lunes: Date; NumSemanas: Integer)
    var
        SemanaTemporada: Record "PLF Semana Temporada";
        i: Integer;
    begin
        for i := 1 to NumSemanas do begin
            TempSemana.Init();
            TempSemana.Lunes := Lunes;
            if SemanaTemporada.Get(Date2DWY(Lunes, 2)) then
                TempSemana.Temporada := SemanaTemporada.Temporada;
            TempSemana.Insert();
            Lunes += 7;
        end;
    end;

    local procedure MayorDe(Valor1: Decimal; Valor2: Decimal): Decimal
    begin
        if Valor1 > Valor2 then
            exit(Valor1);
        exit(Valor2);
    end;

    #endregion

    #region Consultas

    /// <summary>
    /// Lo que falta para servir los pedidos de venta del producto en el almacén: pendiente de los
    /// pedidos de venta menos el stock positivo; 0 si no falta.
    /// </summary>
    procedure FaltaPedidosVenta(NoProducto: Code[20]): Decimal
    var
        Producto: Record Item;
    begin
        LeerConfiguracion();
        PrepararProducto(Producto);
        if not Producto.Get(NoProducto) then
            exit(0);
        exit(CalcularFaltaVentas(Producto));
    end;

    /// <summary>
    /// Texto que explica la propuesta de la semana del producto: regla y cantidades.
    /// </summary>
    procedure DetallePropuesta(NoProducto: Code[20]; Lunes: Date): Text
    var
        PlanSemanal: Record "PLF Plan Semanal";
    begin
        PlanSemanal.SetLoadFields("Detalle Propuesta");
        if PlanSemanal.Get(NoProducto, Calendario.LunesSemana(Lunes)) then
            exit(PlanSemanal."Detalle Propuesta");
        exit('');
    end;

    /// <summary>
    /// Si el plan está desactualizado: no se ha calculado nunca, está marcado (un pedido de
    /// ensamblado cambió sin recalcular) o hay pedidos de ensamblado del almacén modificados o
    /// movimientos de producto del almacén registrados después del último cálculo.
    /// </summary>
    procedure Desactualizado(): Boolean
    begin
        exit(HayCambiosDesdeCalculo(''));
    end;

    #endregion

    #region Cálculo por producto

    /// <summary>
    /// Los campos del producto que usa el plan y el filtro del almacén para su stock y sus pedidos de
    /// venta.
    /// </summary>
    local procedure PrepararProducto(var Producto: Record Item)
    begin
        Producto.SetLoadFields("No.", "Replenishment System", "Reordering Policy", "Reorder Point", "Reorder Quantity", "PLF Cod. Formato", "PLF Accion Bajo Pedido");
        Producto.SetRange("Location Filter", Configuracion.Almacen);
    end;

    /// <summary>
    /// Guarda en TempCancelada las semanas canceladas del producto (vacío = todos) y borra su plan.
    /// </summary>
    local procedure RetirarPlan(NoProducto: Code[20]; var TempCancelada: Record "PLF Plan Semanal" temporary)
    var
        PlanSemanal: Record "PLF Plan Semanal";
    begin
        if NoProducto <> '' then
            PlanSemanal.SetRange("No. Producto", NoProducto);
        PlanSemanal.SetRange("Propuesta Cancelada", true);
        PlanSemanal.SetLoadFields("No. Producto", Lunes);
        if PlanSemanal.FindSet() then
            repeat
                TempCancelada."No. Producto" := PlanSemanal."No. Producto";
                TempCancelada.Lunes := PlanSemanal.Lunes;
                TempCancelada.Insert();
            until PlanSemanal.Next() = 0;
        PlanSemanal.SetRange("Propuesta Cancelada");
        PlanSemanal.DeleteAll();
    end;

    local procedure CalcularProducto(var Producto: Record Item; var TempHorizonte: Record "PLF Plan Semanal" temporary; var TempCancelada: Record "PLF Plan Semanal" temporary)
    var
        Formato: Record "PLF Formato";
        TempSemana: Record "PLF Plan Semanal" temporary;
        Politica: Enum "PLF Politica Plan";
        PrevisionAnual: Decimal;
        LoteMinimo: Decimal;
        FaltaVentas: Decimal;
    begin
        PrepararSemanas(Producto."No.", TempHorizonte, TempCancelada, TempSemana);
        PrevisionAnual := CalcularPrevisionAnual(Producto."No.", TempHorizonte);
        LeerFormato(Producto."PLF Cod. Formato", Formato);
        LoteMinimo := PrevisionAnual;
        if Formato."Fabricaciones Anuales" > 0 then
            LoteMinimo := PrevisionAnual / Formato."Fabricaciones Anuales";
        Politica := DecidirPolitica(Producto, PrevisionAnual, Formato."Limite Bajo Pedido");
        FaltaVentas := CalcularFaltaVentas(Producto);
        ProponerSemanas(TempSemana, Producto, Formato, Politica, LoteMinimo, FaltaVentas);
        GuardarSemanas(TempSemana);
    end;

    /// <summary>
    /// Las semanas del horizonte del producto con su previsión, lo que hay en pedidos de ensamblado
    /// abiertos no vencidos (imputada, sean manuales o del planificador) y si están canceladas.
    /// </summary>
    local procedure PrepararSemanas(NoProducto: Code[20]; var TempHorizonte: Record "PLF Plan Semanal" temporary; var TempCancelada: Record "PLF Plan Semanal" temporary; var TempSemana: Record "PLF Plan Semanal" temporary)
    var
        PrevisionSemanal: Record "PLF Prevision Semanal";
        CabEnsamblado: Record "Assembly Header";
        PrimerLunes: Date;
        UltimoDia: Date;
    begin
        TempHorizonte.FindLast();
        UltimoDia := TempHorizonte.Lunes + 6;
        TempHorizonte.FindSet();
        PrimerLunes := TempHorizonte.Lunes;
        repeat
            TempSemana := TempHorizonte;
            TempSemana."No. Producto" := NoProducto;
            TempSemana."Propuesta Cancelada" := TempCancelada.Get(NoProducto, TempHorizonte.Lunes);
            TempSemana.Insert();
        until TempHorizonte.Next() = 0;

        PrevisionSemanal.SetRange("No. Producto", NoProducto);
        PrevisionSemanal.SetRange(Lunes, PrimerLunes, UltimoDia);
        PrevisionSemanal.SetLoadFields(Lunes, Prevision);
        if PrevisionSemanal.FindSet() then
            repeat
                if TempSemana.Get(NoProducto, PrevisionSemanal.Lunes) then begin
                    TempSemana.Prevision := PrevisionSemanal.Prevision;
                    TempSemana.Modify();
                end;
            until PrevisionSemanal.Next() = 0;

        CabEnsamblado.PLFFiltrarAbiertas(Configuracion.Almacen, PrimerLunes, UltimoDia);
        CabEnsamblado.SetRange("Item No.", NoProducto);
        CabEnsamblado.SetLoadFields("Due Date", "Remaining Quantity (Base)");
        if CabEnsamblado.FindSet() then
            repeat
                TempSemana.Get(NoProducto, Calendario.LunesSemana(CabEnsamblado."Due Date"));
                TempSemana.Imputada += CabEnsamblado."Remaining Quantity (Base)";
                TempSemana.Modify();
            until CabEnsamblado.Next() = 0;
    end;

    /// <summary>
    /// Previsión de las 52 semanas desde el inicio del horizonte: decide el bajo pedido automático
    /// y el lote mínimo.
    /// </summary>
    local procedure CalcularPrevisionAnual(NoProducto: Code[20]; var TempHorizonte: Record "PLF Plan Semanal" temporary): Decimal
    var
        PrevisionSemanal: Record "PLF Prevision Semanal";
    begin
        TempHorizonte.FindFirst();
        PrevisionSemanal.SetRange("No. Producto", NoProducto);
        PrevisionSemanal.SetRange(Lunes, TempHorizonte.Lunes, TempHorizonte.Lunes + 52 * 7 - 1);
        PrevisionSemanal.CalcSums(Prevision);
        exit(PrevisionSemanal.Prevision);
    end;

    /// <summary>
    /// El formato del producto con las semanas de seguridad y cobertura que valen 0 tomadas de la
    /// configuración. Sin formato, todo de la configuración.
    /// </summary>
    local procedure LeerFormato(CodFormato: Code[20]; var Formato: Record "PLF Formato")
    begin
        if (CodFormato = '') or not Formato.Get(CodFormato) then
            Formato.Init();
        if Formato."Sem. Seguridad Alta" = 0 then
            Formato."Sem. Seguridad Alta" := Configuracion."Sem. Seguridad Alta";
        if Formato."Sem. Seguridad Baja" = 0 then
            Formato."Sem. Seguridad Baja" := Configuracion."Sem. Seguridad Baja";
        if Formato."Sem. Cobertura Alta" = 0 then
            Formato."Sem. Cobertura Alta" := Configuracion."Sem. Cobertura Alta";
        if Formato."Sem. Cobertura Baja" = 0 then
            Formato."Sem. Cobertura Baja" := Configuracion."Sem. Cobertura Baja";
    end;

    /// <summary>
    /// La regla del producto, por orden: se compra, stock fijo, bajo pedido (forzado, o automático con
    /// la previsión anual por debajo del límite del formato) y cobertura.
    /// </summary>
    local procedure DecidirPolitica(var Producto: Record Item; PrevisionAnual: Decimal; LimiteBajoPedido: Decimal): Enum "PLF Politica Plan"
    var
        Politica: Enum "PLF Politica Plan";
    begin
        if Producto."Replenishment System" = Producto."Replenishment System"::Purchase then
            exit(Politica::Compra);
        if (Producto."Reordering Policy" = Producto."Reordering Policy"::"Fixed Reorder Qty.") and (Producto."Reorder Quantity" > 0) then
            exit(Politica::"Stock fijo");
        case Producto."PLF Accion Bajo Pedido" of
            Producto."PLF Accion Bajo Pedido"::Forzada:
                exit(Politica::"Bajo pedido");
            Producto."PLF Accion Bajo Pedido"::Automatica:
                if (LimiteBajoPedido > 0) and (PrevisionAnual < LimiteBajoPedido) then
                    exit(Politica::"Bajo pedido");
        end;
        exit(Politica::Cobertura);
    end;

    /// <summary>
    /// Recorre las semanas en orden: propuesta según la regla, efectiva (lo de los pedidos de
    /// ensamblado si la semana los tiene; si no, la propuesta) y stock proyectado. Las semanas
    /// canceladas no proponen nada. Los pedidos de ensamblado cuentan igual sean manuales o del
    /// planificador. El producto trae calculados Inventory y «Qty. on Sales Order».
    /// </summary>
    local procedure ProponerSemanas(var TempSemana: Record "PLF Plan Semanal" temporary; var Producto: Record Item; var Formato: Record "PLF Formato"; Politica: Enum "PLF Politica Plan"; LoteMinimo: Decimal; FaltaVentas: Decimal)
    var
        Explicacion: Text;
        Stock: Decimal;
        EsPrimera: Boolean;
    begin
        Stock := Producto.Inventory;
        EsPrimera := true;
        TempSemana.FindSet();
        repeat
            TempSemana.Politica := Politica;
            TempSemana."Existencias Inicio" := Stock;
            TempSemana.Propuesta := 0;
            case true of
                Politica = Politica::Compra:
                    Explicacion := CompraTxt;
                TempSemana."Propuesta Cancelada":
                    Explicacion := CanceladaTxt;
                Politica = Politica::"Stock fijo":
                    if Stock < Producto."Reorder Point" then begin
                        TempSemana.Propuesta := Producto."Reorder Quantity";
                        Explicacion := StrSubstNo(StockFijoSiTxt, Cantidad(Stock), Cantidad(Producto."Reorder Point"), Cantidad(Producto."Reorder Quantity"));
                    end else
                        Explicacion := StrSubstNo(StockFijoNoTxt, Cantidad(Stock), Cantidad(Producto."Reorder Point"));
                Politica = Politica::"Bajo pedido":
                    if not EsPrimera then
                        Explicacion := BajoPedidoSoloPrimeraTxt
                    else
                        if FaltaVentas > 0 then begin
                            TempSemana.Propuesta := FaltaVentas;
                            Explicacion := StrSubstNo(BajoPedidoSiTxt, Cantidad(FaltaVentas), Cantidad(Producto."Qty. on Sales Order"), Cantidad(Stock));
                        end else
                            Explicacion := BajoPedidoCubiertoTxt;
                else
                    TempSemana.Propuesta := PropuestaCobertura(TempSemana, Formato, Stock, LoteMinimo, Explicacion);
            end;
            if TempSemana.Imputada > 0 then begin
                TempSemana.Efectiva := TempSemana.Imputada;
                Explicacion := StrSubstNo(ImputadaTxt, Explicacion, Cantidad(TempSemana.Imputada));
            end else
                TempSemana.Efectiva := TempSemana.Propuesta;
            TempSemana."Existencias Final" := Stock + TempSemana.Efectiva - TempSemana.Prevision;
            TempSemana."Detalle Propuesta" := CopyStr(Explicacion, 1, MaxStrLen(TempSemana."Detalle Propuesta"));
            TempSemana.Modify();
            Stock := TempSemana."Existencias Final";
            EsPrimera := false;
        until TempSemana.Next() = 0;
    end;

    /// <summary>
    /// Cobertura: si la previsión de las semanas de seguridad supera el stock, se propone cubrir la
    /// previsión de las semanas de cobertura menos el stock, como mínimo el lote mínimo.
    /// </summary>
    local procedure PropuestaCobertura(var TempSemana: Record "PLF Plan Semanal" temporary; var Formato: Record "PLF Formato"; Stock: Decimal; LoteMinimo: Decimal; var Explicacion: Text): Decimal
    var
        SemSeguridad: Decimal;
        SemCobertura: Decimal;
        PrevSeguridad: Decimal;
        PrevCobertura: Decimal;
        Diferencia: Decimal;
    begin
        if TempSemana.Temporada = TempSemana.Temporada::Alta then begin
            SemSeguridad := Formato."Sem. Seguridad Alta";
            SemCobertura := Formato."Sem. Cobertura Alta";
        end else begin
            SemSeguridad := Formato."Sem. Seguridad Baja";
            SemCobertura := Formato."Sem. Cobertura Baja";
        end;
        PrevSeguridad := PrevisionSemanas(TempSemana."No. Producto", TempSemana.Lunes, SemSeguridad);
        if (PrevSeguridad <= 0) or (PrevSeguridad <= Stock) then begin
            Explicacion := StrSubstNo(CoberturaNoTxt, SemSeguridad, Cantidad(PrevSeguridad), Cantidad(Stock));
            exit(0);
        end;
        PrevCobertura := PrevisionSemanas(TempSemana."No. Producto", TempSemana.Lunes, SemCobertura);
        Diferencia := PrevCobertura - Stock;
        Explicacion := StrSubstNo(CoberturaSiTxt, SemSeguridad, Cantidad(PrevSeguridad), Cantidad(Stock), SemCobertura, Cantidad(PrevCobertura), Cantidad(Diferencia));
        if Diferencia < LoteMinimo then begin
            Explicacion := StrSubstNo(LoteMinimoTxt, Explicacion, Cantidad(LoteMinimo));
            exit(LoteMinimo);
        end;
        exit(Diferencia);
    end;

    /// <summary>
    /// Previsión de las semanas que empiezan en Lunes (una fracción de semana cuenta entera). Se lee de
    /// la previsión, que llega más allá del horizonte.
    /// </summary>
    local procedure PrevisionSemanas(NoProducto: Code[20]; Lunes: Date; NumSemanas: Decimal): Decimal
    var
        PrevisionSemanal: Record "PLF Prevision Semanal";
    begin
        if NumSemanas <= 0 then
            exit(0);
        PrevisionSemanal.SetRange("No. Producto", NoProducto);
        PrevisionSemanal.SetRange(Lunes, Lunes, Lunes + 7 * Round(NumSemanas, 1, '>') - 1);
        PrevisionSemanal.CalcSums(Prevision);
        exit(PrevisionSemanal.Prevision);
    end;

    local procedure GuardarSemanas(var TempSemana: Record "PLF Plan Semanal" temporary)
    var
        PlanSemanal: Record "PLF Plan Semanal";
    begin
        TempSemana.Reset();
        if TempSemana.FindSet() then
            repeat
                PlanSemanal := TempSemana;
                PlanSemanal.Prevision := Round(PlanSemanal.Prevision, 0.01);
                PlanSemanal."Existencias Inicio" := Round(PlanSemanal."Existencias Inicio", 0.01);
                PlanSemanal.Imputada := Round(PlanSemanal.Imputada, 0.01);
                PlanSemanal.Propuesta := Round(PlanSemanal.Propuesta, 0.01);
                PlanSemanal.Efectiva := Round(PlanSemanal.Efectiva, 0.01);
                PlanSemanal."Existencias Final" := Round(PlanSemanal."Existencias Final", 0.01);
                PlanSemanal.Insert();
            until TempSemana.Next() = 0;
    end;

    /// <summary>
    /// Pendiente de los pedidos de venta del producto en el almacén menos el stock positivo; 0 si no
    /// falta. Deja calculados Inventory y «Qty. on Sales Order» en el producto, que ya trae el filtro
    /// del almacén.
    /// </summary>
    local procedure CalcularFaltaVentas(var Producto: Record Item): Decimal
    var
        Cubierto: Decimal;
    begin
        Producto.CalcFields(Inventory, "Qty. on Sales Order");
        Cubierto := Producto.Inventory;
        if Cubierto < 0 then
            Cubierto := 0;
        if Producto."Qty. on Sales Order" <= Cubierto then
            exit(0);
        exit(Producto."Qty. on Sales Order" - Cubierto);
    end;

    local procedure Cantidad(Valor: Decimal): Text
    begin
        exit(Format(Round(Valor, 0.01)));
    end;

    #endregion

    #region Cambios en los pedidos de ensamblado

    [EventSubscriber(ObjectType::Table, Database::"Assembly Header", OnAfterInsertEvent, '', false, false)]
    local procedure AlInsertarCabEnsamblado(var Rec: Record "Assembly Header")
    begin
        AlCambiarPedidoEnsamblado(Rec);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Assembly Header", OnAfterModifyEvent, '', false, false)]
    local procedure AlModificarCabEnsamblado(var Rec: Record "Assembly Header"; var xRec: Record "Assembly Header")
    begin
        AlCambiarPedidoEnsamblado(Rec);
        // Si cambia de producto o de almacén, el anterior pierde lo que tenía en el pedido de ensamblado.
        if (xRec."Item No." <> Rec."Item No.") or (xRec."Location Code" <> Rec."Location Code") then
            AlCambiarPedidoEnsamblado(xRec);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Assembly Header", OnAfterDeleteEvent, '', false, false)]
    local procedure AlBorrarCabEnsamblado(var Rec: Record "Assembly Header")
    begin
        AlCambiarPedidoEnsamblado(Rec);
    end;

    /// <summary>
    /// Un pedido de ensamblado del almacén ha cambiado: según la configuración, recalcula su producto
    /// o marca el plan como desactualizado. Si el plan estaba al día, sigue al día tras recalcular.
    /// Funciona aunque quien cambia el pedido de ensamblado no tenga los permisos del planificador.
    /// </summary>
    [InherentPermissions(PermissionObjectType::TableData, Database::"PLF Configuracion", 'RIM')]
    [InherentPermissions(PermissionObjectType::TableData, Database::"PLF Plan Semanal", 'RIMD')]
    [InherentPermissions(PermissionObjectType::TableData, Database::"PLF Prevision Semanal", 'R')]
    [InherentPermissions(PermissionObjectType::TableData, Database::"PLF Formato", 'R')]
    [InherentPermissions(PermissionObjectType::TableData, Database::"PLF Semana Temporada", 'R')]
    local procedure AlCambiarPedidoEnsamblado(var CabEnsamblado: Record "Assembly Header")
    var
        EstabaAlDia: Boolean;
    begin
        if CabEnsamblado.IsTemporary() or (CabEnsamblado."Document Type" <> CabEnsamblado."Document Type"::Order) or (CabEnsamblado."Item No." = '') then
            exit;
        LeerConfiguracion();
        if (Configuracion.Almacen = '') or (CabEnsamblado."Location Code" <> Configuracion.Almacen) then
            exit;
        if not Configuracion."Recalcular Al Cambiar" then begin
            if not Configuracion."Plan Desactualizado" then begin
                Configuracion."Plan Desactualizado" := true;
                Configuracion.Modify();
            end;
            exit;
        end;
        EstabaAlDia := not HayCambiosDesdeCalculo(CabEnsamblado."No.");
        RecalcularProducto(CabEnsamblado."Item No.");
        if EstabaAlDia then begin
            Configuracion.Get();
            Configuracion."Plan Calculado El" := CurrentDateTime();
            Configuracion.Modify();
        end;
    end;

    /// <summary>
    /// Si el plan está desactualizado, sin contar los cambios del pedido de ensamblado indicado
    /// (vacío = todos). Relee la configuración.
    /// </summary>
    local procedure HayCambiosDesdeCalculo(ExceptoNoPedido: Code[20]): Boolean
    var
        CabEnsamblado: Record "Assembly Header";
        MovProducto: Record "Item Ledger Entry";
    begin
        Configuracion.LeerConfiguracion();
        ConfiguracionLeida := true;
        if Configuracion."Plan Desactualizado" or (Configuracion."Plan Calculado El" = 0DT) then
            exit(true);
        if Configuracion."Prevision Calculada El" > Configuracion."Plan Calculado El" then
            exit(true);
        CabEnsamblado.SetRange("Document Type", CabEnsamblado."Document Type"::Order);
        CabEnsamblado.SetRange("Location Code", Configuracion.Almacen);
        if ExceptoNoPedido <> '' then
            CabEnsamblado.SetFilter("No.", '<>%1', ExceptoNoPedido);
        CabEnsamblado.SetFilter(SystemModifiedAt, '>%1', Configuracion."Plan Calculado El");
        if not CabEnsamblado.IsEmpty() then
            exit(true);
        // Los movimientos de producto solo se añaden: basta mirar el último del almacén, que se lee por
        // la clave primaria sin recorrer la tabla.
        MovProducto.SetRange("Location Code", Configuracion.Almacen);
        MovProducto.SetLoadFields(SystemCreatedAt);
        if MovProducto.FindLast() then
            exit(MovProducto.SystemCreatedAt > Configuracion."Plan Calculado El");
        exit(false);
    end;

    local procedure LeerConfiguracion()
    begin
        if ConfiguracionLeida then
            exit;
        Configuracion.LeerConfiguracion();
        ConfiguracionLeida := true;
    end;

    #endregion
}
