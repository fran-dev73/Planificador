namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;

/// <summary>
/// Pestaña Plan: semanas del horizonte y, por producto, previsión, pedidos de ensamblado, propuesta y stock. Acciones: recalcular, recalcular previsión, cancelar semana, por qué y abrir pedidos de ensamblado.
/// </summary>
codeunit 53006 "PLF Vista Plan"
{
    var
        VistaComun: Codeunit "PLF Vista Comun";
        CalculoPlan: Codeunit "PLF Calculo Plan";
        RecalcularLbl: Label 'Recalcular plan';
        ActualizarLbl: Label 'Actualizar';
        RecalcularPrevisionLbl: Label 'Recalcular previsión';
        CancelarSemanaLbl: Label 'Cancelar o recuperar semana';
        PorQueLbl: Label 'Por qué';
        AbrirPedidosLbl: Label 'Pedidos de ensamblado';
        SemanaCanceladaMsg: Label 'Propuesta de %1 cancelada en la semana %2. El plan del producto se ha recalculado.', Comment = '%1 = nº de producto, %2 = semana (2026-W52)';
        SemanaRecuperadaMsg: Label 'Propuesta de %1 recuperada en la semana %2. El plan del producto se ha recalculado.', Comment = '%1 = nº de producto, %2 = semana (2026-W52)';
        SinDetalleMsg: Label 'El producto %1 no tiene plan en la semana %2. Recalcule el plan.', Comment = '%1 = nº de producto, %2 = semana (2026-W52)';
        AccionDesconocidaErr: Label 'La acción %1 no existe en esta pestaña.', Comment = '%1 = identificador de la acción';

    /// <summary>
    /// JSON de la vista: el sobre común con la semana de la fecha como foco, las semanas del
    /// horizonte y, por producto del plan, su cabecera y sus celdas por semana.
    /// </summary>
    procedure Construir(Fecha: Date) Datos: JsonObject
    var
        PlanSemanal: Record "PLF Plan Semanal";
        Producto: Record Item;
        Configuracion: Record "PLF Configuracion";
        TempProducto: Record Item temporary;
        Progreso: Codeunit "PLF Progreso";
        Vencidas: Dictionary of [Code[20], Decimal];
        Stock: Dictionary of [Code[20], Decimal];
        Lineas: Dictionary of [Code[20], Code[20]];
        Productos: JsonArray;
        Objeto: JsonObject;
        PrimerLunesVisto: Date;
        UltimoLunesVisto: Date;
        TituloProgresoTxt: Label 'Preparando la pestaña Plan';
        PasoLeerTxt: Label 'Leyendo stock, pedidos de ensamblado vencidos y productos';
        PasoProductosTxt: Label 'Montando el plan de cada producto';
    begin
        // Solo las semanas que caben en pantalla: todo el horizonte de todos los productos eran
        // cientos de miles de celdas que el navegador no llegaba a pintar.
        Datos := VistaComun.SobreHorizonte(Enum::"PLF Vista"::Plan, Fecha, SemanasVisibles(), PrimerLunesVisto, UltimoLunesVisto);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::Actualizar, ActualizarLbl, false);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::Recalcular, RecalcularLbl, false);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::RecalcularPrevision, RecalcularPrevisionLbl, false);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::CancelarSemana, CancelarSemanaLbl, true);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::PorQue, PorQueLbl, true);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::AbrirPedidos, AbrirPedidosLbl, true);

        Configuracion.LeerConfiguracion();
        Progreso.Abrir(TituloProgresoTxt);
        Progreso.Paso(PasoLeerTxt, 0);
        LeerVencidas(Configuracion.Almacen, Vencidas);
        CalculoPlan.StockAlmacen(Configuracion.Almacen, Stock);
        LeerProductos(TempProducto);
        Producto.SetLoadFields(Description, "PLF Cod. Formato");
        Progreso.Paso(PasoProductosTxt, TempProducto.Count());
        PlanSemanal.SetRange(Lunes, PrimerLunesVisto, UltimoLunesVisto);
        PlanSemanal.SetLoadFields("No. Producto", Lunes, Politica, Prevision, "Existencias Inicio", Imputada, Propuesta, Efectiva, "Propuesta Cancelada");
        if PlanSemanal.FindSet() then
            repeat
                if LeerProducto(PlanSemanal, TempProducto, Producto, Vencidas, Stock, Lineas, Objeto) then
                    Productos.Add(Objeto);
                Progreso.Avanzar();
            until PlanSemanal.Next() = 0;
        Datos.Add('productos', Productos);
        Progreso.Cerrar();
    end;

    /// <summary>
    /// Ejecuta una acción de la vista sobre la clave elegida (vacía si no hace falta). Devuelve el
    /// mensaje para la pantalla; vacío si no hay nada que decir.
    /// </summary>
    procedure Accion(AccionVista: Enum "PLF Accion Vista"; Clave: Text): Text
    var
        MotorPrevision: Codeunit "PLF Motor Prevision";
        Calendario: Codeunit "PLF Calendario";
        NoProducto: Code[20];
        Lunes: Date;
        Detalle: Text;
    begin
        case AccionVista of
            AccionVista::Actualizar:
                exit('');
            AccionVista::Recalcular:
                exit(CalculoPlan.RecalcularConResumen());
            AccionVista::RecalcularPrevision:
                exit(MotorPrevision.RecalcularConfirmando());
            AccionVista::CancelarSemana:
                begin
                    VistaComun.LeerClave(Clave, true, NoProducto, Lunes);
                    CalculoPlan.CambiarCancelada(NoProducto, Lunes);
                    if SemanaCancelada(NoProducto, Lunes) then
                        exit(StrSubstNo(SemanaCanceladaMsg, NoProducto, Calendario.EtiquetaSemana(Lunes)));
                    exit(StrSubstNo(SemanaRecuperadaMsg, NoProducto, Calendario.EtiquetaSemana(Lunes)));
                end;
            AccionVista::PorQue:
                begin
                    VistaComun.LeerClave(Clave, true, NoProducto, Lunes);
                    Detalle := CalculoPlan.DetallePropuesta(NoProducto, Lunes);
                    if Detalle = '' then
                        Detalle := StrSubstNo(SinDetalleMsg, NoProducto, Calendario.EtiquetaSemana(Lunes));
                    Message(Detalle);
                end;
            AccionVista::AbrirPedidos:
                begin
                    VistaComun.LeerClave(Clave, false, NoProducto, Lunes);
                    AbrirPedidosEnsamblado(NoProducto);
                end;
            else
                Error(AccionDesconocidaErr, AccionVista);
        end;
        exit('');
    end;

    /// <summary>
    /// Lee las semanas de un producto (desde la fila actual hasta la última suya, donde deja el
    /// registro) y devuelve su objeto: cabecera y celdas.
    /// </summary>
    local procedure LeerProducto(var PlanSemanal: Record "PLF Plan Semanal"; var TempProducto: Record Item temporary; var Producto: Record Item; Vencidas: Dictionary of [Code[20], Decimal]; Stock: Dictionary of [Code[20], Decimal]; var Lineas: Dictionary of [Code[20], Code[20]]; var Objeto: JsonObject) ConMovimiento: Boolean
    var
        Celdas: JsonArray;
        NoProducto: Code[20];
        Vencida: Decimal;
        Fin: Boolean;
    begin
        Clear(Objeto);
        NoProducto := PlanSemanal."No. Producto";
        // Casi siempre está en los leídos; uno que ha salido del plan después de calcular se lee aparte.
        if TempProducto.Get(NoProducto) then
            Producto := TempProducto
        else
            if not Producto.Get(NoProducto) then
                Producto.Init();
        if not Stock.Get(NoProducto, Producto.Inventory) then
            Producto.Inventory := 0;
        if Vencidas.Get(NoProducto, Vencida) then;
        ConMovimiento := Vencida <> 0;
        Objeto.Add('producto', NoProducto);
        Objeto.Add('descripcion', Producto.Description);
        Objeto.Add('formato', Producto."PLF Cod. Formato");
        Objeto.Add('linea', LineaFormato(Producto."PLF Cod. Formato", Lineas));
        Objeto.Add('politica', VistaComun.Identificador(PlanSemanal.Politica));
        Objeto.Add('stock', Producto.Inventory);
        Objeto.Add('vencida', Vencida);
        repeat
            Celdas.Add(Celda(PlanSemanal));
            // Solo sale si en las semanas vistas tiene algo que mirar.
            if (PlanSemanal.Prevision <> 0) or (PlanSemanal.Imputada <> 0) or (PlanSemanal.Propuesta <> 0) or
               (PlanSemanal."Existencias Inicio" < 0) or PlanSemanal."Propuesta Cancelada"
            then
                ConMovimiento := true;
            Fin := PlanSemanal.Next() = 0;
            if not Fin and (PlanSemanal."No. Producto" <> NoProducto) then begin
                PlanSemanal.Next(-1);
                Fin := true;
            end;
        until Fin;
        Objeto.Add('celdas', Celdas);
    end;

    /// <summary>
    /// Semanas que enseña la pestaña Plan a la vez; con ‹ › se mueve una semana.
    /// </summary>
    local procedure SemanasVisibles(): Integer
    begin
        exit(13);
    end;

    local procedure Celda(PlanSemanal: Record "PLF Plan Semanal") Objeto: JsonObject
    begin
        Objeto.Add('lunes', VistaComun.TextoFecha(PlanSemanal.Lunes));
        Objeto.Add('prevision', PlanSemanal.Prevision);
        Objeto.Add('imputada', PlanSemanal.Imputada);
        Objeto.Add('propuesta', PlanSemanal.Propuesta);
        Objeto.Add('efectiva', PlanSemanal.Efectiva);
        Objeto.Add('existenciasInicio', PlanSemanal."Existencias Inicio");
        Objeto.Add('cancelada', PlanSemanal."Propuesta Cancelada");
    end;

    /// <summary>
    /// Lo que queda por fabricar de los pedidos de ensamblado abiertos ya vencidos, por producto: no
    /// cuenta en el plan y se enseña aparte.
    /// </summary>
    local procedure LeerVencidas(CodAlmacen: Code[10]; var Vencidas: Dictionary of [Code[20], Decimal])
    var
        AssemblyHeader: Record "Assembly Header";
        Cantidad: Decimal;
    begin
        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetRange("Location Code", CodAlmacen);
        AssemblyHeader.SetFilter("Due Date", '<%1', WorkDate());
        AssemblyHeader.SetFilter("Remaining Quantity (Base)", '>0');
        AssemblyHeader.SetLoadFields("Item No.", "Remaining Quantity (Base)");
        if AssemblyHeader.FindSet() then
            repeat
                Cantidad := 0;
                if Vencidas.Get(AssemblyHeader."Item No.", Cantidad) then;
                Vencidas.Set(AssemblyHeader."Item No.", Cantidad + AssemblyHeader."Remaining Quantity (Base)");
            until AssemblyHeader.Next() = 0;
    end;

    /// <summary>
    /// Descripción y formato de los productos del plan, en una sola lectura.
    /// </summary>
    local procedure LeerProductos(var TempProducto: Record Item temporary)
    var
        Producto: Record Item;
    begin
        Producto.PLFFiltrarUniverso();
        Producto.SetLoadFields(Description, "PLF Cod. Formato");
        if Producto.FindSet() then
            repeat
                TempProducto := Producto;
                TempProducto.Insert();
            until Producto.Next() = 0;
    end;

    local procedure LineaFormato(CodFormato: Code[20]; var Lineas: Dictionary of [Code[20], Code[20]]) Linea: Code[20]
    var
        Formato: Record "PLF Formato";
    begin
        if CodFormato = '' then
            exit('');
        if Lineas.Get(CodFormato, Linea) then
            exit(Linea);
        Formato.SetLoadFields(Linea);
        if Formato.Get(CodFormato) then
            Linea := Formato.Linea;
        Lineas.Add(CodFormato, Linea);
    end;

    local procedure SemanaCancelada(NoProducto: Code[20]; Lunes: Date): Boolean
    var
        PlanSemanal: Record "PLF Plan Semanal";
    begin
        PlanSemanal.SetLoadFields("Propuesta Cancelada");
        if PlanSemanal.Get(NoProducto, Lunes) then
            exit(PlanSemanal."Propuesta Cancelada");
        exit(false);
    end;

    local procedure AbrirPedidosEnsamblado(NoProducto: Code[20])
    var
        AssemblyHeader: Record "Assembly Header";
        Configuracion: Record "PLF Configuracion";
    begin
        Configuracion.LeerConfiguracion();
        AssemblyHeader.SetRange("Document Type", AssemblyHeader."Document Type"::Order);
        AssemblyHeader.SetRange("Item No.", NoProducto);
        AssemblyHeader.SetRange("Location Code", Configuracion.Almacen);
        Page.Run(Page::"Assembly Orders", AssemblyHeader);
    end;
}
