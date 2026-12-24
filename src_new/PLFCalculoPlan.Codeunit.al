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
    // Un usuario ve el progreso y, al acabar, un resumen; desde la cola de proyectos, sin mensajes.
    trigger OnRun()
    begin
        if GuiAllowed() then
            Message(RecalcularConResumen())
        else
            RecalcularTodo();
    end;

    var
        Configuracion: Record "PLF Configuracion";
        // Previsión e imputada de todos los productos del cálculo por producto y semana, leídas una vez.
        TempDatosSemana: Record "PLF Plan Semanal" temporary;
        TempFormatos: Record "PLF Formato" temporary;
        Calendario: Codeunit "PLF Calendario";
        // Lunes de la última semana con un pedido de ensamblado manual de cada producto.
        UltimoManualDe: Dictionary of [Code[20], Date];
        // Stock del almacén y pendiente de pedidos de venta de cada producto, leídos una vez al
        // recalcular todo (StockCargado); recalculando un producto se calculan en él.
        StockDe: Dictionary of [Code[20], Decimal];
        VentaPendienteDe: Dictionary of [Code[20], Decimal];
        StockCargado: Boolean;
        ProductosCalculados: Integer;
        ProductosConPlan: Integer;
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
        ImputadaPosteriorTxt: Label '%1 Se cuentan con el stock %2 en pedidos de ensamblado creados para cubrir esta falta que vencen más tarde.', Comment = '%1 = explicación anterior, %2 = cantidad en pedidos de ensamblado posteriores';
        PedidoManualPosteriorTxt: Label 'Hay un pedido de ensamblado manual en la semana del %1: sustituye lo que el plan proponía en las semanas anteriores.', Comment = '%1 = lunes de la semana del pedido de ensamblado manual';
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
        Progreso: Codeunit "PLF Progreso";
        CalculadoEl: DateTime;
        TituloProgresoTxt: Label 'Recalculando el plan de fabricación';
        PasoPrepararTxt: Label 'Preparando el horizonte y las semanas canceladas';
        PasoProductosTxt: Label 'Calculando el plan de cada producto';
    begin
        LeerConfiguracion();
        Configuracion.TestField(Almacen);
        // La hora de antes de calcular: lo que cambie mientras se calcula deja el plan desactualizado.
        CalculadoEl := CurrentDateTime();
        Progreso.Abrir(TituloProgresoTxt);
        Progreso.Paso(PasoPrepararTxt, 0);
        ConstruirHorizonte(TempHorizonte);
        RetirarPlan('', TempCancelada);
        CargarDatosSemanas('', TempHorizonte);
        StockAlmacen(Configuracion.Almacen, StockDe);
        VentasPendientes(Configuracion.Almacen, VentaPendienteDe);
        StockCargado := true;
        ProductosCalculados := 0;
        ProductosConPlan := 0;
        PrepararProducto(Producto);
        Producto.PLFFiltrarUniverso();
        Progreso.Paso(PasoProductosTxt, Producto.Count());
        if Producto.FindSet() then
            repeat
                CalcularProducto(Producto, TempHorizonte, TempCancelada);
                ProductosCalculados += 1;
                Progreso.Avanzar();
            until Producto.Next() = 0;
        StockCargado := false;
        Progreso.Cerrar();
        Configuracion.Get();
        Configuracion."Plan Calculado El" := CalculadoEl;
        Configuracion."Plan Desactualizado" := false;
        Configuracion.Modify();
    end;

    /// <summary>
    /// Recalcula todo el plan y devuelve el resumen para el usuario: cuánto ha tardado y cuántos
    /// productos tienen plan.
    /// </summary>
    procedure RecalcularConResumen(): Text
    var
        Inicio: DateTime;
        PlanRecalculadoMsg: Label 'Plan recalculado en %1.\%2 productos con plan; %3 sin nada que planificar (sin previsión, stock, pedidos de ensamblado ni propuesta).', Comment = '%1 = duración, %2 = productos con plan, %3 = productos sin nada';
    begin
        Inicio := CurrentDateTime();
        RecalcularTodo();
        exit(StrSubstNo(PlanRecalculadoMsg, Round(CurrentDateTime() - Inicio, 1000), ProductosConPlan, ProductosCalculados - ProductosConPlan));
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
        CargarDatosSemanas(NoProducto, TempHorizonte);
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
    /// El horizonte de la pestaña Insumos: el del plan recortado a las «Semanas del cálculo de
    /// insumos» de la configuración (0 = todo el horizonte).
    /// </summary>
    procedure ConstruirHorizonteInsumos(var TempSemana: Record "PLF Plan Semanal" temporary)
    begin
        ConstruirHorizonte(TempSemana);
        if Configuracion."Semanas Insumos" = 0 then
            exit;
        TempSemana.SetFilter(Lunes, '>=%1', Calendario.LunesSemana(WorkDate()) + 7 * Configuracion."Semanas Insumos");
        TempSemana.DeleteAll();
        TempSemana.SetRange(Lunes);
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

    #endregion

    #region Consultas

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
        Producto.SetLoadFields("No.", "Replenishment System", "Reordering Policy", "Reorder Point", "Reorder Quantity", "PLF Cod. Formato", "PLF Accion Bajo Pedido", "PLF Stock DT");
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
        LunesUltimoManual: Date;
    begin
        LunesUltimoManual := PrepararSemanas(Producto."No.", TempHorizonte, TempCancelada, TempSemana);
        PrevisionAnual := SumarPrevision(TempSemana, 0D, DMY2Date(31, 12, 9999));
        LeerFormato(Producto."PLF Cod. Formato", Formato);
        LoteMinimo := PrevisionAnual;
        if Formato."Fabricaciones Anuales" > 0 then
            LoteMinimo := PrevisionAnual / Formato."Fabricaciones Anuales";
        Politica := DecidirPolitica(Producto, PrevisionAnual, Formato."Limite Bajo Pedido");
        // El pendiente de los pedidos de venta solo lo usa el bajo pedido.
        if StockCargado then begin
            if not StockDe.Get(Producto."No.", Producto.Inventory) then
                Producto.Inventory := 0;
        end else
            Producto.CalcFields(Inventory);
        FaltaVentas := 0;
        if Politica = Politica::"Bajo pedido" then
            FaltaVentas := CalcularFaltaVentas(Producto);
        ProponerSemanas(TempSemana, Producto, Formato, Politica, LoteMinimo, FaltaVentas, LunesUltimoManual);
        GuardarSemanas(TempSemana);
    end;

    /// <summary>
    /// Previsión e imputada (pedidos de ensamblado abiertos no vencidos, manuales o del planificador)
    /// por producto y semana del horizonte, de un producto o de todos (vacío), con dos lecturas; y el
    /// lunes de la última semana con un pedido de ensamblado manual de cada producto.
    /// </summary>
    local procedure CargarDatosSemanas(NoProducto: Code[20]; var TempHorizonte: Record "PLF Plan Semanal" temporary)
    var
        PrevisionSemanal: Record "PLF Prevision Semanal";
        CabEnsamblado: Record "Assembly Header";
        PrimerLunes: Date;
        UltimoDia: Date;
        Lunes: Date;
        LunesRetraso: Date;
        UltimoManual: Date;
    begin
        TempDatosSemana.Reset();
        TempDatosSemana.DeleteAll();
        TempFormatos.Reset();
        TempFormatos.DeleteAll();
        Clear(UltimoManualDe);
        TempHorizonte.FindLast();
        UltimoDia := TempHorizonte.Lunes + 6;
        TempHorizonte.FindFirst();
        PrimerLunes := TempHorizonte.Lunes;

        if NoProducto <> '' then
            PrevisionSemanal.SetRange("No. Producto", NoProducto);
        PrevisionSemanal.SetRange(Lunes, PrimerLunes, UltimoDia);
        PrevisionSemanal.SetLoadFields("No. Producto", Lunes, Prevision);
        if PrevisionSemanal.FindSet() then
            repeat
                LeerDatoSemana(PrevisionSemanal."No. Producto", PrevisionSemanal.Lunes);
                TempDatosSemana.Prevision += PrevisionSemanal.Prevision;
                TempDatosSemana.Modify();
            until PrevisionSemanal.Next() = 0;

        CabEnsamblado.PLFFiltrarAbiertas(Configuracion.Almacen, PrimerLunes, UltimoDia);
        if NoProducto <> '' then
            CabEnsamblado.SetRange("Item No.", NoProducto);
        CabEnsamblado.SetLoadFields("Item No.", "Due Date", "Remaining Quantity (Base)", "PLF Origen", "PLF Semana Plan");
        if CabEnsamblado.FindSet() then
            repeat
                Lunes := Calendario.LunesSemana(CabEnsamblado."Due Date");
                LeerDatoSemana(CabEnsamblado."Item No.", Lunes);
                TempDatosSemana.Imputada += CabEnsamblado."Remaining Quantity (Base)";
                TempDatosSemana.Modify();
                // Creado para una semana anterior a la de su vencimiento: hasta que venza no se vuelve a proponer.
                if CabEnsamblado."PLF Semana Plan" <> 0D then begin
                    LunesRetraso := CabEnsamblado."PLF Semana Plan";
                    if LunesRetraso < PrimerLunes then
                        LunesRetraso := PrimerLunes;
                    while LunesRetraso < Lunes do begin
                        LeerDatoSemana(CabEnsamblado."Item No.", LunesRetraso);
                        TempDatosSemana."Imputada Posterior" += CabEnsamblado."Remaining Quantity (Base)";
                        TempDatosSemana.Modify();
                        LunesRetraso += 7;
                    end;
                end;
                if CabEnsamblado."PLF Origen" = CabEnsamblado."PLF Origen"::Manual then begin
                    if not UltimoManualDe.Get(CabEnsamblado."Item No.", UltimoManual) then
                        UltimoManual := 0D;
                    if Lunes > UltimoManual then
                        UltimoManualDe.Set(CabEnsamblado."Item No.", Lunes);
                end;
            until CabEnsamblado.Next() = 0;
    end;

    local procedure LeerDatoSemana(NoProducto: Code[20]; Lunes: Date)
    begin
        if TempDatosSemana.Get(NoProducto, Lunes) then
            exit;
        TempDatosSemana.Init();
        TempDatosSemana."No. Producto" := NoProducto;
        TempDatosSemana.Lunes := Lunes;
        TempDatosSemana.Insert();
    end;

    /// <summary>
    /// Las semanas del horizonte del producto con su previsión, su imputada y si están canceladas,
    /// de lo leído en CargarDatosSemanas. Devuelve el lunes de la última semana con un pedido de
    /// ensamblado manual (0D si no hay).
    /// </summary>
    local procedure PrepararSemanas(NoProducto: Code[20]; var TempHorizonte: Record "PLF Plan Semanal" temporary; var TempCancelada: Record "PLF Plan Semanal" temporary; var TempSemana: Record "PLF Plan Semanal" temporary) LunesUltimoManual: Date
    begin
        TempHorizonte.FindSet();
        repeat
            TempSemana := TempHorizonte;
            TempSemana."No. Producto" := NoProducto;
            TempSemana."Propuesta Cancelada" := TempCancelada.Get(NoProducto, TempHorizonte.Lunes);
            if TempDatosSemana.Get(NoProducto, TempHorizonte.Lunes) then begin
                TempSemana.Prevision := TempDatosSemana.Prevision;
                TempSemana.Imputada := TempDatosSemana.Imputada;
                TempSemana."Imputada Posterior" := TempDatosSemana."Imputada Posterior";
            end;
            TempSemana.Insert();
        until TempHorizonte.Next() = 0;
        if not UltimoManualDe.Get(NoProducto, LunesUltimoManual) then
            LunesUltimoManual := 0D;
    end;

    /// <summary>
    /// Previsión de las semanas del producto en TempSemana entre las dos fechas.
    /// </summary>
    local procedure SumarPrevision(var TempSemana: Record "PLF Plan Semanal" temporary; DesdeLunes: Date; HastaLunes: Date) Suma: Decimal
    var
        TempVentana: Record "PLF Plan Semanal" temporary;
    begin
        TempVentana.Copy(TempSemana, true);
        TempVentana.Reset();
        TempVentana.SetRange(Lunes, DesdeLunes, HastaLunes);
        if TempVentana.FindSet() then
            repeat
                Suma += TempVentana.Prevision;
            until TempVentana.Next() = 0;
    end;

    /// <summary>
    /// El formato del producto con las semanas de seguridad y cobertura que valen 0 tomadas de la
    /// configuración. Sin formato, todo de la configuración.
    /// </summary>
    local procedure LeerFormato(CodFormato: Code[20]; var Formato: Record "PLF Formato")
    begin
        if TempFormatos.Get(CodFormato) then begin
            Formato := TempFormatos;
            exit;
        end;
        if (CodFormato = '') or not Formato.Get(CodFormato) then
            Formato.Init();
        Formato.Codigo := CodFormato;
        if Formato."Sem. Seguridad Alta" = 0 then
            Formato."Sem. Seguridad Alta" := Configuracion."Sem. Seguridad Alta";
        if Formato."Sem. Seguridad Baja" = 0 then
            Formato."Sem. Seguridad Baja" := Configuracion."Sem. Seguridad Baja";
        if Formato."Sem. Cobertura Alta" = 0 then
            Formato."Sem. Cobertura Alta" := Configuracion."Sem. Cobertura Alta";
        if Formato."Sem. Cobertura Baja" = 0 then
            Formato."Sem. Cobertura Baja" := Configuracion."Sem. Cobertura Baja";
        TempFormatos := Formato;
        TempFormatos.Insert();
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
    /// ensamblado si la semana los tiene; si no, la propuesta) y stock proyectado. Los pedidos de
    /// ensamblado cuentan igual sean manuales o del planificador para el stock, pero uno manual
    /// sustituye lo que se proponía en las semanas anteriores (cobertura y bajo pedido). Uno del
    /// planificador que vence después de la semana para la que se creó cuenta como stock al decidir la
    /// propuesta de las semanas de en medio, no en el stock proyectado. Las semanas
    /// canceladas no proponen nada en stock fijo ni en cobertura. El stock inicial es el del almacén
    /// más el de la distribuidora, como en Node (AND + DT); la falta de pedidos de venta solo mira el
    /// del almacén. El producto trae calculado Inventory y, en bajo pedido, «Qty. on Sales Order».
    /// </summary>
    local procedure ProponerSemanas(var TempSemana: Record "PLF Plan Semanal" temporary; var Producto: Record Item; var Formato: Record "PLF Formato"; Politica: Enum "PLF Politica Plan"; LoteMinimo: Decimal; FaltaVentas: Decimal; LunesUltimoManual: Date)
    var
        Explicacion: Text;
        Stock: Decimal;
        Disponible: Decimal;
        Falta: Decimal;
        UltimoLunes: Date;
        EsPrimera: Boolean;
    begin
        Stock := Producto.Inventory + Producto."PLF Stock DT";
        EsPrimera := true;
        TempSemana.FindLast();
        UltimoLunes := TempSemana.Lunes;
        TempSemana.FindSet();
        repeat
            TempSemana.Politica := Politica;
            TempSemana."Existencias Inicio" := Stock;
            TempSemana.Propuesta := 0;
            // Para decidir si hay que fabricar más: el stock y lo que ya está en marcha con retraso.
            Disponible := Stock + TempSemana."Imputada Posterior";
            Falta := FaltaVentas - TempSemana."Imputada Posterior";
            case true of
                Politica = Politica::Compra:
                    Explicacion := CompraTxt;
                (Politica <> Politica::"Stock fijo") and (TempSemana.Lunes < LunesUltimoManual):
                    Explicacion := StrSubstNo(PedidoManualPosteriorTxt, LunesUltimoManual);
                Politica = Politica::"Bajo pedido":
                    if not EsPrimera then
                        Explicacion := BajoPedidoSoloPrimeraTxt
                    else
                        if Falta > 0 then begin
                            TempSemana.Propuesta := Falta;
                            Explicacion := StrSubstNo(BajoPedidoSiTxt, Cantidad(Falta), Cantidad(Producto."Qty. on Sales Order"), Cantidad(Disponible));
                        end else
                            Explicacion := BajoPedidoCubiertoTxt;
                TempSemana."Propuesta Cancelada":
                    Explicacion := CanceladaTxt;
                Politica = Politica::"Stock fijo":
                    if Disponible < Producto."Reorder Point" then begin
                        TempSemana.Propuesta := Producto."Reorder Quantity";
                        Explicacion := StrSubstNo(StockFijoSiTxt, Cantidad(Disponible), Cantidad(Producto."Reorder Point"), Cantidad(Producto."Reorder Quantity"));
                    end else
                        Explicacion := StrSubstNo(StockFijoNoTxt, Cantidad(Disponible), Cantidad(Producto."Reorder Point"));
                else
                    TempSemana.Propuesta := PropuestaCobertura(TempSemana, Formato, Disponible, LoteMinimo, UltimoLunes, Explicacion);
            end;
            if TempSemana."Imputada Posterior" > 0 then
                Explicacion := StrSubstNo(ImputadaPosteriorTxt, Explicacion, Cantidad(TempSemana."Imputada Posterior"));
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
    local procedure PropuestaCobertura(var TempSemana: Record "PLF Plan Semanal" temporary; var Formato: Record "PLF Formato"; Stock: Decimal; LoteMinimo: Decimal; UltimoLunes: Date; var Explicacion: Text): Decimal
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
        PrevSeguridad := PrevisionSemanas(TempSemana, SemSeguridad, UltimoLunes);
        if (PrevSeguridad <= 0) or (PrevSeguridad <= Stock) then begin
            Explicacion := StrSubstNo(CoberturaNoTxt, SemSeguridad, Cantidad(PrevSeguridad), Cantidad(Stock));
            exit(0);
        end;
        PrevCobertura := PrevisionSemanas(TempSemana, SemCobertura, UltimoLunes);
        Diferencia := PrevCobertura - Stock;
        Explicacion := StrSubstNo(CoberturaSiTxt, SemSeguridad, Cantidad(PrevSeguridad), Cantidad(Stock), SemCobertura, Cantidad(PrevCobertura), Cantidad(Diferencia));
        if Diferencia < LoteMinimo then begin
            Explicacion := StrSubstNo(LoteMinimoTxt, Explicacion, Cantidad(LoteMinimo));
            exit(LoteMinimo);
        end;
        exit(Diferencia);
    end;

    /// <summary>
    /// Previsión de las semanas que empiezan en la semana actual de TempSemana (una fracción de
    /// semana cuenta entera), sin pasar de la última semana del horizonte (UltimoLunes).
    /// </summary>
    local procedure PrevisionSemanas(var TempSemana: Record "PLF Plan Semanal" temporary; NumSemanas: Decimal; UltimoLunes: Date): Decimal
    var
        HastaLunes: Date;
    begin
        if NumSemanas <= 0 then
            exit(0);
        HastaLunes := TempSemana.Lunes + 7 * (Round(NumSemanas, 1, '>') - 1);
        if HastaLunes > UltimoLunes then
            HastaLunes := UltimoLunes;
        exit(SumarPrevision(TempSemana, TempSemana.Lunes, HastaLunes));
    end;

    local procedure GuardarSemanas(var TempSemana: Record "PLF Plan Semanal" temporary)
    var
        PlanSemanal: Record "PLF Plan Semanal";
    begin
        TempSemana.Reset();
        // Un producto sin previsión, stock, pedidos de ensamblado ni propuesta en todo el horizonte no
        // tiene nada que planificar: no se graba (son la mayoría y era casi todo el tiempo del cálculo).
        TempSemana.SetFilter(Prevision, '<>0');
        if TempSemana.IsEmpty() then begin
            TempSemana.SetRange(Prevision);
            TempSemana.SetFilter(Imputada, '<>0');
            if TempSemana.IsEmpty() then begin
                TempSemana.SetRange(Imputada);
                TempSemana.SetFilter(Propuesta, '<>0');
                if TempSemana.IsEmpty() then begin
                    TempSemana.SetRange(Propuesta);
                    TempSemana.SetFilter("Existencias Inicio", '<>0');
                    if TempSemana.IsEmpty() then begin
                        TempSemana.SetRange("Existencias Inicio");
                        TempSemana.SetRange("Propuesta Cancelada", true);
                        if TempSemana.IsEmpty() then
                            exit;
                    end;
                end;
            end;
        end;
        TempSemana.Reset();
        ProductosConPlan += 1;
        if TempSemana.FindSet() then
            repeat
                PlanSemanal := TempSemana;
                PlanSemanal.Prevision := Round(PlanSemanal.Prevision, 0.01);
                PlanSemanal."Existencias Inicio" := Round(PlanSemanal."Existencias Inicio", 0.01);
                PlanSemanal.Imputada := Round(PlanSemanal.Imputada, 0.01);
                PlanSemanal."Imputada Posterior" := Round(PlanSemanal."Imputada Posterior", 0.01);
                PlanSemanal.Propuesta := Round(PlanSemanal.Propuesta, 0.01);
                PlanSemanal.Efectiva := Round(PlanSemanal.Efectiva, 0.01);
                PlanSemanal."Existencias Final" := Round(PlanSemanal."Existencias Final", 0.01);
                PlanSemanal.Insert();
            until TempSemana.Next() = 0;
    end;

    /// <summary>
    /// Pendiente de los pedidos de venta del producto en el almacén menos el stock positivo; 0 si no
    /// falta. El producto trae calculado Inventory y el filtro del almacén; deja calculado
    /// «Qty. on Sales Order».
    /// </summary>
    local procedure CalcularFaltaVentas(var Producto: Record Item): Decimal
    var
        Cubierto: Decimal;
    begin
        if StockCargado then begin
            if not VentaPendienteDe.Get(Producto."No.", Producto."Qty. on Sales Order") then
                Producto."Qty. on Sales Order" := 0;
        end else
            Producto.CalcFields("Qty. on Sales Order");
        Cubierto := Producto.Inventory;
        if Cubierto < 0 then
            Cubierto := 0;
        if Producto."Qty. on Sales Order" <= Cubierto then
            exit(0);
        exit(Producto."Qty. on Sales Order" - Cubierto);
    end;

    /// <summary>
    /// Stock de cada producto en el almacén, con una sola lectura (lo mismo que su Inventory con
    /// el filtro del almacén). Los productos sin movimientos no salen.
    /// </summary>
    procedure StockAlmacen(CodAlmacen: Code[10]; var Stock: Dictionary of [Code[20], Decimal])
    var
        StockProducto: Query "PLF Stock Producto";
    begin
        Clear(Stock);
        StockProducto.SetRange(Location_Code, CodAlmacen);
        StockProducto.Open();
        while StockProducto.Read() do
            Stock.Set(StockProducto.Item_No, StockProducto.Quantity);
        StockProducto.Close();
    end;

    /// <summary>
    /// Los productos a los que les falta para servir sus pedidos de venta en el almacén, con la fecha
    /// en que les falta: el stock positivo se gasta en los pedidos por orden de fecha (la de la
    /// configuración) y cuenta la del primero que no cubre. Con dos lecturas para todos.
    /// </summary>
    procedure ProductosFaltaVentas(var FechaFalta: Dictionary of [Code[20], Date])
    var
        TempVenta: Record "PLF Plan Semanal" temporary;
        PendienteVentas: Query "PLF Ventas Pendientes";
        Stock: Dictionary of [Code[20], Decimal];
        ProductoAnterior: Code[20];
        Disponible: Decimal;
        Fecha: Date;
    begin
        LeerConfiguracion();
        Clear(FechaFalta);
        StockAlmacen(Configuracion.Almacen, Stock);
        // Pendiente por producto y fecha (en Lunes va la fecha del pedido, no un lunes).
        PendienteVentas.SetRange(Location_Code, Configuracion.Almacen);
        PendienteVentas.Open();
        while PendienteVentas.Read() do begin
            Fecha := FechaPedidoVenta(PendienteVentas);
            if not TempVenta.Get(PendienteVentas.No, Fecha) then begin
                TempVenta.Init();
                TempVenta."No. Producto" := PendienteVentas.No;
                TempVenta.Lunes := Fecha;
                TempVenta.Insert();
            end;
            TempVenta.Imputada += PendienteVentas.Outstanding_Qty_Base;
            TempVenta.Modify();
        end;
        PendienteVentas.Close();

        ProductoAnterior := '';
        if TempVenta.FindSet() then
            repeat
                if TempVenta."No. Producto" <> ProductoAnterior then begin
                    ProductoAnterior := TempVenta."No. Producto";
                    if not Stock.Get(ProductoAnterior, Disponible) or (Disponible < 0) then
                        Disponible := 0;
                end;
                Disponible -= TempVenta.Imputada;
                if (Disponible < 0) and not FechaFalta.ContainsKey(ProductoAnterior) then
                    FechaFalta.Add(ProductoAnterior, TempVenta.Lunes);
            until TempVenta.Next() = 0;
    end;

    /// <summary>
    /// La fecha de la línea de venta que manda según la configuración; si está vacía, la de envío, y
    /// sin ninguna, hoy.
    /// </summary>
    local procedure FechaPedidoVenta(var PendienteVentas: Query "PLF Ventas Pendientes") Fecha: Date
    begin
        case Configuracion."Fecha Pedido Venta" of
            Configuracion."Fecha Pedido Venta"::EntregaSolicitada:
                Fecha := PendienteVentas.Requested_Delivery_Date;
            Configuracion."Fecha Pedido Venta"::EntregaPrometida:
                Fecha := PendienteVentas.Promised_Delivery_Date;
            Configuracion."Fecha Pedido Venta"::EntregaPlanificada:
                Fecha := PendienteVentas.Planned_Delivery_Date;
        end;
        if Fecha = 0D then
            Fecha := PendienteVentas.Shipment_Date;
        if Fecha = 0D then
            Fecha := WorkDate();
    end;

    /// <summary>
    /// Pendiente de los pedidos de venta de cada producto en el almacén, con una sola lectura.
    /// </summary>
    local procedure VentasPendientes(CodAlmacen: Code[10]; var Pendiente: Dictionary of [Code[20], Decimal])
    var
        PendienteVentas: Query "PLF Ventas Pendientes";
        Suma: Decimal;
    begin
        Clear(Pendiente);
        PendienteVentas.SetRange(Location_Code, CodAlmacen);
        PendienteVentas.Open();
        while PendienteVentas.Read() do begin
            if not Pendiente.Get(PendienteVentas.No, Suma) then
                Suma := 0;
            Pendiente.Set(PendienteVentas.No, Suma + PendienteVentas.Outstanding_Qty_Base);
        end;
        PendienteVentas.Close();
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
