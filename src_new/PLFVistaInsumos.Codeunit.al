namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;
using Microsoft.Purchases.Document;

/// <summary>
/// Pestaña Insumos: por insumo y semana, necesidad, recepciones, neta, a pedir y fecha de pedido. Acciones: detalle y abrir compras.
/// </summary>
codeunit 53009 "PLF Vista Insumos"
{
    var
        // Último cálculo de material (Calculado): se reutiliza hasta Invalidar.
        TempFabricacion: Record "PLF Fabricacion" temporary;
        TempNecesidad: Record "PLF Necesidad Material" temporary;
        TempConsumo: Record "PLF Consumo Material" temporary;
        VistaComun: Codeunit "PLF Vista Comun";
        // La misma instancia calcula y resume: reutiliza lo leído (fichas de almacén, productos).
        CalculoMaterial: Codeunit "PLF Calculo Material";
        Calculado: Boolean;
        // Si el cálculo suma lo pendiente del plan (fabricaciones futuras aún no propuestas en el
        // tablero). Por defecto no: solo lo del tablero.
        ConPendientePlan: Boolean;
        // Lo que tardó el último cálculo, para la leyenda de la pantalla.
        DuracionFabricaciones: Duration;
        DuracionMaterial: Duration;
        TiemposPasosMaterial: Text;
        PeriodoCalculado: Text;
        DiagnosticoMsg: Label 'Tiempos de Insumos (ms)\\Periodo: %1. Fabricaciones: %2. Insumos: %3.\\Cargar fabricaciones: %4\\Material: %5 (%6)\\Resumen por semana: %7 (%8)\\Pantalla: %9', Comment = '%1 = periodo, %2 = nº de fabricaciones, %3 = nº de insumos, %4 = tiempo de cargar fabricaciones, %5 = tiempo del material, %6 = tiempo de cada paso, %7 = tiempo del resumen, %8 = medidas del resumen, %9 = tiempo de la pantalla';
        PeriodoTxt: Label '%1 a %2', Comment = '%1 = fecha inicial, %2 = fecha final';
        TiemposTxt: Label 'Fabricaciones del horizonte: %1. Material: %2 (%3). Pantalla: %4.', Comment = '%1 = tiempo de cargar las fabricaciones, %2 = tiempo del cálculo de material, %3 = tiempo de cada paso del material, %4 = tiempo de montar la pantalla';
        ActualizarLbl: Label 'Actualizar';
        DetalleLbl: Label 'Quién lo consume';
        AbrirComprasLbl: Label 'Compras pendientes';
        ProponerComprasLbl: Label 'Proponer compras en la hoja de demanda';
        AnadirPendienteLbl: Label 'Añadir lo pendiente del plan';
        QuitarPendienteLbl: Label 'Solo lo del tablero';
        SinConsumoMsg: Label 'Ninguna fabricación consume %1 en ese periodo.', Comment = '%1 = nº de producto';
        AccionDesconocidaErr: Label 'La acción %1 no existe en esta pestaña.', Comment = '%1 = identificador de la acción';

    /// <summary>
    /// JSON de la vista: el sobre del horizonte con la semana de la fecha como foco y, por insumo con
    /// movimiento, su cabecera, la primera semana con falta y sus celdas por semana.
    /// </summary>
    procedure Construir(Fecha: Date) Datos: JsonObject
    var
        TempSemana: Record "PLF Necesidad Material" temporary;
        Producto: Record Item;
        Insumo: JsonObject;
        Insumos: JsonArray;
        Inicio: DateTime;
        DuracionResumen: Duration;
        Recien: Boolean;
    begin
        Datos := VistaComun.SobreHorizonte(Enum::"PLF Vista"::Insumos, Fecha);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::Actualizar, ActualizarLbl, false);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::Detalle, DetalleLbl, true);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::AbrirCompras, AbrirComprasLbl, true);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::ProponerCompras, ProponerComprasLbl, false);
        if ConPendientePlan then
            VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::PendientePlan, QuitarPendienteLbl, false)
        else
            VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::PendientePlan, AnadirPendienteLbl, false);

        Recien := not Calculado;
        CalcularMaterial();
        Inicio := CurrentDateTime();
        CalculoMaterial.ResumenSemanal(TempNecesidad, TempSemana);
        DuracionResumen := CurrentDateTime() - Inicio;
        Producto.SetLoadFields(Description, "Base Unit of Measure", "Vendor No.", "Clase de articulo");
        if TempSemana.FindSet() then
            repeat
                if LeerInsumo(TempSemana, Producto, Insumo) then
                    Insumos.Add(Insumo);
            until TempSemana.Next() = 0;
        Datos.Add('insumos', Insumos);
        Datos.Add('tiempos', StrSubstNo(TiemposTxt, Round(DuracionFabricaciones, 100), Round(DuracionMaterial, 100), TiemposPasosMaterial, Round(CurrentDateTime() - Inicio, 100)));
        // Diagnóstico de velocidad: se enseña cada vez que se calcula.
        if Recien and GuiAllowed() then
            Message(DiagnosticoMsg, PeriodoCalculado, TempFabricacion.Count(), Insumos.Count(), Round(DuracionFabricaciones, 100), Round(DuracionMaterial, 100),
                TiemposPasosMaterial, Round(DuracionResumen, 100), CalculoMaterial.Medidas(), Round(CurrentDateTime() - Inicio - DuracionResumen, 100));
    end;

    /// <summary>
    /// Ejecuta una acción de la vista sobre la clave elegida (vacía si no hace falta). Devuelve el
    /// mensaje para la pantalla; vacío si no hay nada que decir.
    /// </summary>
    procedure Accion(AccionVista: Enum "PLF Accion Vista"; Clave: Text): Text
    var
        NoProducto: Code[20];
        Lunes: Date;
    begin
        if not (AccionVista in [AccionVista::ProponerCompras, AccionVista::Actualizar, AccionVista::PendientePlan]) then
            VistaComun.LeerClave(Clave, false, NoProducto, Lunes);
        case AccionVista of
            AccionVista::Actualizar:
                Invalidar();
            AccionVista::PendientePlan:
                begin
                    ConPendientePlan := not ConPendientePlan;
                    Invalidar();
                end;
            AccionVista::Detalle:
                exit(AbrirDetalle(NoProducto, Lunes));
            AccionVista::AbrirCompras:
                AbrirCompras(NoProducto);
            AccionVista::ProponerCompras:
                exit(ProponerCompras());
            else
                Error(AccionDesconocidaErr, AccionVista);
        end;
        exit('');
    end;

    /// <summary>
    /// Olvida el cálculo de material guardado: la próxima vez que se pinte la pestaña se recalcula.
    /// La página la llama tras «Actualizar» y tras cualquier cambio hecho en otra pestaña.
    /// </summary>
    procedure Invalidar()
    begin
        Calculado := false;
        Clear(CalculoMaterial);
    end;

    /// <summary>
    /// Cálculo de material de las fabricaciones de las semanas de insumos de la configuración (todo
    /// el horizonte del plan si es 0): las del tablero y, a petición, lo pendiente del plan. Se hace una vez y se
    /// guarda: cambiar de semana o ver el detalle no lo repiten (hasta Invalidar).
    /// </summary>
    local procedure CalcularMaterial()
    var
        TempHorizonte: Record "PLF Plan Semanal" temporary;
        CalculoPlan: Codeunit "PLF Calculo Plan";
        GestionSecuenciacion: Codeunit "PLF Gestion Secuenciacion";
        Calendario: Codeunit "PLF Calendario";
        Desde: Date;
        Hasta: Date;
        Inicio: DateTime;
    begin
        if Calculado then
            exit;
        CalculoPlan.ConstruirHorizonteInsumos(TempHorizonte);
        Desde := Calendario.LunesSemana(WorkDate());
        Hasta := Desde + 6;
        if TempHorizonte.FindFirst() then begin
            Desde := TempHorizonte.Lunes;
            TempHorizonte.FindLast();
            Hasta := TempHorizonte.Lunes + 6;
        end;
        PeriodoCalculado := StrSubstNo(PeriodoTxt, Desde, Hasta);
        Inicio := CurrentDateTime();
        GestionSecuenciacion.CargarFabricaciones(Desde, Hasta, ConPendientePlan, TempFabricacion);
        DuracionFabricaciones := CurrentDateTime() - Inicio;
        Inicio := CurrentDateTime();
        CalculoMaterial.Calcular(Desde, Hasta, TempFabricacion, TempNecesidad, TempConsumo);
        DuracionMaterial := CurrentDateTime() - Inicio;
        TiemposPasosMaterial := CalculoMaterial.Tiempos();
        Calculado := true;
    end;

    /// <summary>
    /// Lee las semanas de un insumo (desde la fila actual hasta la última suya, donde deja el
    /// registro) y monta su objeto. Devuelve falso si es un producto propio, que no sale en insumos.
    /// Los graneles que llegan son los que se compran (sin L.M.).
    /// </summary>
    local procedure LeerInsumo(var TempSemana: Record "PLF Necesidad Material" temporary; var Producto: Record Item; var Insumo: JsonObject): Boolean
    var
        Celda: JsonObject;
        Celdas: JsonArray;
        NoProducto: Code[20];
        PrimeraFalta: Date;
        FechaPedido: Date;
        Fin: Boolean;
    begin
        Clear(Insumo);
        PrimeraFalta := 0D;
        NoProducto := TempSemana."No. Producto";
        if not Producto.Get(NoProducto) then
            Producto.Init();
        Insumo.Add('producto', NoProducto);
        Insumo.Add('descripcion', Producto.Description);
        Insumo.Add('clase', Format(Producto."Clase de articulo"));
        Insumo.Add('unidad', Producto."Base Unit of Measure");
        Insumo.Add('proveedor', Producto."Vendor No.");
        // Stock al empezar su primera semana = el de todos los almacenes más la distribuidora.
        Insumo.Add('stock', TempSemana."Existencias Inicio");
        Insumo.Add('stockSeguridad', TempSemana."Stock Seguridad");
        Insumo.Add('directiva', Format(TempSemana."Directiva Reaprov."));
        repeat
            Clear(Celda);
            Celda.Add('lunes', VistaComun.TextoFecha(TempSemana.Fecha));
            Celda.Add('bruta', TempSemana."Necesidad Bruta");
            Celda.Add('recepciones', TempSemana.Recepciones);
            Celda.Add('existenciasInicio', TempSemana."Existencias Inicio");
            Celda.Add('neta', TempSemana.Neta);
            Celda.Add('aPedir', TempSemana."A Pedir");
            Celda.Add('fechaRecepcion', VistaComun.TextoFecha(TempSemana."Fecha Recepcion"));
            Celda.Add('fechaPedido', VistaComun.TextoFecha(TempSemana."Fecha Pedido"));
            Celdas.Add(Celda);
            if (PrimeraFalta = 0D) and (TempSemana.Neta > 0) then begin
                PrimeraFalta := TempSemana.Fecha;
                FechaPedido := TempSemana."Fecha Pedido";
            end;
            Fin := TempSemana.Next() = 0;
            if not Fin and (TempSemana."No. Producto" <> NoProducto) then begin
                TempSemana.Next(-1);
                Fin := true;
            end;
        until Fin;
        Insumo.Add('primeraFalta', VistaComun.TextoFecha(PrimeraFalta));
        Insumo.Add('fechaPedido', VistaComun.TextoFecha(FechaPedido));
        Insumo.Add('celdas', Celdas);
        exit(not Producto.PLFEsProductoPropio());
    end;

    /// <summary>
    /// Abre el detalle de material con las fabricaciones que consumen el insumo en la semana (o en
    /// todo el horizonte si no hay semana).
    /// </summary>
    local procedure AbrirDetalle(NoProducto: Code[20]; Lunes: Date): Text
    var
        DetalleMaterial: Page "PLF Detalle Material";
    begin
        CalcularMaterial();
        TempConsumo.Reset();
        TempConsumo.SetCurrentKey("No. Componente", Fecha);
        TempConsumo.SetRange("No. Componente", NoProducto);
        if Lunes <> 0D then
            TempConsumo.SetRange(Fecha, Lunes, Lunes + 6);
        if TempConsumo.IsEmpty() then
            exit(StrSubstNo(SinConsumoMsg, NoProducto));
        DetalleMaterial.Cargar(TempConsumo, TempFabricacion);
        TempConsumo.Reset();
        DetalleMaterial.RunModal();
        exit('');
    end;

    /// <summary>
    /// Recalcula el material del horizonte y deja en la hoja de demanda la compra propuesta de cada
    /// insumo y semana, para crear desde ella los pedidos de compra.
    /// </summary>
    local procedure ProponerCompras(): Text
    var
        TempSemana: Record "PLF Necesidad Material" temporary;
    begin
        // Las compras se proponen siempre con los datos de este momento.
        Invalidar();
        CalcularMaterial();
        CalculoMaterial.ResumenSemanal(TempNecesidad, TempSemana);
        exit(CalculoMaterial.CrearPropuestaCompra(TempSemana));
    end;

    local procedure AbrirCompras(NoProducto: Code[20])
    var
        PurchaseLine: Record "Purchase Line";
    begin
        PurchaseLine.SetRange("Document Type", PurchaseLine."Document Type"::Order);
        PurchaseLine.SetRange(Type, PurchaseLine.Type::Item);
        PurchaseLine.SetRange("No.", NoProducto);
        PurchaseLine.SetFilter("Outstanding Qty. (Base)", '>0');
        Page.Run(Page::"Purchase Lines", PurchaseLine);
    end;
}
