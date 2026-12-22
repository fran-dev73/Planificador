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
        VistaTok: Label 'plan', Locked = true;
        RecalcularTok: Label 'recalcular', Locked = true;
        RecalcularPrevisionTok: Label 'recalcularPrevision', Locked = true;
        CancelarSemanaTok: Label 'cancelarSemana', Locked = true;
        PorQueTok: Label 'porQue', Locked = true;
        AbrirPedidosTok: Label 'abrirPedidos', Locked = true;
        RecalcularLbl: Label 'Recalcular plan';
        RecalcularPrevisionLbl: Label 'Recalcular previsión';
        CancelarSemanaLbl: Label 'Cancelar o recuperar semana';
        PorQueLbl: Label 'Por qué';
        AbrirPedidosLbl: Label 'Pedidos de ensamblado';
        PlanRecalculadoMsg: Label 'Plan recalculado.';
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
        Vencidas: Dictionary of [Code[20], Decimal];
        Lineas: Dictionary of [Code[20], Code[20]];
        Productos: JsonArray;
    begin
        Datos := VistaComun.SobreHorizonte(VistaTok, Fecha);
        VistaComun.AnadirAccion(Datos, RecalcularTok, RecalcularLbl, false);
        VistaComun.AnadirAccion(Datos, RecalcularPrevisionTok, RecalcularPrevisionLbl, false);
        VistaComun.AnadirAccion(Datos, CancelarSemanaTok, CancelarSemanaLbl, true);
        VistaComun.AnadirAccion(Datos, PorQueTok, PorQueLbl, true);
        VistaComun.AnadirAccion(Datos, AbrirPedidosTok, AbrirPedidosLbl, true);

        Configuracion.LeerConfiguracion();
        LeerVencidas(Configuracion.Almacen, Vencidas);
        Producto.SetLoadFields(Description, "PLF Cod. Formato");
        Producto.SetRange("Location Filter", Configuracion.Almacen);
        PlanSemanal.SetLoadFields("No. Producto", Lunes, Politica, Prevision, "Existencias Inicio", Imputada, Propuesta, Efectiva, "Propuesta Cancelada");
        if PlanSemanal.FindSet() then
            repeat
                Productos.Add(LeerProducto(PlanSemanal, Producto, Vencidas, Lineas));
            until PlanSemanal.Next() = 0;
        Datos.Add('productos', Productos);
    end;

    /// <summary>
    /// Ejecuta una acción de la vista sobre la clave elegida (vacía si no hace falta). Devuelve el
    /// mensaje para la pantalla; vacío si no hay nada que decir.
    /// </summary>
    procedure Accion(IdAccion: Text; Clave: Text): Text
    var
        MotorPrevision: Codeunit "PLF Motor Prevision";
        Calendario: Codeunit "PLF Calendario";
        NoProducto: Code[20];
        Lunes: Date;
        Detalle: Text;
    begin
        case IdAccion of
            RecalcularTok:
                begin
                    CalculoPlan.RecalcularTodo();
                    exit(PlanRecalculadoMsg);
                end;
            RecalcularPrevisionTok:
                exit(MotorPrevision.RecalcularConfirmando());
            CancelarSemanaTok:
                begin
                    VistaComun.LeerClave(Clave, true, NoProducto, Lunes);
                    CalculoPlan.CambiarCancelada(NoProducto, Lunes);
                    if SemanaCancelada(NoProducto, Lunes) then
                        exit(StrSubstNo(SemanaCanceladaMsg, NoProducto, Calendario.EtiquetaSemana(Lunes)));
                    exit(StrSubstNo(SemanaRecuperadaMsg, NoProducto, Calendario.EtiquetaSemana(Lunes)));
                end;
            PorQueTok:
                begin
                    VistaComun.LeerClave(Clave, true, NoProducto, Lunes);
                    Detalle := CalculoPlan.DetallePropuesta(NoProducto, Lunes);
                    if Detalle = '' then
                        Detalle := StrSubstNo(SinDetalleMsg, NoProducto, Calendario.EtiquetaSemana(Lunes));
                    Message(Detalle);
                end;
            AbrirPedidosTok:
                begin
                    VistaComun.LeerClave(Clave, false, NoProducto, Lunes);
                    AbrirPedidosEnsamblado(NoProducto);
                end;
            else
                Error(AccionDesconocidaErr, IdAccion);
        end;
        exit('');
    end;

    /// <summary>
    /// Lee las semanas de un producto (desde la fila actual hasta la última suya, donde deja el
    /// registro) y devuelve su objeto: cabecera y celdas.
    /// </summary>
    local procedure LeerProducto(var PlanSemanal: Record "PLF Plan Semanal"; var Producto: Record Item; Vencidas: Dictionary of [Code[20], Decimal]; var Lineas: Dictionary of [Code[20], Code[20]]) Objeto: JsonObject
    var
        Celdas: JsonArray;
        NoProducto: Code[20];
        Vencida: Decimal;
        Fin: Boolean;
    begin
        NoProducto := PlanSemanal."No. Producto";
        if Producto.Get(NoProducto) then
            Producto.CalcFields(Inventory)
        else begin
            Producto.Init();
            Producto.Inventory := 0;
        end;
        if Vencidas.Get(NoProducto, Vencida) then;
        Objeto.Add('producto', NoProducto);
        Objeto.Add('descripcion', Producto.Description);
        Objeto.Add('formato', Producto."PLF Cod. Formato");
        Objeto.Add('linea', LineaFormato(Producto."PLF Cod. Formato", Lineas));
        Objeto.Add('politica', TextoPolitica(PlanSemanal.Politica));
        Objeto.Add('stock', Producto.Inventory);
        Objeto.Add('vencida', Vencida);
        repeat
            Celdas.Add(Celda(PlanSemanal));
            Fin := PlanSemanal.Next() = 0;
            if not Fin and (PlanSemanal."No. Producto" <> NoProducto) then begin
                PlanSemanal.Next(-1);
                Fin := true;
            end;
        until Fin;
        Objeto.Add('celdas', Celdas);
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

    local procedure TextoPolitica(Politica: Enum "PLF Politica Plan"): Text
    begin
        case Politica of
            Politica::"Stock fijo":
                exit('stockFijo');
            Politica::"Bajo pedido":
                exit('bajoPedido');
            Politica::Compra:
                exit('compra');
        end;
        exit('cobertura');
    end;
}
