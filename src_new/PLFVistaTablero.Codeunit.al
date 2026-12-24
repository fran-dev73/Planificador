namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;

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
        // Lo que la última semana construida deja sin colocar, con su motivo y sus cifras.
        TempSinColocar: Record "PLF Fabricacion" temporary;
        // Guardan lo leído de BC mientras no se invaliden: mover una fabricación no relee.
        Calendario: Codeunit "PLF Calendario";
        GestionSecuenciacion: Codeunit "PLF Gestion Secuenciacion";
        CalculoMaterial: Codeunit "PLF Calculo Material";
        VistaComun: Codeunit "PLF Vista Comun";
        ClaveDeTarjeta: Dictionary of [Integer, Text];
        FabricacionDeClave: Dictionary of [Text, Integer];
        ClaveSinColocar: Dictionary of [Integer, Text];
        Construido: Boolean;
        // Si al montar la semana se ha propuesto algo: puede haber cambiado también otras semanas.
        CambioPropuesta: Boolean;
        // Semana del último cálculo de material: la vista de elaboraciones lo reutiliza.
        LunesCalculado: Date;
        GenerarLbl: Label 'Generar propuesta';
        CrearPedidosLbl: Label 'Crear pedidos de ensamblado';
        ActualizarLbl: Label 'Actualizar';
        AbrirLbl: Label 'Abrir';
        DetalleMaterialLbl: Label 'Material';
        PorQueLbl: Label 'Por qué esta cantidad';
        VerSinColocarLbl: Label 'Detalle sin colocar';
        AccionDesconocidaErr: Label 'La acción %1 no existe en el tablero.', Comment = '%1 = identificador de la acción';
        TarjetaNoEncontradaErr: Label 'La fabricación %1 ya no existe. Pulse Actualizar.', Comment = '%1 = clave de la fabricación';
        SinMaterialErr: Label 'No hay cálculo de material de la fabricación %1. Pulse Actualizar.', Comment = '%1 = clave de la fabricación';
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
        Inicio: DateTime;
        Momento: DateTime;
        DuracionProponer: Duration;
        DuracionMaterial: Duration;
        TiemposTxt: Label 'Proponer la semana: %1. Fabricaciones y material: %2 (%3). Pantalla: %4.', Comment = '%1 = tiempo de proponer, %2 = tiempo de fabricaciones y material, %3 = tiempo de cada paso del material, %4 = tiempo del resto';
    begin
        Inicio := CurrentDateTime();
        Lunes := Calendario.LunesSemana(Fecha);
        Datos := VistaComun.SobreSemana(Enum::"PLF Vista"::Tablero, Fecha);
        CambioPropuesta := GestionSecuenciacion.ProponerSemana(Lunes);
        Momento := CurrentDateTime();
        DuracionProponer := Momento - Inicio;
        CalcularMaterial(Lunes);
        DuracionMaterial := CurrentDateTime() - Momento;
        Momento := CurrentDateTime();
        Calendario.Lineas(ListaLineas);

        TempTarjeta.Reset();
        TempTarjeta.DeleteAll();
        Clear(ClaveDeTarjeta);
        TempSinColocar.Reset();
        TempSinColocar.DeleteAll();
        Clear(ClaveSinColocar);
        CargarPedidos(Lunes, ListaLineas);
        HayPropuesta := CargarPropuestas(Lunes, ListaLineas);
        SinColocar := SinColocarJson(Lunes);

        Datos.Add('lineas', LineasJson(ListaLineas));
        AnadirDiasYCeldas(Datos, Lunes, ListaLineas);
        Datos.Add('tarjetas', TarjetasJson());
        Datos.Add('sinColocar', SinColocar);
        Datos.Add('hayPropuesta', HayPropuesta);
        // Dónde se va el tiempo al montar la semana (se ve en el botón «?» y en la leyenda).
        Datos.Add('tiempos', StrSubstNo(TiemposTxt, Round(DuracionProponer, 100), Round(DuracionMaterial, 100), CalculoMaterial.Tiempos(),
            Round(CurrentDateTime() - Momento, 100)));

        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::Generar, GenerarLbl, false);
        if HayPropuesta then
            VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::CrearPedidos, CrearPedidosLbl, false);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::Actualizar, ActualizarLbl, false);
        if SinColocar.Count() > 0 then
            VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::SinColocar, VerSinColocarLbl, false);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::Abrir, AbrirLbl, true);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::DetalleMaterial, DetalleMaterialLbl, true);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::PorQue, PorQueLbl, true);
    end;

    /// <summary>
    /// Ejecuta una acción de la vista sobre la clave elegida (vacía si no hace falta). Devuelve el
    /// mensaje para la pantalla; vacío si no hay nada que decir.
    /// </summary>
    procedure Accion(AccionVista: Enum "PLF Accion Vista"; Clave: Text): Text
    begin
        case AccionVista of
            AccionVista::Generar:
                exit(GestionSecuenciacion.GenerarPropuesta());
            AccionVista::CrearPedidos:
                exit(GestionSecuenciacion.CrearPedidosPropuesta());
            AccionVista::Actualizar:
                exit('');
            AccionVista::Abrir:
                Abrir(Clave);
            AccionVista::DetalleMaterial:
                DetalleMaterial(Clave);
            AccionVista::PorQue:
                PorQue(Clave);
            AccionVista::SinColocar:
                VerSinColocar();
            else
                Error(AccionDesconocidaErr, AccionVista);
        end;
        exit('');
    end;

    /// <summary>
    /// JSON de la vista de elaboraciones de la semana de la fecha: por fabricación de la semana, de
    /// qué elaboración (pedido de ensamblado o propuesta), stock o nada sale su granel y si llega. Reutiliza el cálculo del tablero si es de la misma semana.
    /// </summary>
    procedure ConstruirElaboraciones(Fecha: Date) Datos: JsonObject
    var
        TempRelacion: Record "PLF Consumo Material" temporary;
        Lunes: Date;
    begin
        Lunes := Calendario.LunesSemana(Fecha);
        Datos := VistaComun.SobreSemana(Enum::"PLF Vista"::Elaboraciones, Fecha);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::Actualizar, ActualizarLbl, false);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::Abrir, AbrirLbl, true);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::DetalleMaterial, DetalleMaterialLbl, true);
        if not Construido or (LunesCalculado <> Lunes) then begin
            CambioPropuesta := GestionSecuenciacion.ProponerSemana(Lunes);
            CalcularMaterial(Lunes);
        end;
        CalculoMaterial.RelacionElaboraciones(TempRelacion);
        Datos.Add('fabricaciones', ElaboracionesJson(TempRelacion, Lunes));
    end;

    /// <summary>
    /// Por fabricación de la semana que consume algo que se elabora: sus datos y, por granel, lo que
    /// necesita y de dónde sale (stock, elaboración o nada), con si la elaboración llega a tiempo:
    /// antes del día (ok), el mismo día (justo) o después (tarde).
    /// </summary>
    local procedure ElaboracionesJson(var TempRelacion: Record "PLF Consumo Material" temporary; Lunes: Date) Fabricaciones: JsonArray
    var
        TempFab: Record "PLF Fabricacion" temporary;
        Producto: Record Item;
        Fabricacion: JsonObject;
        Graneles: JsonArray;
        Granel: JsonObject;
        Origenes: JsonArray;
        FabricacionAnterior: Integer;
        ComponenteAnterior: Code[20];
        Necesita: Decimal;
    begin
        TempFab.Copy(TempFabricacion, true);
        TempFab.Reset();
        Producto.SetLoadFields(Description);
        TempRelacion.SetRange(Fecha, Lunes, Lunes + 6);
        FabricacionAnterior := 0;
        if TempRelacion.FindSet() then
            repeat
                if TempRelacion."No. Mov. Fabricacion" <> FabricacionAnterior then begin
                    CerrarGranel(Graneles, Granel, Origenes, Necesita);
                    CerrarFabricacion(Fabricaciones, Fabricacion, Graneles);
                    FabricacionAnterior := TempRelacion."No. Mov. Fabricacion";
                    ComponenteAnterior := '';
                    FabricacionRelacionJson(Fabricacion, TempFab, FabricacionAnterior, TempRelacion.Fecha);
                end;
                if TempRelacion."No. Componente" <> ComponenteAnterior then begin
                    CerrarGranel(Graneles, Granel, Origenes, Necesita);
                    ComponenteAnterior := TempRelacion."No. Componente";
                    Granel.Add('granel', ComponenteAnterior);
                    if Producto.Get(ComponenteAnterior) then
                        Granel.Add('descripcion', Producto.Description);
                end;
                Necesita += TempRelacion.Necesidad + TempRelacion.Falta;
                Origenes.Add(OrigenJson(TempFab, TempRelacion));
            until TempRelacion.Next() = 0;
        CerrarGranel(Graneles, Granel, Origenes, Necesita);
        CerrarFabricacion(Fabricaciones, Fabricacion, Graneles);
        TempRelacion.Reset();
    end;

    local procedure FabricacionRelacionJson(var Fabricacion: JsonObject; var TempFab: Record "PLF Fabricacion" temporary; NoMov: Integer; Fecha: Date)
    var
        Clave: Text;
    begin
        TempFab.Get(NoMov);
        TempFab.CalcFields("Descripcion Producto");
        Clave := TempFab.ClaveTarjeta();
        FabricacionDeClave.Set(Clave, NoMov);
        Fabricacion.Add('clave', Clave);
        Fabricacion.Add('tipo', VistaComun.Identificador(TempFab.Tipo));
        Fabricacion.Add('origen', VistaComun.Identificador(TempFab.Origen));
        Fabricacion.Add('documento', TempFab."No. Documento");
        Fabricacion.Add('producto', TempFab."No. Producto");
        Fabricacion.Add('descripcion', TempFab."Descripcion Producto");
        Fabricacion.Add('linea', TempFab.Linea);
        Fabricacion.Add('fecha', VistaComun.TextoFecha(Fecha));
        Fabricacion.Add('cantidad', TempFab."Cantidad Base");
        Fabricacion.Add('material', VistaComun.Identificador(TempFab."Estado Material"));
    end;

    /// <summary>
    /// De dónde sale una parte de lo que necesita: stock (0), nada (-1) o una elaboración (pedido de
    /// ensamblado o propuesta) con su fecha, estado de material y si llega a tiempo.
    /// </summary>
    local procedure OrigenJson(var TempFab: Record "PLF Fabricacion" temporary; TempRelacion: Record "PLF Consumo Material" temporary) Origen: JsonObject
    var
        Clave: Text;
    begin
        Origen.Add('cantidad', TempRelacion.Necesidad + TempRelacion.Falta);
        case TempRelacion."No. Mov. Origen" of
            0:
                Origen.Add('tipo', 'stock');
            -1:
                Origen.Add('tipo', 'falta');
            else begin
                TempFab.Get(TempRelacion."No. Mov. Origen");
                Clave := TempFab.ClaveTarjeta();
                FabricacionDeClave.Set(Clave, TempFab."No. Mov.");
                Origen.Add('tipo', VistaComun.Identificador(TempFab.Tipo));
                Origen.Add('clave', Clave);
                Origen.Add('documento', TempFab."No. Documento");
                Origen.Add('fecha', VistaComun.TextoFecha(TempFab.Fecha));
                Origen.Add('material', VistaComun.Identificador(TempFab."Estado Material"));
                case true of
                    TempFab.Fecha < TempRelacion.Fecha:
                        Origen.Add('plazo', 'ok');
                    TempFab.Fecha = TempRelacion.Fecha:
                        Origen.Add('plazo', 'justo');
                    else
                        Origen.Add('plazo', 'tarde');
                end;
            end;
        end;
    end;

    local procedure CerrarGranel(var Graneles: JsonArray; var Granel: JsonObject; var Origenes: JsonArray; var Necesita: Decimal)
    begin
        if Origenes.Count() = 0 then
            exit;
        Granel.Add('necesita', Necesita);
        Granel.Add('origenes', Origenes);
        Graneles.Add(Granel);
        Clear(Granel);
        Clear(Origenes);
        Necesita := 0;
    end;

    local procedure CerrarFabricacion(var Fabricaciones: JsonArray; var Fabricacion: JsonObject; var Graneles: JsonArray)
    begin
        if Graneles.Count() = 0 then
            exit;
        Fabricacion.Add('graneles', Graneles);
        Fabricaciones.Add(Fabricacion);
        Clear(Fabricacion);
        Clear(Graneles);
    end;

    /// <summary>
    /// Si la última vez que se montó una semana cambió la propuesta: lo ya montado de otras semanas
    /// del tablero no vale. Al consultarlo se olvida.
    /// </summary>
    procedure HaCambiadoPropuesta() Cambio: Boolean
    begin
        Cambio := CambioPropuesta;
        CambioPropuesta := false;
    end;

    /// <summary>
    /// Olvida lo leído de BC (configuración, calendario, productos, stock, L.M. y pedidos): lo
    /// siguiente se calcula con los datos de ese momento. La página lo llama antes de cada acción
    /// que cambia datos, también Actualizar; mover no lo necesita.
    /// </summary>
    procedure Invalidar()
    begin
        Construido := false;
        Clear(Calendario);
        Clear(GestionSecuenciacion);
        Clear(CalculoMaterial);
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
    /// por orden desde hoy, así que el cálculo empieza hoy aunque se vea una semana posterior. Llega
    /// hasta el margen de las elaboraciones para que una abierta que termina después del domingo
    /// cuente como tarde (Node).
    /// </summary>
    local procedure CalcularMaterial(Lunes: Date)
    var
        TempNecesidad: Record "PLF Necesidad Material" temporary;
        UltimoDia: Date;
    begin
        TempFabricacion.Reset();
        TempFabricacion.DeleteAll();
        TempConsumo.Reset();
        TempConsumo.DeleteAll();
        Clear(FabricacionDeClave);
        Construido := true;
        LunesCalculado := Lunes;
        if Lunes + 6 < WorkDate() then
            exit;
        UltimoDia := CalculoMaterial.UltimoDiaConMargen(Lunes + 6);
        GestionSecuenciacion.CargarFabricaciones(WorkDate(), UltimoDia, TempFabricacion);
        CalculoMaterial.Calcular(WorkDate(), UltimoDia, TempFabricacion, TempNecesidad, TempConsumo);
    end;

    /// <summary>
    /// Tarjetas de los pedidos de ensamblado de embotellado de la semana, en la celda del día de su
    /// vencimiento. Sin línea conocida van a «sin colocar».
    /// </summary>
    local procedure CargarPedidos(Lunes: Date; ListaLineas: List of [Code[20]])
    var
        Clave: Text;
    begin
        TempFabricacion.Reset();
        TempFabricacion.SetRange(Tipo, TempFabricacion.Tipo::Pedido);
        TempFabricacion.SetRange("Es Elaboracion", false);
        // Los de la semana: con día en su celda y sin día en «Pendiente de día».
        TempFabricacion.SetRange(Lunes, Lunes);
        if TempFabricacion.FindSet() then
            repeat
                Clave := TempFabricacion.ClaveTarjeta();
                FabricacionDeClave.Set(Clave, TempFabricacion."No. Mov.");
                if ListaLineas.Contains(TempFabricacion.Linea) then
                    AnadirTarjeta(TempFabricacion, Clave, TempFabricacion.Linea, TempFabricacion."Estado Material")
                else
                    AnadirSinColocar(TempFabricacion, Clave, Enum::"PLF Motivo Sin Colocar"::PedidoOtraLinea);
            until TempFabricacion.Next() = 0;
        TempFabricacion.Reset();
    end;

    /// <summary>
    /// Tarjetas de la propuesta guardada de la semana: las colocadas en su celda; en «Pendiente de día»
    /// solo las propuestas sin día de esta semana (Fecha, el lunes de la semana en que se
    /// desprogramaron o su semana del plan), y las que no caben, en «sin colocar» con su motivo.
    /// Devuelve si hay alguna propuesta colocada (en cualquier semana) para crear pedidos de ensamblado.
    /// </summary>
    local procedure CargarPropuestas(Lunes: Date; ListaLineas: List of [Code[20]]): Boolean
    var
        Propuesta: Record "PLF Fabricacion";
        Clave: Text;
    begin
        Propuesta.SetRange(Tipo, Propuesta.Tipo::Propuesta);
        Propuesta.SetRange(Estado, Propuesta.Estado::Colocada);
        Propuesta.SetRange(Dia, Lunes, Lunes + 6);
        if Propuesta.FindSet() then
            repeat
                Clave := Propuesta.ClaveTarjeta();
                if ListaLineas.Contains(Propuesta.Linea) then
                    AnadirTarjeta(Propuesta, Clave, Propuesta.Linea, EstadoMaterialPropuesta(Propuesta, Clave))
                else
                    AnadirSinColocar(Propuesta, Clave, MotivoSinColocar(Propuesta, ListaLineas));
            until Propuesta.Next() = 0;

        Propuesta.SetRange(Estado);
        Propuesta.SetRange(Dia, 0D);
        Propuesta.SetRange(Fecha, Lunes, Lunes + 6);
        if Propuesta.FindSet() then
            repeat
                Clave := Propuesta.ClaveTarjeta();
                if (Propuesta.Estado = Propuesta.Estado::Pendiente) and ListaLineas.Contains(Propuesta.Linea) then
                    AnadirTarjeta(Propuesta, Clave, Propuesta.Linea, EstadoMaterialPropuesta(Propuesta, Clave))
                else
                    AnadirSinColocar(Propuesta, Clave, MotivoSinColocar(Propuesta, ListaLineas));
            until Propuesta.Next() = 0;

        Propuesta.SetRange(Dia);
        Propuesta.SetRange(Fecha);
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

    /// <summary>
    /// Por qué una propuesta no está colocada: el formato sin línea, una línea que no es de
    /// embotellado o está bloqueada, el formato sin velocidad o que no cabe (SinColocarJson lo
    /// precisa con los minutos).
    /// </summary>
    local procedure MotivoSinColocar(Propuesta: Record "PLF Fabricacion"; ListaLineas: List of [Code[20]]): Enum "PLF Motivo Sin Colocar"
    begin
        if Propuesta.Linea = '' then
            exit(Enum::"PLF Motivo Sin Colocar"::FormatoSinLinea);
        if not ListaLineas.Contains(Propuesta.Linea) then
            exit(Enum::"PLF Motivo Sin Colocar"::LineaNoValida);
        case Propuesta.Estado of
            Propuesta.Estado::"Sin velocidad":
                exit(Enum::"PLF Motivo Sin Colocar"::SinVelocidad);
            Propuesta.Estado::"Sin capacidad":
                exit(Enum::"PLF Motivo Sin Colocar"::NoCabeEnUnDia);
        end;
        exit(Enum::"PLF Motivo Sin Colocar"::Otro);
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

    /// <summary>
    /// Guarda en TempSinColocar la fabricación que no va a ninguna celda, con su motivo y los datos
    /// de su formato.
    /// </summary>
    local procedure AnadirSinColocar(Fabricacion: Record "PLF Fabricacion"; Clave: Text; Motivo: Enum "PLF Motivo Sin Colocar")
    var
        Formato: Record "PLF Formato";
    begin
        TempSinColocar := Fabricacion;
        TempSinColocar."No. Mov." := ClaveSinColocar.Count() + 1;
        TempSinColocar."Motivo Sin Colocar" := Motivo;
        Formato.SetLoadFields(Linea, "Botellas Hora");
        if (Fabricacion."Cod. Formato" <> '') and Formato.Get(Fabricacion."Cod. Formato") then begin
            TempSinColocar."Linea Formato" := Formato.Linea;
            TempSinColocar."Botellas Hora" := Formato."Botellas Hora";
        end;
        TempSinColocar.Insert();
        ClaveSinColocar.Add(TempSinColocar."No. Mov.", Clave);
    end;

    /// <summary>
    /// Completa lo que queda sin colocar con los minutos de la línea de su formato (el mejor día de
    /// la semana y el día con más hueco desde mañana, según las tarjetas), precisa si no cabe en un
    /// día o no queda hueco, escribe el detalle y devuelve los elementos para la pantalla, cada uno
    /// con su motivo y la línea de su formato, a la que se puede arrastrar (vacía si no tiene).
    /// </summary>
    local procedure SinColocarJson(Lunes: Date) SinColocar: JsonArray
    var
        Elemento: JsonObject;
        MinutosMejorDia: Integer;
    begin
        MinutosMejorDia := MaxMinutosDia(Lunes);
        TempSinColocar.Reset();
        if TempSinColocar.FindSet() then
            repeat
                TempSinColocar."Minutos Mejor Dia" := MinutosMejorDia;
                if TempSinColocar."Linea Formato" <> '' then
                    TempSinColocar."Minutos Libres" := MaxMinutosLibres(TempSinColocar."Linea Formato", Lunes);
                if TempSinColocar."Motivo Sin Colocar" = TempSinColocar."Motivo Sin Colocar"::NoCabeEnUnDia then
                    case true of
                        MinutosMejorDia = 0:
                            TempSinColocar."Motivo Sin Colocar" := TempSinColocar."Motivo Sin Colocar"::SinMinutos;
                        TempSinColocar.Minutos <= TempSinColocar."Minutos Libres":
                            TempSinColocar."Motivo Sin Colocar" := TempSinColocar."Motivo Sin Colocar"::CabeAhora;
                        TempSinColocar.Minutos <= MinutosMejorDia:
                            TempSinColocar."Motivo Sin Colocar" := TempSinColocar."Motivo Sin Colocar"::SinHueco;
                    end;
                TempSinColocar."Detalle Motivo" := CopyStr(DetalleMotivo(TempSinColocar), 1, MaxStrLen(TempSinColocar."Detalle Motivo"));
                TempSinColocar.Modify();
                TempSinColocar.CalcFields("Descripcion Producto", "Detalle Propuesta Plan");
                Clear(Elemento);
                Elemento.Add('clave', ClaveSinColocar.Get(TempSinColocar."No. Mov."));
                Elemento.Add('tipo', VistaComun.Identificador(TempSinColocar.Tipo));
                Elemento.Add('producto', TempSinColocar."No. Producto");
                Elemento.Add('descripcion', TempSinColocar."Descripcion Producto");
                Elemento.Add('cantidad', TempSinColocar."Cantidad Base");
                Elemento.Add('tipoMotivo', Format(TempSinColocar."Motivo Sin Colocar"));
                Elemento.Add('motivo', TempSinColocar."Detalle Motivo");
                Elemento.Add('lineaFormato', TempSinColocar."Linea Formato");
                Elemento.Add('origen', OrigenSinColocar(TempSinColocar));
                SinColocar.Add(Elemento);
            until TempSinColocar.Next() = 0;
    end;

    /// <summary>
    /// De dónde sale lo que queda sin colocar, para comprobarlo: el pedido de ensamblado, o la
    /// semana del plan que lo propone y por qué (con las cifras del plan).
    /// </summary>
    local procedure OrigenSinColocar(TempFabricacionSinColocar: Record "PLF Fabricacion" temporary) Origen: Text
    var
        OrigenPedidoTxt: Label 'Pedido de ensamblado %1.', Comment = '%1 = nº del pedido de ensamblado';
        OrigenVentaTxt: Label ' Hace falta para un pedido de venta del %1.', Comment = '%1 = fecha del pedido de venta';
        OrigenPlanTxt: Label 'Plan de la semana del %1 (%2 sem. juntas). %3', Comment = '%1 = lunes de la semana del plan, %2 = semanas que junta, %3 = por qué la propone el plan';
    begin
        if TempFabricacionSinColocar.Tipo = TempFabricacionSinColocar.Tipo::Pedido then
            exit(StrSubstNo(OrigenPedidoTxt, TempFabricacionSinColocar."No. Documento"));
        Origen := StrSubstNo(OrigenPlanTxt, TempFabricacionSinColocar.Lunes, TempFabricacionSinColocar."Semanas Juntas", TempFabricacionSinColocar."Detalle Propuesta Plan");
        if TempFabricacionSinColocar."Fecha Limite Pedido" <> 0D then
            Origen += StrSubstNo(OrigenVentaTxt, TempFabricacionSinColocar."Fecha Limite Pedido");
    end;

    /// <summary>
    /// Texto del motivo con los datos para arreglarlo.
    /// </summary>
    local procedure DetalleMotivo(TempFabricacionSinColocar: Record "PLF Fabricacion" temporary): Text
    var
        SinFormatoTxt: Label 'El producto no tiene formato: póngaselo en su ficha.';
        FormatoSinLineaTxt: Label 'El formato %1 no tiene línea: póngasela en la ficha del formato.', Comment = '%1 = formato';
        LineaNoValidaTxt: Label 'La línea %1 del formato %2 no está en las líneas de embotellado o está bloqueada.', Comment = '%1 = línea, %2 = formato';
        PedidoOtraLineaTxt: Label 'El pedido de ensamblado %1 tiene la línea «%2», que no es ninguna línea de embotellado. Arrástrelo a un día de la línea %3 (la de su formato %4) para corregirla.', Comment = '%1 = pedido de ensamblado, %2 = línea del pedido, %3 = línea del formato, %4 = formato';
        SinVelocidadTxt: Label 'El formato %1 no tiene botellas por hora: póngaselas en la ficha del formato.', Comment = '%1 = formato';
        SinMinutosTxt: Label 'Ningún día de esta semana tiene minutos de línea: revise en la configuración los minutos por día de la semana, el porcentaje de capacidad útil y el calendario.';
        NoCabeEnUnDiaTxt: Label 'Necesita %1 min (%2 uds. a %3 botellas/h) y el mejor día de la semana tiene %4 min útiles. Arrástrela a un día de la línea %5 o revise la velocidad del formato, los minutos por día y el porcentaje de capacidad útil.', Comment = '%1 = minutos que necesita, %2 = cantidad, %3 = botellas por hora, %4 = minutos útiles del mejor día, %5 = línea';
        SinHuecoTxt: Label 'Necesita %1 min en la línea %2 y el día con más hueco de la semana (desde mañana) tiene %3 min libres: el resto ya está ocupado.', Comment = '%1 = minutos que necesita, %2 = línea, %3 = minutos libres';
        CabeAhoraTxt: Label 'Al generar la propuesta no cabía; ahora necesita %1 min y la línea %2 tiene un día con %3 min libres. Pulse Generar propuesta o arrástrela a ese día.', Comment = '%1 = minutos que necesita, %2 = línea, %3 = minutos libres';
    begin
        case TempFabricacionSinColocar."Motivo Sin Colocar" of
            TempFabricacionSinColocar."Motivo Sin Colocar"::FormatoSinLinea:
                begin
                    if TempFabricacionSinColocar."Cod. Formato" = '' then
                        exit(SinFormatoTxt);
                    exit(StrSubstNo(FormatoSinLineaTxt, TempFabricacionSinColocar."Cod. Formato"));
                end;
            TempFabricacionSinColocar."Motivo Sin Colocar"::LineaNoValida:
                exit(StrSubstNo(LineaNoValidaTxt, TempFabricacionSinColocar.Linea, TempFabricacionSinColocar."Cod. Formato"));
            TempFabricacionSinColocar."Motivo Sin Colocar"::PedidoOtraLinea:
                exit(StrSubstNo(PedidoOtraLineaTxt, TempFabricacionSinColocar."No. Documento", TempFabricacionSinColocar.Linea,
                    TempFabricacionSinColocar."Linea Formato", TempFabricacionSinColocar."Cod. Formato"));
            TempFabricacionSinColocar."Motivo Sin Colocar"::SinVelocidad:
                exit(StrSubstNo(SinVelocidadTxt, TempFabricacionSinColocar."Cod. Formato"));
            TempFabricacionSinColocar."Motivo Sin Colocar"::SinMinutos:
                exit(SinMinutosTxt);
            TempFabricacionSinColocar."Motivo Sin Colocar"::NoCabeEnUnDia:
                exit(StrSubstNo(NoCabeEnUnDiaTxt, TempFabricacionSinColocar.Minutos, TempFabricacionSinColocar."Cantidad Base",
                    TempFabricacionSinColocar."Botellas Hora", TempFabricacionSinColocar."Minutos Mejor Dia", TempFabricacionSinColocar."Linea Formato"));
            TempFabricacionSinColocar."Motivo Sin Colocar"::SinHueco:
                exit(StrSubstNo(SinHuecoTxt, TempFabricacionSinColocar.Minutos, TempFabricacionSinColocar."Linea Formato", TempFabricacionSinColocar."Minutos Libres"));
            TempFabricacionSinColocar."Motivo Sin Colocar"::CabeAhora:
                exit(StrSubstNo(CabeAhoraTxt, TempFabricacionSinColocar.Minutos, TempFabricacionSinColocar."Linea Formato", TempFabricacionSinColocar."Minutos Libres"));
        end;
        exit(Format(TempFabricacionSinColocar.Estado));
    end;

    /// <summary>
    /// Minutos útiles del día de la semana con más capacidad (todas las líneas tienen los mismos).
    /// </summary>
    local procedure MaxMinutosDia(Lunes: Date) MaxMinutos: Integer
    var
        Dia: Date;
    begin
        for Dia := Lunes to Lunes + 6 do
            if Calendario.MinutosDia(Dia) > MaxMinutos then
                MaxMinutos := Calendario.MinutosDia(Dia);
    end;

    /// <summary>
    /// Minutos libres de la línea el día de la semana con más hueco, desde mañana (antes no se
    /// coloca nada): los útiles del día menos los de sus tarjetas.
    /// </summary>
    local procedure MaxMinutosLibres(Linea: Code[20]; Lunes: Date) MaxLibres: Integer
    var
        Dia: Date;
        PrimerDia: Date;
        Libres: Integer;
    begin
        PrimerDia := WorkDate() + 1;
        if PrimerDia < Lunes then
            PrimerDia := Lunes;
        TempTarjeta.Reset();
        TempTarjeta.SetCurrentKey(Linea, Dia, "Orden Dia");
        TempTarjeta.SetRange(Linea, Linea);
        for Dia := PrimerDia to Lunes + 6 do
            if Calendario.MinutosDia(Dia) > 0 then begin
                TempTarjeta.SetRange(Dia, Dia);
                TempTarjeta.CalcSums(Minutos);
                Libres := Calendario.MinutosDia(Dia) - TempTarjeta.Minutos;
                if Libres > MaxLibres then
                    MaxLibres := Libres;
            end;
        TempTarjeta.Reset();
    end;

    /// <summary>
    /// Abre la lista de lo que la última semana construida deja sin colocar, con su motivo y sus cifras.
    /// </summary>
    local procedure VerSinColocar()
    var
        SinColocarPagina: Page "PLF Sin Colocar";
    begin
        TempSinColocar.Reset();
        SinColocarPagina.Cargar(TempSinColocar);
        SinColocarPagina.RunModal();
    end;

    #endregion

    #region JSON

    local procedure LineasJson(ListaLineas: List of [Code[20]]) Lineas: JsonArray
    var
        Linea: Record "PLF Linea";
        CodLinea: Code[20];
        Elemento: JsonObject;
    begin
        Linea.SetLoadFields(Descripcion);
        foreach CodLinea in ListaLineas do begin
            Clear(Elemento);
            Elemento.Add('codigo', CodLinea);
            if Linea.Get(CodLinea) then
                Elemento.Add('descripcion', Linea.Descripcion)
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
        TextoCalendario: Text;
    begin
        TempTarjeta.Reset();
        TempTarjeta.SetCurrentKey(Linea, Dia, "Orden Dia");
        for Dia := Lunes to Lunes + 6 do begin
            Laborable := Calendario.EsLaborable(Dia);
            Capacidad := Calendario.MinutosDia(Dia);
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
        Datos.Add('conCalendario', Calendario.OrigenCalendario(TextoCalendario));
        Datos.Add('calendario', TextoCalendario);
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
                Tarjeta.Add('tipo', VistaComun.Identificador(TempTarjeta.Tipo));
                Tarjeta.Add('origen', VistaComun.Identificador(TempTarjeta.Origen));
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
                Tarjeta.Add('material', VistaComun.Identificador(TempTarjeta."Estado Material"));
                Tarjeta.Add('tarde', (TempTarjeta.Tipo = TempTarjeta.Tipo::Propuesta) and (TempTarjeta.Dia <> 0D) and
                    (TempTarjeta.Lunes <> 0D) and (Calendario.LunesSemana(TempTarjeta.Dia) > TempTarjeta.Lunes));
                Tarjeta.Add('fechaPedido', VistaComun.TextoFecha(TempTarjeta."Fecha Limite Pedido"));
                Tarjeta.Add('noLlega', TempTarjeta.NoLlegaAlPedido());
                Tarjetas.Add(Tarjeta);
            until TempTarjeta.Next() = 0;
        TempTarjeta.Reset();
    end;

    #endregion

    #region Acciones

    /// <summary>
    /// Abre el pedido de ensamblado de la tarjeta o, si es una propuesta, enseña sus datos.
    /// </summary>
    local procedure Abrir(Clave: Text)
    var
        TempFabricacionElegida: Record "PLF Fabricacion" temporary;
        CabEnsamblado: Record "Assembly Header";
    begin
        LeerFabricacion(Clave, TempFabricacionElegida);
        if TempFabricacionElegida.Tipo = TempFabricacionElegida.Tipo::Pedido then begin
            CabEnsamblado.Get(CabEnsamblado."Document Type"::Order, TempFabricacionElegida."No. Documento");
            Page.Run(Page::"Assembly Order", CabEnsamblado);
            exit;
        end;
        TempFabricacionElegida.CalcFields("Descripcion Producto");
        Message(PropuestaMsg, TempFabricacionElegida."No. Mov.", TempFabricacionElegida."No. Producto", TempFabricacionElegida."Descripcion Producto",
            TempFabricacionElegida."Cantidad Base", TempFabricacionElegida.Linea, TempFabricacionElegida.Dia, TempFabricacionElegida."Orden Dia",
            Calendario.EtiquetaSemana(TempFabricacionElegida.Lunes), TempFabricacionElegida."Semanas Juntas");
    end;

    /// <summary>
    /// De dónde sale la cantidad: para una propuesta, la explicación del plan de cada semana que junta;
    /// para un pedido de ensamblado, la de la semana de su vencimiento.
    /// </summary>
    local procedure PorQue(Clave: Text)
    var
        TempFabricacionElegida: Record "PLF Fabricacion" temporary;
    begin
        LeerFabricacion(Clave, TempFabricacionElegida);
        Message(TextoPorQue(TempFabricacionElegida));
    end;

    local procedure TextoPorQue(var TempFabricacionElegida: Record "PLF Fabricacion" temporary): Text
    var
        CalculoPlan: Codeunit "PLF Calculo Plan";
        Detalle: TextBuilder;
        NumSemanas: Integer;
        Semana: Integer;
    begin
        NumSemanas := 1;
        if TempFabricacionElegida."Semanas Juntas" > 1 then
            NumSemanas := TempFabricacionElegida."Semanas Juntas";
        for Semana := 0 to NumSemanas - 1 do
            Detalle.AppendLine(StrSubstNo(SemanaDetalleTxt, Calendario.EtiquetaSemana(TempFabricacionElegida.Lunes + 7 * Semana),
                CalculoPlan.DetallePropuesta(TempFabricacionElegida."No. Producto", TempFabricacionElegida.Lunes + 7 * Semana)));
        exit(Detalle.ToText());
    end;

    /// <summary>
    /// Abre el detalle de material de la tarjeta con el cálculo de la última vez que se construyó la vista.
    /// </summary>
    local procedure DetalleMaterial(Clave: Text)
    var
        TempFabricacionElegida: Record "PLF Fabricacion" temporary;
        DetalleMaterialPagina: Page "PLF Detalle Material";
        NoMov: Integer;
        TituloDetalleTxt: Label '%1 %2 · %3 · %4 uds.', Comment = '%1 = producto, %2 = descripción, %3 = pedido de ensamblado o propuesta, %4 = cantidad';
    begin
        if not Construido or not FabricacionDeClave.Get(Clave, NoMov) then
            Error(SinMaterialErr, Clave);
        TempConsumo.Reset();
        TempConsumo.SetRange("No. Mov. Fabricacion", NoMov);
        DetalleMaterialPagina.Cargar(TempConsumo);
        // Del cálculo: así sirve también para las elaboraciones que propone y no están guardadas.
        TempFabricacionElegida.Copy(TempFabricacion, true);
        TempFabricacionElegida.Reset();
        TempFabricacionElegida.Get(NoMov);
        TempFabricacionElegida.CalcFields("Descripcion Producto");
        DetalleMaterialPagina.PonerMotivo(
            StrSubstNo(TituloDetalleTxt, TempFabricacionElegida."No. Producto", TempFabricacionElegida."Descripcion Producto",
                NombreFabricacion(TempFabricacionElegida), TempFabricacionElegida."Cantidad Base"),
            TextoPorQue(TempFabricacionElegida));
        DetalleMaterialPagina.RunModal();
        TempConsumo.Reset();
    end;

    local procedure NombreFabricacion(TempFabricacionElegida: Record "PLF Fabricacion" temporary): Text
    var
        PedidoTxt: Label 'Pedido de ensamblado %1', Comment = '%1 = nº del pedido de ensamblado';
        PropuestaTxt: Label 'Propuesta %1', Comment = '%1 = nº de la propuesta';
    begin
        if TempFabricacionElegida.Tipo = TempFabricacionElegida.Tipo::Pedido then
            exit(StrSubstNo(PedidoTxt, TempFabricacionElegida."No. Documento"));
        exit(StrSubstNo(PropuestaTxt, TempFabricacionElegida."No. Mov."));
    end;

    local procedure LeerFabricacion(Clave: Text; var TempFabricacionElegida: Record "PLF Fabricacion" temporary)
    begin
        if not GestionSecuenciacion.BuscarFabricacion(Clave, TempFabricacionElegida) then
            Error(TarjetaNoEncontradaErr, Clave);
    end;

    #endregion
}
