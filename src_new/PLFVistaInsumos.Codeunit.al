namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Inventory.Item;
using Microsoft.Purchases.Document;

/// <summary>
/// Pestaña Insumos: por insumo y semana, necesidad, recepciones, neta, a pedir y fecha de pedido. Acciones: detalle y abrir compras.
/// </summary>
codeunit 53009 "PLF Vista Insumos"
{
    var
        VistaComun: Codeunit "PLF Vista Comun";
        VistaTok: Label 'insumos', Locked = true;
        DetalleTok: Label 'detalle', Locked = true;
        AbrirComprasTok: Label 'abrirCompras', Locked = true;
        DetalleLbl: Label 'Quién lo consume';
        AbrirComprasLbl: Label 'Compras pendientes';
        SinConsumoMsg: Label 'Ninguna fabricación consume %1 en ese periodo.', Comment = '%1 = nº de producto';
        AccionDesconocidaErr: Label 'La acción %1 no existe en esta pestaña.', Comment = '%1 = identificador de la acción';

    /// <summary>
    /// JSON de la vista: el sobre del horizonte con la semana de la fecha como foco y, por insumo con
    /// movimiento, su cabecera, la primera semana con falta y sus celdas por semana.
    /// </summary>
    procedure Construir(Fecha: Date) Datos: JsonObject
    var
        TempNecesidad: Record "PLF Necesidad Material" temporary;
        TempSemana: Record "PLF Necesidad Material" temporary;
        TempConsumo: Record "PLF Consumo Material" temporary;
        TempFabricacion: Record "PLF Fabricacion" temporary;
        Producto: Record Item;
        Configuracion: Record "PLF Configuracion";
        CalculoMaterial: Codeunit "PLF Calculo Material";
        Insumo: JsonObject;
        Insumos: JsonArray;
    begin
        Datos := VistaComun.SobreHorizonte(VistaTok, Fecha);
        VistaComun.AnadirAccion(Datos, DetalleTok, DetalleLbl, true);
        VistaComun.AnadirAccion(Datos, AbrirComprasTok, AbrirComprasLbl, true);

        CalcularMaterial(TempFabricacion, TempNecesidad, TempConsumo);
        CalculoMaterial.ResumenSemanal(TempNecesidad, TempSemana);
        Configuracion.LeerConfiguracion();
        Producto.SetLoadFields(Description, "Base Unit of Measure", "Vendor No.", "Clase de articulo");
        Producto.SetRange("Location Filter", Configuracion.Almacen);
        if TempSemana.FindSet() then
            repeat
                if LeerInsumo(TempSemana, Producto, Insumo) then
                    Insumos.Add(Insumo);
            until TempSemana.Next() = 0;
        Datos.Add('insumos', Insumos);
    end;

    /// <summary>
    /// Ejecuta una acción de la vista sobre la clave elegida (vacía si no hace falta). Devuelve el
    /// mensaje para la pantalla; vacío si no hay nada que decir.
    /// </summary>
    procedure Accion(IdAccion: Text; Clave: Text): Text
    var
        NoProducto: Code[20];
        Lunes: Date;
    begin
        VistaComun.LeerClave(Clave, false, NoProducto, Lunes);
        case IdAccion of
            DetalleTok:
                exit(AbrirDetalle(NoProducto, Lunes));
            AbrirComprasTok:
                AbrirCompras(NoProducto);
            else
                Error(AccionDesconocidaErr, IdAccion);
        end;
        exit('');
    end;

    /// <summary>
    /// Cálculo de material de todas las fabricaciones del horizonte del plan.
    /// </summary>
    local procedure CalcularMaterial(var TempFabricacion: Record "PLF Fabricacion" temporary; var TempNecesidad: Record "PLF Necesidad Material" temporary; var TempConsumo: Record "PLF Consumo Material" temporary)
    var
        TempHorizonte: Record "PLF Plan Semanal" temporary;
        CalculoPlan: Codeunit "PLF Calculo Plan";
        GestionSecuenciacion: Codeunit "PLF Gestion Secuenciacion";
        CalculoMaterial: Codeunit "PLF Calculo Material";
        Calendario: Codeunit "PLF Calendario";
        Desde: Date;
        Hasta: Date;
    begin
        CalculoPlan.ConstruirHorizonte(TempHorizonte);
        Desde := Calendario.LunesSemana(WorkDate());
        Hasta := Desde + 6;
        if TempHorizonte.FindFirst() then begin
            Desde := TempHorizonte.Lunes;
            TempHorizonte.FindLast();
            Hasta := TempHorizonte.Lunes + 6;
        end;
        GestionSecuenciacion.CargarFabricaciones(Desde, Hasta, TempFabricacion);
        CalculoMaterial.Calcular(Desde, Hasta, TempFabricacion, TempNecesidad, TempConsumo);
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
        if Producto.Get(NoProducto) then
            Producto.CalcFields(Inventory)
        else begin
            Producto.Init();
            Producto.Inventory := 0;
        end;
        Insumo.Add('producto', NoProducto);
        Insumo.Add('descripcion', Producto.Description);
        Insumo.Add('clase', Format(Producto."Clase de articulo"));
        Insumo.Add('unidad', Producto."Base Unit of Measure");
        Insumo.Add('proveedor', Producto."Vendor No.");
        Insumo.Add('stock', Producto.Inventory);
        Insumo.Add('stockSeguridad', TempSemana."Stock Seguridad");
        repeat
            Clear(Celda);
            Celda.Add('lunes', VistaComun.TextoFecha(TempSemana.Fecha));
            Celda.Add('bruta', TempSemana."Necesidad Bruta");
            Celda.Add('recepciones', TempSemana.Recepciones);
            Celda.Add('existenciasInicio', TempSemana."Existencias Inicio");
            Celda.Add('neta', TempSemana.Neta);
            Celda.Add('aPedir', TempSemana."A Pedir");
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
        TempNecesidad: Record "PLF Necesidad Material" temporary;
        TempConsumo: Record "PLF Consumo Material" temporary;
        TempFabricacion: Record "PLF Fabricacion" temporary;
        DetalleMaterial: Page "PLF Detalle Material";
    begin
        CalcularMaterial(TempFabricacion, TempNecesidad, TempConsumo);
        TempConsumo.SetCurrentKey("No. Componente", Fecha);
        TempConsumo.SetRange("No. Componente", NoProducto);
        if Lunes <> 0D then
            TempConsumo.SetRange(Fecha, Lunes, Lunes + 6);
        if TempConsumo.IsEmpty() then
            exit(StrSubstNo(SinConsumoMsg, NoProducto));
        DetalleMaterial.Cargar(TempConsumo, TempFabricacion);
        DetalleMaterial.RunModal();
        exit('');
    end;

    local procedure AbrirCompras(NoProducto: Code[20])
    var
        PurchaseLine: Record "Purchase Line";
        Configuracion: Record "PLF Configuracion";
    begin
        Configuracion.LeerConfiguracion();
        PurchaseLine.SetRange("Document Type", PurchaseLine."Document Type"::Order);
        PurchaseLine.SetRange(Type, PurchaseLine.Type::Item);
        PurchaseLine.SetRange("No.", NoProducto);
        PurchaseLine.SetRange("Location Code", Configuracion.Almacen);
        PurchaseLine.SetFilter("Outstanding Qty. (Base)", '>0');
        Page.Run(Page::"Purchase Lines", PurchaseLine);
    end;
}
