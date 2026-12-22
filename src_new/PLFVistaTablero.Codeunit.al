namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;
using Microsoft.Projects.Resources.Resource;

/// <summary>
/// Pestaña Tablero: líneas × días con capacidad, pedidos de ensamblado y propuestas con su material. Acciones: generar, crear pedidos de ensamblado, actualizar, abrir, detalle de material y por qué; y mover.
/// Guarda en memoria el cálculo de material de la última semana construida para el detalle de material.
/// </summary>
codeunit 53007 "PLF Vista Tablero"
{
    var
        TempFabricacion: Record "PLF Fabricacion" temporary;
        TempTarjeta: Record "PLF Fabricacion" temporary;
        TempConsumo: Record "PLF Consumo Material" temporary;
        Calendario: Codeunit "PLF Calendario";
        VistaComun: Codeunit "PLF Vista Comun";
        GestionSecuenciacion: Codeunit "PLF Gestion Secuenciacion";
        ClaveDeTarjeta: Dictionary of [Integer, Text];
        FabricacionDeClave: Dictionary of [Text, Integer];
        Construido: Boolean;
        VistaTok: Label 'tablero', Locked = true;
        PedidoTok: Label 'P:', Locked = true;
        PropuestaTok: Label 'S:', Locked = true;
        GenerarLbl: Label 'Generar propuesta';
        CrearPedidosLbl: Label 'Crear pedidos de ensamblado';
        ActualizarLbl: Label 'Actualizar';
        AbrirLbl: Label 'Abrir';
        DetalleMaterialLbl: Label 'Material';
        PorQueLbl: Label 'Por qué esta cantidad';
        AccionDesconocidaErr: Label 'La acción %1 no existe en el tablero.', Comment = '%1 = identificador de la acción';
        TarjetaNoEncontradaErr: Label 'La fabricación %1 ya no existe. Pulse Actualizar.', Comment = '%1 = clave de la fabricación';
        SinMaterialErr: Label 'No hay cálculo de material de la fabricación %1. Pulse Actualizar.', Comment = '%1 = clave de la fabricación';
        SinLineaTxt: Label 'Sin línea';
        CapacidadAvisoTxt: Label 'Pasa de su capacidad: %1 de %2 minutos.', Comment = '%1 = minutos ocupados, %2 = minutos de capacidad';
        SinCapacidadAvisoTxt: Label 'Tiene fabricaciones y la línea no tiene capacidad ese día.';
        CambioFormatoAvisoTxt: Label '%1 cambios de formato.', Comment = '%1 = número de cambios';
        LimpiezaAvisoTxt: Label '%1 limpiezas por cambio de granel.', Comment = '%1 = número de limpiezas';
        PropuestaMsg: Label 'Propuesta %1\Producto: %2 %3\Cantidad: %4\Línea: %5 · Día: %6 · Orden: %7\Semana del plan: %8 · Semanas que junta: %9', Comment = '%1 = nº de la propuesta, %2 = producto, %3 = descripción, %4 = cantidad, %5 = línea, %6 = día, %7 = orden en el día, %8 = semana, %9 = semanas que junta';
        SemanaDetalleTxt: Label 'Semana %1: %2', Comment = '%1 = semana ISO, %2 = explicación de la cantidad';

    /// <summary>
    /// JSON de la vista para la semana de la fecha: coloca lo pendiente del plan de esa semana, lee las
    /// fabricaciones con su material y devuelve líneas, días, celdas, tarjetas y lo que no se ha colocado.
    /// </summary>
    procedure Construir(Fecha: Date) Datos: JsonObject
    var
        ListaLineas: List of [Code[20]];
        SinColocar: JsonArray;
        Lunes: Date;
        HayPropuesta: Boolean;
    begin
        Lunes := Calendario.LunesSemana(Fecha);
        Datos := VistaComun.SobreSemana(VistaTok, Fecha);
        GestionSecuenciacion.ProponerSemana(Lunes);
        CalcularMaterial(Lunes);
        Calendario.Lineas(ListaLineas);

        TempTarjeta.Reset();
        TempTarjeta.DeleteAll();
        Clear(ClaveDeTarjeta);
        CargarPedidos(Lunes, ListaLineas, SinColocar);
        HayPropuesta := CargarPropuestas(Lunes, ListaLineas, SinColocar);

        Datos.Add('lineas', LineasJson(ListaLineas));
        AnadirDiasYCeldas(Datos, Lunes, ListaLineas);
        Datos.Add('tarjetas', TarjetasJson());
        Datos.Add('sinColocar', SinColocar);
        Datos.Add('hayPropuesta', HayPropuesta);

        VistaComun.AnadirAccion(Datos, 'generar', GenerarLbl, false);
        if HayPropuesta then
            VistaComun.AnadirAccion(Datos, 'crearPedidos', CrearPedidosLbl, false);
        VistaComun.AnadirAccion(Datos, 'actualizar', ActualizarLbl, false);
        VistaComun.AnadirAccion(Datos, 'abrir', AbrirLbl, true);
        VistaComun.AnadirAccion(Datos, 'detalleMaterial', DetalleMaterialLbl, true);
        VistaComun.AnadirAccion(Datos, 'porQue', PorQueLbl, true);
    end;

    /// <summary>
    /// Ejecuta una acción de la vista sobre la clave elegida (vacía si no hace falta). Devuelve el
    /// mensaje para la pantalla; vacío si no hay nada que decir.
    /// </summary>
    procedure Accion(IdAccion: Text; Clave: Text): Text
    begin
        case IdAccion of
            'generar':
                exit(GestionSecuenciacion.GenerarPropuesta());
            'crearPedidos':
                exit(GestionSecuenciacion.CrearPedidosPropuesta());
            'actualizar':
                exit('');
            'abrir':
                Abrir(Clave);
            'detalleMaterial':
                DetalleMaterial(Clave);
            'porQue':
                PorQue(Clave);
            else
                Error(AccionDesconocidaErr, IdAccion);
        end;
        exit('');
    end;

    /// <summary>
    /// Mueve una fabricación a una línea, día y posición (sin día, se le quita) y devuelve los avisos
    /// para la pantalla: cada uno {linea, dia, texto}.
    /// </summary>
    procedure Mover(Clave: Text; Linea: Code[20]; Dia: Date; Posicion: Integer) Avisos: JsonArray
    var
        Textos: List of [Text];
        Texto: Text;
        Aviso: JsonObject;
    begin
        Construido := false;
        Textos := GestionSecuenciacion.Mover(Clave, Linea, Dia, Posicion);
        foreach Texto in Textos do begin
            Clear(Aviso);
            Aviso.Add('linea', Linea);
            Aviso.Add('dia', VistaComun.TextoFecha(Dia));
            Aviso.Add('texto', Texto);
            Avisos.Add(Aviso);
        end;
    end;

    #region Fabricaciones de la semana

    /// <summary>
    /// Fabricaciones desde hoy hasta el domingo de la semana con su semáforo: el material se consume
    /// por orden desde hoy, así que el cálculo empieza hoy aunque se vea una semana posterior.
    /// </summary>
    local procedure CalcularMaterial(Lunes: Date)
    var
        TempNecesidad: Record "PLF Necesidad Material" temporary;
        CalculoMaterial: Codeunit "PLF Calculo Material";
    begin
        TempFabricacion.Reset();
        TempFabricacion.DeleteAll();
        TempConsumo.Reset();
        TempConsumo.DeleteAll();
        Clear(FabricacionDeClave);
        Construido := true;
        if Lunes + 6 < WorkDate() then
            exit;
        GestionSecuenciacion.CargarFabricaciones(WorkDate(), Lunes + 6, TempFabricacion);
        CalculoMaterial.Calcular(WorkDate(), Lunes + 6, TempFabricacion, TempNecesidad, TempConsumo);
    end;

    /// <summary>
    /// Tarjetas de los pedidos de ensamblado de embotellado de la semana: con día, en su celda; sin
    /// día, en «Pendiente de día» de su línea. Sin línea conocida van a «sin colocar».
    /// </summary>
    local procedure CargarPedidos(Lunes: Date; ListaLineas: List of [Code[20]]; var SinColocar: JsonArray)
    var
        Clave: Text;
        FechaTarjeta: Date;
    begin
        TempFabricacion.Reset();
        TempFabricacion.SetRange(Tipo, TempFabricacion.Tipo::Pedido);
        TempFabricacion.SetRange("Es Elaboracion", false);
        if TempFabricacion.FindSet() then
            repeat
                FechaTarjeta := TempFabricacion.Dia;
                if FechaTarjeta = 0D then
                    FechaTarjeta := TempFabricacion.Fecha;
                if (FechaTarjeta >= Lunes) and (FechaTarjeta <= Lunes + 6) then begin
                    Clave := PedidoTok + TempFabricacion."No. Documento";
                    FabricacionDeClave.Set(Clave, TempFabricacion."No. Mov.");
                    if ListaLineas.Contains(TempFabricacion.Linea) then
                        AnadirTarjeta(TempFabricacion, Clave, TempFabricacion.Linea, TempFabricacion."Estado Material")
                    else
                        AnadirSinColocar(SinColocar, Clave, TempFabricacion."No. Producto", TempFabricacion."Cantidad Base", SinLineaTxt);
                end;
            until TempFabricacion.Next() = 0;
        TempFabricacion.Reset();
    end;

    /// <summary>
    /// Tarjetas de la propuesta guardada de la semana: las colocadas en su celda, a las que se les ha
    /// quitado el día en «Pendiente de día» y las que no caben, en «sin colocar» con su motivo.
    /// Devuelve si hay alguna propuesta colocada (en cualquier semana) para crear pedidos de ensamblado.
    /// </summary>
    local procedure CargarPropuestas(Lunes: Date; ListaLineas: List of [Code[20]]; var SinColocar: JsonArray): Boolean
    var
        Propuesta: Record "PLF Fabricacion";
        Clave: Text;
    begin
        Propuesta.SetRange(Tipo, Propuesta.Tipo::Propuesta);
        Propuesta.SetRange(Estado, Propuesta.Estado::Colocada);
        Propuesta.SetRange(Dia, Lunes, Lunes + 6);
        if Propuesta.FindSet() then
            repeat
                Clave := PropuestaTok + Format(Propuesta."No. Mov.");
                if ListaLineas.Contains(Propuesta.Linea) then
                    AnadirTarjeta(Propuesta, Clave, Propuesta.Linea, EstadoMaterialPropuesta(Propuesta, Clave))
                else
                    AnadirSinColocar(SinColocar, Clave, Propuesta."No. Producto", Propuesta."Cantidad Base", SinLineaTxt);
            until Propuesta.Next() = 0;

        Propuesta.SetRange(Estado);
        Propuesta.SetRange(Dia, 0D);
        Propuesta.SetRange(Lunes, Lunes, Lunes + 6);
        if Propuesta.FindSet() then
            repeat
                Clave := PropuestaTok + Format(Propuesta."No. Mov.");
                if (Propuesta.Estado = Propuesta.Estado::Pendiente) and ListaLineas.Contains(Propuesta.Linea) then
                    AnadirTarjeta(Propuesta, Clave, Propuesta.Linea, EstadoMaterialPropuesta(Propuesta, Clave))
                else
                    AnadirSinColocar(SinColocar, Clave, Propuesta."No. Producto", Propuesta."Cantidad Base", Format(Propuesta.Estado));
            until Propuesta.Next() = 0;

        Propuesta.SetRange(Dia);
        Propuesta.SetRange(Lunes);
        Propuesta.SetRange(Estado, Propuesta.Estado::Colocada);
        exit(not Propuesta.IsEmpty());
    end;

    /// <summary>
    /// Semáforo de una propuesta guardada: el de su fabricación en el cálculo de material, que conserva
    /// el número de la propuesta. Si no ha entrado en el cálculo (día pasado), «Sin L.M.».
    /// </summary>
    local procedure EstadoMaterialPropuesta(Propuesta: Record "PLF Fabricacion"; Clave: Text): Enum "PLF Estado Material"
    begin
        if not TempFabricacion.Get(Propuesta."No. Mov.") or (TempFabricacion.Tipo <> TempFabricacion.Tipo::Propuesta) then
            exit(Propuesta."Estado Material"::"Sin LM");
        FabricacionDeClave.Set(Clave, TempFabricacion."No. Mov.");
        exit(TempFabricacion."Estado Material");
    end;

    local procedure AnadirTarjeta(Fabricacion: Record "PLF Fabricacion"; Clave: Text; Linea: Code[20]; EstadoMaterial: Enum "PLF Estado Material")
    begin
        TempTarjeta := Fabricacion;
        TempTarjeta."No. Mov." := ClaveDeTarjeta.Count() + 1;
        TempTarjeta.Linea := Linea;
        TempTarjeta."Estado Material" := EstadoMaterial;
        TempTarjeta.Insert();
        ClaveDeTarjeta.Add(TempTarjeta."No. Mov.", Clave);
    end;

    local procedure AnadirSinColocar(var SinColocar: JsonArray; Clave: Text; NoProducto: Code[20]; Cantidad: Decimal; Motivo: Text)
    var
        Elemento: JsonObject;
    begin
        Elemento.Add('clave', Clave);
        Elemento.Add('producto', NoProducto);
        Elemento.Add('cantidad', Cantidad);
        Elemento.Add('motivo', Motivo);
        SinColocar.Add(Elemento);
    end;

    #endregion

    #region JSON

    local procedure LineasJson(ListaLineas: List of [Code[20]]) Lineas: JsonArray
    var
        Recurso: Record Resource;
        Linea: Code[20];
        Elemento: JsonObject;
    begin
        Recurso.SetLoadFields(Name);
        foreach Linea in ListaLineas do begin
            Clear(Elemento);
            Elemento.Add('codigo', Linea);
            if Recurso.Get(Linea) then
                Elemento.Add('descripcion', Recurso.Name)
            else
                Elemento.Add('descripcion', '');
            Lineas.Add(Elemento);
        end;
    end;

    /// <summary>
    /// Días de la semana (los no laborables solo si tienen fabricaciones) y, por cada línea y día,
    /// la capacidad, lo ocupado y los avisos de la celda.
    /// </summary>
    local procedure AnadirDiasYCeldas(var Datos: JsonObject; Lunes: Date; ListaLineas: List of [Code[20]])
    var
        Dias: JsonArray;
        Celdas: JsonArray;
        DiaJson: JsonObject;
        Celda: JsonObject;
        Linea: Code[20];
        Dia: Date;
        Laborable: Boolean;
        Capacidad: Integer;
    begin
        TempTarjeta.Reset();
        TempTarjeta.SetCurrentKey(Linea, Dia, "Orden Dia");
        for Dia := Lunes to Lunes + 6 do begin
            Laborable := Calendario.EsLaborable(Dia);
            TempTarjeta.SetRange(Linea);
            TempTarjeta.SetRange(Dia, Dia);
            if Laborable or not TempTarjeta.IsEmpty() then begin
                Clear(DiaJson);
                DiaJson.Add('fecha', VistaComun.TextoFecha(Dia));
                DiaJson.Add('etiqueta', Format(Dia, 0, '<Weekday Text,3> <Day,2>/<Month,2>'));
                DiaJson.Add('laborable', Laborable);
                DiaJson.Add('pasado', Dia < WorkDate());
                Dias.Add(DiaJson);
                foreach Linea in ListaLineas do begin
                    Capacidad := Calendario.MinutosLinea(Linea, Dia);
                    TempTarjeta.SetRange(Linea, Linea);
                    TempTarjeta.CalcSums(Minutos);
                    Clear(Celda);
                    Celda.Add('linea', Linea);
                    Celda.Add('dia', VistaComun.TextoFecha(Dia));
                    Celda.Add('capacidadMin', Capacidad);
                    Celda.Add('ocupadoMin', TempTarjeta.Minutos);
                    Celda.Add('avisos', AvisosCelda(Capacidad, TempTarjeta.Minutos));
                    Celdas.Add(Celda);
                end;
            end;
        end;
        TempTarjeta.Reset();
        Datos.Add('dias', Dias);
        Datos.Add('celdas', Celdas);
    end;

    /// <summary>
    /// Avisos de la celda filtrada en TempTarjeta: capacidad superada o sin capacidad, y cambios de
    /// formato y de granel en el orden del día (un granel desconocido cuenta como cambio).
    /// </summary>
    local procedure AvisosCelda(Capacidad: Integer; Ocupado: Integer) Avisos: JsonArray
    var
        UltimoFormato: Code[20];
        UltimoGranel: Code[20];
        CambiosFormato: Integer;
        Limpiezas: Integer;
    begin
        if not TempTarjeta.FindSet() then
            exit;
        if Capacidad <= 0 then
            Avisos.Add(SinCapacidadAvisoTxt)
        else
            if Ocupado > Capacidad then
                Avisos.Add(StrSubstNo(CapacidadAvisoTxt, Ocupado, Capacidad));
        UltimoFormato := TempTarjeta."Cod. Formato";
        UltimoGranel := TempTarjeta.Granel;
        while TempTarjeta.Next() <> 0 do begin
            if TempTarjeta."Cod. Formato" <> UltimoFormato then
                CambiosFormato += 1;
            if (TempTarjeta.Granel <> UltimoGranel) or (TempTarjeta.Granel = '') then
                Limpiezas += 1;
            UltimoFormato := TempTarjeta."Cod. Formato";
            UltimoGranel := TempTarjeta.Granel;
        end;
        if CambiosFormato > 0 then
            Avisos.Add(StrSubstNo(CambioFormatoAvisoTxt, CambiosFormato));
        if Limpiezas > 0 then
            Avisos.Add(StrSubstNo(LimpiezaAvisoTxt, Limpiezas));
    end;

    local procedure TarjetasJson() Tarjetas: JsonArray
    var
        Tarjeta: JsonObject;
    begin
        TempTarjeta.Reset();
        TempTarjeta.SetCurrentKey(Linea, Dia, "Orden Dia");
        if TempTarjeta.FindSet() then
            repeat
                TempTarjeta.CalcFields("Descripcion Producto");
                Clear(Tarjeta);
                Tarjeta.Add('clave', ClaveDeTarjeta.Get(TempTarjeta."No. Mov."));
                if TempTarjeta.Tipo = TempTarjeta.Tipo::Pedido then
                    Tarjeta.Add('tipo', 'pedido')
                else
                    Tarjeta.Add('tipo', 'propuesta');
                if TempTarjeta.Origen = TempTarjeta.Origen::Manual then
                    Tarjeta.Add('origen', 'manual')
                else
                    Tarjeta.Add('origen', 'planificador');
                Tarjeta.Add('documento', TempTarjeta."No. Documento");
                Tarjeta.Add('producto', TempTarjeta."No. Producto");
                Tarjeta.Add('descripcion', TempTarjeta."Descripcion Producto");
                Tarjeta.Add('cantidad', TempTarjeta."Cantidad Base");
                Tarjeta.Add('minutos', TempTarjeta.Minutos);
                Tarjeta.Add('linea', TempTarjeta.Linea);
                Tarjeta.Add('dia', VistaComun.TextoFecha(TempTarjeta.Dia));
                Tarjeta.Add('orden', TempTarjeta."Orden Dia");
                Tarjeta.Add('formato', TempTarjeta."Cod. Formato");
                Tarjeta.Add('granel', TempTarjeta.Granel);
                Tarjeta.Add('material', TextoMaterial(TempTarjeta."Estado Material"));
                Tarjeta.Add('tarde', (TempTarjeta.Tipo = TempTarjeta.Tipo::Propuesta) and (TempTarjeta.Dia <> 0D) and
                    (TempTarjeta.Lunes <> 0D) and (Calendario.LunesSemana(TempTarjeta.Dia) > TempTarjeta.Lunes));
                Tarjetas.Add(Tarjeta);
            until TempTarjeta.Next() = 0;
        TempTarjeta.Reset();
    end;

    local procedure TextoMaterial(Estado: Enum "PLF Estado Material"): Text
    begin
        case Estado of
            Estado::Hay:
                exit('hay');
            Estado::Compra:
                exit('compra');
            Estado::Elaborar:
                exit('elaborar');
            Estado::Falta:
                exit('falta');
            else
                exit('sinlm');
        end;
    end;

    #endregion

    #region Acciones

    /// <summary>
    /// Abre el pedido de ensamblado de la tarjeta o, si es una propuesta, enseña sus datos.
    /// </summary>
    local procedure Abrir(Clave: Text)
    var
        CabEnsamblado: Record "Assembly Header";
        Propuesta: Record "PLF Fabricacion";
    begin
        if Clave.StartsWith(PedidoTok) then begin
            LeerPedido(Clave, CabEnsamblado);
            Page.Run(Page::"Assembly Order", CabEnsamblado);
            exit;
        end;
        LeerPropuesta(Clave, Propuesta);
        Propuesta.CalcFields("Descripcion Producto");
        Message(PropuestaMsg, Propuesta."No. Mov.", Propuesta."No. Producto", Propuesta."Descripcion Producto",
            Propuesta."Cantidad Base", Propuesta.Linea, Propuesta.Dia, Propuesta."Orden Dia",
            Calendario.EtiquetaSemana(Propuesta.Lunes), Propuesta."Semanas Juntas");
    end;

    /// <summary>
    /// De dónde sale la cantidad: para una propuesta, la explicación del plan de cada semana que junta;
    /// para un pedido de ensamblado, la de la semana de su vencimiento.
    /// </summary>
    local procedure PorQue(Clave: Text)
    var
        CabEnsamblado: Record "Assembly Header";
        Propuesta: Record "PLF Fabricacion";
        CalculoPlan: Codeunit "PLF Calculo Plan";
        Detalle: TextBuilder;
        NoProducto: Code[20];
        Lunes: Date;
        NumSemanas: Integer;
        Semana: Integer;
    begin
        NumSemanas := 1;
        if Clave.StartsWith(PedidoTok) then begin
            LeerPedido(Clave, CabEnsamblado);
            NoProducto := CabEnsamblado."Item No.";
            Lunes := Calendario.LunesSemana(CabEnsamblado."Due Date");
        end else begin
            LeerPropuesta(Clave, Propuesta);
            NoProducto := Propuesta."No. Producto";
            Lunes := Propuesta.Lunes;
            if Propuesta."Semanas Juntas" > 1 then
                NumSemanas := Propuesta."Semanas Juntas";
        end;
        for Semana := 0 to NumSemanas - 1 do
            Detalle.AppendLine(StrSubstNo(SemanaDetalleTxt, Calendario.EtiquetaSemana(Lunes + 7 * Semana),
                CalculoPlan.DetallePropuesta(NoProducto, Lunes + 7 * Semana)));
        Message(Detalle.ToText());
    end;

    /// <summary>
    /// Abre el detalle de material de la tarjeta con el cálculo de la última vez que se construyó la vista.
    /// </summary>
    local procedure DetalleMaterial(Clave: Text)
    var
        DetalleMaterialPagina: Page "PLF Detalle Material";
        NoMov: Integer;
    begin
        if not Construido or not FabricacionDeClave.Get(Clave, NoMov) then
            Error(SinMaterialErr, Clave);
        TempConsumo.Reset();
        TempConsumo.SetRange("No. Mov. Fabricacion", NoMov);
        DetalleMaterialPagina.Cargar(TempConsumo);
        DetalleMaterialPagina.RunModal();
        TempConsumo.Reset();
    end;

    local procedure LeerPedido(Clave: Text; var CabEnsamblado: Record "Assembly Header")
    begin
        if not CabEnsamblado.Get(CabEnsamblado."Document Type"::Order, CopyStr(Clave.Substring(3), 1, MaxStrLen(CabEnsamblado."No."))) then
            Error(TarjetaNoEncontradaErr, Clave);
    end;

    local procedure LeerPropuesta(Clave: Text; var Propuesta: Record "PLF Fabricacion")
    var
        NoMov: Integer;
    begin
        if not Clave.StartsWith(PropuestaTok) or not Evaluate(NoMov, Clave.Substring(3)) then
            Error(TarjetaNoEncontradaErr, Clave);
        if not Propuesta.Get(NoMov) then
            Error(TarjetaNoEncontradaErr, Clave);
    end;

    #endregion
}
