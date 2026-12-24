namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;
using Microsoft.Inventory;
using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Requisition;
using Microsoft.Purchases.Document;

/// <summary>
/// Cálculo de material en una sola pasada por día y por nivel, con las reglas de Node: qué hay que
/// elaborar o fabricar de cada componente que se fabrica (lo que falta ese día, sin stock de
/// seguridad, mínimo ni múltiplo), cómo se junta en elaboraciones de granel y cuándo empezarlas,
/// qué insumos faltan y cuándo pedirlos, y el semáforo de material de cada fabricación.
/// Durante el cálculo trabaja sobre las temporales del llamador (compartidas) y guarda en
/// TempComponentes una fila por componente (fecha vacía) con su nivel, clase, stock y stock de
/// seguridad. Lo que no cambia al mover fabricaciones (fichas de almacén, L.M., graneles y cada
/// producto que interviene, con su stock) se lee una vez por instancia: para releerlo, otra
/// instancia. Los pedidos de ensamblado vencidos no cuentan.
/// </summary>
codeunit 53005 "PLF Calculo Material"
{
    var
        Configuracion: Record "PLF Configuracion";
        TempFabricaciones: Record "PLF Fabricacion" temporary;
        TempNecesidades: Record "PLF Necesidad Material" temporary;
        TempConsumos: Record "PLF Consumo Material" temporary;
        TempComponentes: Record "PLF Necesidad Material" temporary;
        // Datos leídos de cada producto (fecha vacía), sin el nivel, que es de cada cálculo.
        TempProductos: Record "PLF Necesidad Material" temporary;
        TempLM: Record "BOM Component" temporary;
        TempFichasAlmacen: Record "Stockkeeping Unit" temporary;
        // Entradas pendientes (compras y pedidos de ensamblado) por componente y día, leídas una vez.
        TempEntradas: Record "PLF Necesidad Material" temporary;
        // Los consumos con la clave de la cola puesta una vez (ver CubrirCola).
        TempCola: Record "PLF Consumo Material" temporary;
        Calendario: Codeunit "PLF Calendario";
        Ruta: List of [Code[20]];
        // Componente y día → nº de la fabricación propuesta que cubre lo que falta ese día.
        PropuestaDelDia: Dictionary of [Text, Integer];
        // Estado de material ya resuelto de cada fabricación y las que se están resolviendo.
        EstadoResuelto: Dictionary of [Integer, Integer];
        EstadoEnCurso: List of [Integer];
        PrimerDia: Date;
        UltimoDia: Date;
        UltimoMov: Integer;
        CompraVencida: Decimal;
        // Compra vencida (recepción esperada antes de hoy) de cada componente.
        CompraVencidaDe: Dictionary of [Code[20], Decimal];
        // Plazos de compra de cada insumo (proveedor|plazo|plazo de seguridad) y fecha de pedido ya
        // calculada para cada combinación de plazos y fecha de necesidad.
        PlazosCompraDe: Dictionary of [Code[20], Text];
        FechaPedidoDe: Dictionary of [Text, Date];
        // Días de antelación de cada granel ya leídos.
        AntelacionGranel: Dictionary of [Code[20], Integer];
        DatosLeidos: Boolean;
        TiemposCalculo: Text;
        // Medida de ResumenSemanal: tiempo y número de fechas de pedido pedidas a BC.
        DuracionFechasPedido: Duration;
        NumFechasPedido: Integer;

    /// <summary>
    /// Calcula el material de las fabricaciones entre las dos fechas: devuelve las fabricaciones con
    /// su estado de material, la necesidad por componente y día y el consumo de cada fabricación.
    /// Si TempFabricacion llega vacía se carga con PLF Gestion Secuenciacion.CargarFabricaciones.
    /// Lo que se propone elaborar o fabricar se añade a TempFabricacion (tipo propuesta, elaboración,
    /// sin línea ni día). Para que el saldo sea real, DesdeFecha debe ser hoy.
    /// </summary>
    procedure Calcular(DesdeFecha: Date; HastaFecha: Date; var TempFabricacion: Record "PLF Fabricacion" temporary; var TempNecesidad: Record "PLF Necesidad Material" temporary; var TempConsumo: Record "PLF Consumo Material" temporary)
    var
        TempOrden: Record "PLF Necesidad Material" temporary;
        GestionSecuenciacion: Codeunit "PLF Gestion Secuenciacion";
        Progreso: Codeunit "PLF Progreso";
        TituloProgresoTxt: Label 'Calculando el material';
        PasoLeerTxt: Label 'Leyendo fichas de almacén, L.M. y graneles';
        PasoEntradasTxt: Label 'Leyendo compras y pedidos de ensamblado pendientes';
        PasoFabricacionesTxt: Label 'Sumando lo que consume cada fabricación';
        PasoComponentesTxt: Label 'Repartiendo el material de cada componente';
        PasoEstadosTxt: Label 'Semáforo de cada fabricación';
    begin
        Configuracion.LeerConfiguracion();
        Configuracion.TestField(Almacen);
        Progreso.Abrir(TituloProgresoTxt);
        Progreso.Paso(PasoLeerTxt, 0);
        PrimerDia := DesdeFecha;
        if PrimerDia < WorkDate() then
            PrimerDia := WorkDate();
        UltimoDia := HastaFecha;
        TempFabricaciones.Copy(TempFabricacion, true);
        TempNecesidades.Copy(TempNecesidad, true);
        TempConsumos.Copy(TempConsumo, true);
        TempCola.Copy(TempConsumo, true);
        TempCola.SetCurrentKey("No. Componente", Fecha, "Orden Cola", "No. Documento");
        TempNecesidades.Reset();
        TempNecesidades.DeleteAll();
        TempConsumos.Reset();
        TempConsumos.DeleteAll();
        TempComponentes.Reset();
        TempComponentes.DeleteAll();
        Clear(Ruta);
        Clear(PropuestaDelDia);
        Clear(EstadoResuelto);
        Clear(EstadoEnCurso);
        LeerDatos();
        Progreso.Paso(PasoEntradasTxt, 0);
        CargarEntradasPendientes();

        // Lo propuesto en un cálculo anterior se vuelve a proponer.
        TempFabricaciones.Reset();
        TempFabricaciones.SetRange(Tipo, TempFabricaciones.Tipo::Propuesta);
        TempFabricaciones.SetRange("Es Elaboracion", true);
        TempFabricaciones.DeleteAll();
        TempFabricaciones.Reset();
        if TempFabricaciones.IsEmpty() then
            GestionSecuenciacion.CargarFabricaciones(DesdeFecha, HastaFecha, TempFabricacion);
        if TempFabricaciones.FindLast() then
            UltimoMov := TempFabricaciones."No. Mov.";

        Progreso.Paso(PasoFabricacionesTxt, TempFabricaciones.Count());
        if TempFabricaciones.FindSet() then
            repeat
                AnadirConsumosFabricacion(TempFabricaciones, 1);
                Progreso.Avanzar();
            until TempFabricaciones.Next() = 0;

        // Un componente siempre tiene más nivel que quien lo consume: al llegar a él ya tiene
        // toda su necesidad, también la de lo propuesto en los niveles anteriores.
        TempOrden.Copy(TempComponentes, true);
        TempOrden.SetCurrentKey(Nivel, "No. Producto", Fecha);
        TempOrden.SetFilter(Nivel, '>0');
        Progreso.Paso(PasoComponentesTxt, TempOrden.Count());
        if TempOrden.FindSet() then
            repeat
                ProcesarComponente(TempOrden."No. Producto", TempOrden.Nivel);
                Progreso.Avanzar();
            until TempOrden.Next() = 0;

        Progreso.Paso(PasoEstadosTxt, 0);
        AsignarEstados();
        Progreso.Cerrar();
        TiemposCalculo := Progreso.Tiempos();
        TempNecesidades.Reset();
        TempConsumos.Reset();
        TempFabricaciones.Reset();
    end;

    /// <summary>
    /// Pasa la necesidad por días de los componentes que se compran a semanas ISO (fecha = lunes),
    /// solo las semanas con movimiento, y propone la compra de cada semana con la directiva de
    /// reaprovisionamiento de BC del insumo, como los métodos de compra de Node:
    /// - Sin directiva, Lote a lote o Pedido (Node «bajo pedido»): si el saldo de la semana baja del
    ///   stock de seguridad (0 si no tiene), lo que falta hasta él.
    /// - Cant. fija pedido (Node «foq»): si baja del punto de pedido, la cantidad de pedido.
    /// - Cant. máxima (Node «min_max»): si baja del punto de pedido, hasta el inventario máximo.
    /// «Neta» es lo necesario; «A Pedir», lo necesario subido a la cantidad mínima y al múltiplo.
    /// Llega el primer día de la semana en que baja («Fecha Recepcion») y se pide con los plazos
    /// de BC. Lo pedido en una semana cuenta como stock en las siguientes.
    /// </summary>
    procedure ResumenSemanal(var TempNecesidad: Record "PLF Necesidad Material" temporary; var TempSemana: Record "PLF Necesidad Material" temporary)
    var
        TempDia: Record "PLF Necesidad Material" temporary;
        TempReposicion: Record "Stockkeeping Unit" temporary;
        Producto: Record Item;
        Lunes: Date;
        FechaFalta: Date;
        Umbral: Decimal;
        Saldo: Decimal;
        Corriente: Decimal;
        InicioFechaPedido: DateTime;
    begin
        TempSemana.Reset();
        TempSemana.DeleteAll();
        Configuracion.LeerConfiguracion();
        LeerDatos();
        TempDia.Copy(TempNecesidad, true);
        TempDia.Reset();
        TempDia.SetRange(Fabricable, false);
        Producto.SetLoadFields("Reordering Policy", "Reorder Point", "Reorder Quantity", "Maximum Inventory", "Safety Stock Quantity",
            "Minimum Order Quantity", "Order Multiple");
        if TempDia.FindSet() then
            repeat
                if TempDia."No. Producto" <> Producto."No." then begin
                    if not Producto.Get(TempDia."No. Producto") then begin
                        Producto.Init();
                        Producto."No." := TempDia."No. Producto";
                    end;
                    Producto.PLFPoliticaReposicion(Configuracion.Almacen, TempFichasAlmacen, TempReposicion);
                    Umbral := UmbralCompra(TempReposicion);
                    Saldo := TempDia."Existencias Inicio";
                    Lunes := 0D;
                end;
                if Calendario.LunesSemana(TempDia.Fecha) <> Lunes then begin
                    Lunes := Calendario.LunesSemana(TempDia.Fecha);
                    TempSemana := TempDia;
                    TempSemana.Fecha := Lunes;
                    TempSemana."Existencias Inicio" := Saldo;
                    TempSemana."Necesidad Bruta" := 0;
                    TempSemana.Recepciones := 0;
                    TempSemana.Produccion := 0;
                    TempSemana."Fecha Recepcion" := 0D;
                    TempSemana."Stock Seguridad" := TempReposicion."Safety Stock Quantity";
                    TempSemana."Directiva Reaprov." := TempReposicion."Reordering Policy";
                    TempSemana.Insert();
                    FechaFalta := 0D;
                end;
                TempSemana."Necesidad Bruta" += TempDia."Necesidad Bruta";
                TempSemana.Recepciones += TempDia.Recepciones;
                TempSemana.Produccion += TempDia.Produccion;
                Corriente := TempSemana."Existencias Inicio" + TempSemana.Recepciones + TempSemana.Produccion - TempSemana."Necesidad Bruta";
                if (Corriente < Umbral) and (FechaFalta = 0D) then
                    FechaFalta := TempDia.Fecha;
                TempSemana.Neta := CantidadNecesaria(TempReposicion, Umbral, Corriente);
                TempSemana."A Pedir" := AjustarCantidad(TempSemana.Neta, TempReposicion."Minimum Order Quantity", TempReposicion."Order Multiple");
                // La fecha de pedido (plazos y calendarios de BC) se calcula una vez por semana.
                if TempSemana."A Pedir" <= 0 then begin
                    TempSemana."Fecha Recepcion" := 0D;
                    TempSemana."Fecha Pedido" := 0D;
                end else
                    if TempSemana."Fecha Recepcion" <> FechaFalta then begin
                        TempSemana."Fecha Recepcion" := FechaFalta;
                        InicioFechaPedido := CurrentDateTime();
                        TempSemana."Fecha Pedido" := FechaPedido(TempSemana."No. Producto", FechaFalta);
                        DuracionFechasPedido += CurrentDateTime() - InicioFechaPedido;
                        NumFechasPedido += 1;
                    end;
                TempSemana.Saldo := Corriente + TempSemana."A Pedir";
                Saldo := TempSemana.Saldo;
                TempSemana.Modify();
            until TempDia.Next() = 0;
    end;

    /// <summary>
    /// Deja en la hoja de demanda de la configuración (plantilla y sección) una línea por insumo y
    /// semana con compra propuesta en TempSemana (respeta sus filtros), previa confirmación: el
    /// insumo, la cantidad en su unidad base, el almacén y la fecha de recepción; BC pone el
    /// proveedor y la fecha de pedido. Sustituye lo que hubiera en la sección y la abre: desde ella,
    /// «Realizar mensajes de acción» crea los pedidos de compra. Devuelve un resumen; vacío si no se
    /// confirma o se abre la hoja.
    /// </summary>
    procedure CrearPropuestaCompra(var TempSemana: Record "PLF Necesidad Material" temporary): Text
    var
        TempComprar: Record "PLF Necesidad Material" temporary;
        LinDemanda: Record "Requisition Line";
        SeccionDemanda: Record "Requisition Wksh. Name";
        Producto: Record Item;
        GestionHojaDemanda: Codeunit ReqJnlManagement;
        NoLinea: Integer;
        NadaQueComprarMsg: Label 'No hay nada que comprar.';
        CrearPropuestaQst: Label 'Se van a dejar %1 líneas de compra en la hoja de demanda %2, sección %3.\Sí: se borran las líneas que haya en esa sección, se crean las nuevas y se abre la hoja; revíselas y use «Realizar mensajes de acción» para crear los pedidos de compra.\No: no se cambia nada.', Comment = '%1 = número de líneas, %2 = plantilla de la hoja de demanda, %3 = sección';
    begin
        Configuracion.LeerConfiguracion();
        Configuracion.TestField(Almacen);
        Configuracion.TestField("Plantilla Hoja Demanda");
        Configuracion.TestField("Seccion Hoja Demanda");
        SeccionDemanda.Get(Configuracion."Plantilla Hoja Demanda", Configuracion."Seccion Hoja Demanda");
        TempComprar.Copy(TempSemana, true);
        TempComprar.SetFilter("A Pedir", '>0');
        if TempComprar.IsEmpty() then
            exit(NadaQueComprarMsg);
        if not Confirm(CrearPropuestaQst, false, TempComprar.Count(), SeccionDemanda."Worksheet Template Name", SeccionDemanda.Name) then
            exit('');

        LinDemanda.SetRange("Worksheet Template Name", SeccionDemanda."Worksheet Template Name");
        LinDemanda.SetRange("Journal Batch Name", SeccionDemanda.Name);
        if not LinDemanda.IsEmpty() then
            LinDemanda.DeleteAll(true);
        Producto.SetLoadFields("Base Unit of Measure");
        TempComprar.FindSet();
        repeat
            Producto.Get(TempComprar."No. Producto");
            NoLinea += 10000;
            LinDemanda.Init();
            LinDemanda."Worksheet Template Name" := SeccionDemanda."Worksheet Template Name";
            LinDemanda."Journal Batch Name" := SeccionDemanda.Name;
            LinDemanda."Line No." := NoLinea;
            LinDemanda.Insert(true);
            LinDemanda.Validate(Type, LinDemanda.Type::Item);
            LinDemanda.Validate("No.", TempComprar."No. Producto");
            LinDemanda.Validate("Location Code", Configuracion.Almacen);
            LinDemanda.Validate("Unit of Measure Code", Producto."Base Unit of Measure");
            LinDemanda.Validate(Quantity, TempComprar."A Pedir");
            LinDemanda.Validate("Due Date", TempComprar."Fecha Recepcion");
            LinDemanda.Validate("Accept Action Message", true);
            LinDemanda.Modify(true);
        until TempComprar.Next() = 0;
        Commit();
        GestionHojaDemanda.TemplateSelectionFromBatch(SeccionDemanda);
        exit('');
    end;

    /// <summary>
    /// Saldo por debajo del cual la directiva del insumo pide comprar: el punto de pedido con
    /// cantidad fija o máxima; si no, el stock de seguridad.
    /// </summary>
    local procedure UmbralCompra(TempReposicion: Record "Stockkeeping Unit" temporary): Decimal
    begin
        if TempReposicion."Reordering Policy" in [TempReposicion."Reordering Policy"::"Fixed Reorder Qty.", TempReposicion."Reordering Policy"::"Maximum Qty."] then
            exit(TempReposicion."Reorder Point");
        exit(TempReposicion."Safety Stock Quantity");
    end;

    /// <summary>
    /// Lo que pide comprar la directiva con el saldo de la semana (0 si no baja del umbral).
    /// </summary>
    local procedure CantidadNecesaria(TempReposicion: Record "Stockkeeping Unit" temporary; Umbral: Decimal; Corriente: Decimal): Decimal
    begin
        if Corriente >= Umbral then
            exit(0);
        case TempReposicion."Reordering Policy" of
            TempReposicion."Reordering Policy"::"Fixed Reorder Qty.":
                exit(TempReposicion."Reorder Quantity");
            TempReposicion."Reordering Policy"::"Maximum Qty.":
                begin
                    if TempReposicion."Maximum Inventory" > 0 then
                        exit(TempReposicion."Maximum Inventory" - Corriente);
                    exit(Umbral - Corriente);
                end;
        end;
        exit(Umbral - Corriente);
    end;

    /// <summary>
    /// Crea, previa confirmación, la elaboración de cada granel y día con cantidad a elaborar en
    /// TempNecesidad (respeta sus filtros): si ese día ya hay una abierta, le suma la cantidad; si
    /// no, crea un pedido de ensamblado de elaboración. Devuelve un resumen; vacío si no se confirma.
    /// </summary>
    procedure CrearElaboraciones(var TempNecesidad: Record "PLF Necesidad Material" temporary): Text
    var
        TempElaborar: Record "PLF Necesidad Material" temporary;
        CabEnsamblado: Record "Assembly Header";
        GestionSecuenciacion: Codeunit "PLF Gestion Secuenciacion";
        Nuevas: Integer;
        Ampliadas: Integer;
        NadaQueElaborarMsg: Label 'No hay granel que elaborar.';
        CrearElaboracionesQst: Label 'Se van a crear %1 pedidos de ensamblado de elaboración y a aumentar la cantidad de %2 abiertos, con vencimiento el día en que hace falta el granel.\\Sí: se crean y aumentan ahora; al recalcular, el granel ya los cuenta como elaboraciones abiertas y deja de proponerlos.\\No: no se crea ni se cambia nada.', Comment = '%1 = pedidos de ensamblado nuevos, %2 = pedidos de ensamblado abiertos que aumentan';
        ElaboracionesCreadasMsg: Label 'Creados %1 pedidos de ensamblado de elaboración y aumentados %2.', Comment = '%1 = pedidos de ensamblado nuevos, %2 = pedidos de ensamblado aumentados';
    begin
        Configuracion.LeerConfiguracion();
        TempElaborar.Copy(TempNecesidad, true);
        TempElaborar.SetFilter("A Elaborar", '>0');
        if not TempElaborar.FindSet() then
            exit(NadaQueElaborarMsg);
        repeat
            if BuscarElaboracionAbierta(TempElaborar."No. Producto", TempElaborar.Fecha, CabEnsamblado) then
                Ampliadas += 1
            else
                Nuevas += 1;
        until TempElaborar.Next() = 0;
        if not Confirm(CrearElaboracionesQst, false, Nuevas, Ampliadas) then
            exit('');
        TempElaborar.FindSet();
        repeat
            if BuscarElaboracionAbierta(TempElaborar."No. Producto", TempElaborar.Fecha, CabEnsamblado) then begin
                CabEnsamblado.Validate(Quantity, CabEnsamblado.Quantity + Round(TempElaborar."A Elaborar" / CabEnsamblado."Qty. per Unit of Measure", 0.00001));
                CabEnsamblado.Modify(true);
            end else
                GestionSecuenciacion.CrearPedidoEnsamblado(TempElaborar."No. Producto", TempElaborar."A Elaborar", TempElaborar.Fecha, '', 0, 0D);
        until TempElaborar.Next() = 0;
        exit(StrSubstNo(ElaboracionesCreadasMsg, Nuevas, Ampliadas));
    end;

    /// <summary>
    /// Fecha en que hay que pedir un insumo para tenerlo en la fecha de necesidad, con los plazos de
    /// compra de BC: plazo del proveedor o de la ficha de almacén, plazo de seguridad, manipulación y
    /// calendarios.
    /// </summary>
    procedure FechaPedido(NoProducto: Code[20]; FechaNecesidad: Date) Fecha: Date
    var
        Producto: Record Item;
        GestionPlazos: Codeunit "Lead-Time Management";
        TipoPedido: Enum "Requisition Ref. Order Type";
        CodProveedor: Code[20];
        Plazo: Code[20];
        Clave: Text;
        FechaFin: Date;
    begin
        Configuracion.LeerConfiguracion();
        // Plazos del insumo, una vez por insumo.
        if not PlazosCompraDe.Get(NoProducto, Clave) then begin
            Producto.SetLoadFields("Vendor No.");
            if Producto.Get(NoProducto) then
                CodProveedor := Producto."Vendor No.";
            Clave := CodProveedor + '|' + GestionPlazos.PurchaseLeadTime(NoProducto, Configuracion.Almacen, '', CodProveedor) + '|' +
                GestionPlazos.SafetyLeadTime(NoProducto, Configuracion.Almacen, '');
            PlazosCompraDe.Add(NoProducto, Clave);
        end;
        // Con los mismos plazos, proveedor y fecha sale la misma fecha: los calendarios de BC (lentos)
        // se recorren una vez por combinación, no por insumo.
        if FechaPedidoDe.Get(Clave + '|' + Format(FechaNecesidad, 0, 9), Fecha) then
            exit;
        CodProveedor := CopyStr(Clave.Split('|').Get(1), 1, MaxStrLen(CodProveedor));
        Plazo := CopyStr(Clave.Split('|').Get(2), 1, MaxStrLen(Plazo));
        TipoPedido := TipoPedido::Purchase;
        FechaFin := GestionPlazos.GetPlannedEndingDate(NoProducto, Configuracion.Almacen, '', FechaNecesidad, CodProveedor, TipoPedido);
        Fecha := GestionPlazos.GetPlannedStartingDate(NoProducto, Configuracion.Almacen, '', CodProveedor, Plazo, TipoPedido, FechaFin);
        FechaPedidoDe.Add(Clave + '|' + Format(FechaNecesidad, 0, 9), Fecha);
    end;

    /// <summary>
    /// Día en que hay que empezar a elaborar un granel para tenerlo en la fecha de necesidad: la
    /// fecha menos su antelación, hacia atrás hasta un laborable (Node).
    /// </summary>
    procedure FechaInicioElaboracion(NoGranel: Code[20]; FechaNecesidad: Date): Date
    var
        Producto: Record Item;
        Antelacion: Integer;
    begin
        if not AntelacionGranel.Get(NoGranel, Antelacion) then begin
            Configuracion.LeerConfiguracion();
            Producto."No." := NoGranel;
            Antelacion := Producto.PLFDiasAntelacion(Configuracion.Almacen, Configuracion."Dias Antelacion Elaboracion");
            AntelacionGranel.Add(NoGranel, Antelacion);
        end;
        exit(Calendario.AnteriorOIgualLaborable(FechaNecesidad - Antelacion));
    end;

    /// <summary>
    /// Qué elaboración cubre cada consumo del último cálculo. Por cada componente que se fabrica y
    /// se consume, reparte por orden lo que hay (stock y, por fecha, sus pedidos de ensamblado
    /// abiertos y elaboraciones propuestas) entre sus consumos (por fecha y cola). Deja en
    /// TempRelacion una fila por consumo y origen: «No. Mov. Origen» = la elaboración (0 = stock,
    /// -1 = nada), Necesidad = lo que cubre y Falta = lo que no cubre nada. Un resto de hasta
    /// min(0,5; 1 %) del consumo no cuenta, como en el reparto.
    /// </summary>
    procedure RelacionElaboraciones(var TempRelacion: Record "PLF Consumo Material" temporary)
    var
        TempElaboracion: Record "PLF Fabricacion" temporary;
        TempConsumo: Record "PLF Consumo Material" temporary;
        Origenes: List of [Integer];
        Restos: List of [Decimal];
        Indice: Integer;
        Pendiente: Decimal;
        Tomado: Decimal;
    begin
        TempRelacion.Reset();
        TempRelacion.DeleteAll();
        TempConsumo.Copy(TempConsumos, true);
        TempConsumo.Reset();
        TempConsumo.SetCurrentKey("No. Componente", Fecha, "Orden Cola", "No. Documento");
        TempElaboracion.Copy(TempFabricaciones, true);
        TempElaboracion.Reset();
        TempElaboracion.SetCurrentKey(Fecha, "Orden Cola", "No. Documento");
        TempComponentes.Reset();
        TempComponentes.SetRange(Fabricable, true);
        if TempComponentes.FindSet() then
            repeat
                TempConsumo.SetRange("No. Componente", TempComponentes."No. Producto");
                if TempConsumo.FindSet() then begin
                    Clear(Origenes);
                    Clear(Restos);
                    if TempComponentes."Existencias Inicio" > 0 then begin
                        Origenes.Add(0);
                        Restos.Add(TempComponentes."Existencias Inicio");
                    end;
                    TempElaboracion.SetRange("No. Producto", TempComponentes."No. Producto");
                    if TempElaboracion.FindSet() then
                        repeat
                            Origenes.Add(TempElaboracion."No. Mov.");
                            Restos.Add(TempElaboracion."Cantidad Base");
                        until TempElaboracion.Next() = 0;
                    Indice := 1;
                    repeat
                        Pendiente := TempConsumo.Necesidad;
                        while (Pendiente > 0) and (Indice <= Origenes.Count()) do begin
                            Tomado := Restos.Get(Indice);
                            if Tomado > Pendiente then
                                Tomado := Pendiente;
                            if Tomado > 0 then
                                AnadirRelacion(TempRelacion, TempConsumo, Origenes.Get(Indice), Tomado, 0);
                            Pendiente -= Tomado;
                            Restos.Set(Indice, Restos.Get(Indice) - Tomado);
                            if Restos.Get(Indice) <= 0 then
                                Indice += 1;
                        end;
                        if (Pendiente > 0.5) or (Pendiente > TempConsumo.Necesidad / 100) then
                            AnadirRelacion(TempRelacion, TempConsumo, -1, 0, Pendiente);
                    until TempConsumo.Next() = 0;
                end;
            until TempComponentes.Next() = 0;
        TempComponentes.Reset();
    end;

    local procedure AnadirRelacion(var TempRelacion: Record "PLF Consumo Material" temporary; TempConsumo: Record "PLF Consumo Material" temporary; Origen: Integer; Cubre: Decimal; Pendiente: Decimal)
    begin
        TempRelacion := TempConsumo;
        TempRelacion."No. Mov. Origen" := Origen;
        TempRelacion.Necesidad := Cubre;
        TempRelacion.Falta := Pendiente;
        TempRelacion.Insert();
    end;

    /// <summary>
    /// Lo que tardó cada paso del último cálculo.
    /// </summary>
    procedure Tiempos(): Text
    begin
        exit(TiemposCalculo);
    end;

    /// <summary>
    /// Cuántos productos ha leído el cálculo y cuántas fechas de pedido ha pedido a BC
    /// ResumenSemanal, con su tiempo, para saber dónde se va el tiempo.
    /// </summary>
    procedure Medidas(): Text
    var
        MedidasTxt: Label 'productos leídos: %1, fechas de pedido: %2 en %3', Comment = '%1 = nº de productos, %2 = nº de fechas de pedido, %3 = tiempo';
    begin
        exit(StrSubstNo(MedidasTxt, TempProductos.Count(), NumFechasPedido, Round(DuracionFechasPedido, 100)));
    end;

    /// <summary>
    /// Último día que hay que calcular para ver todo lo que hay que empezar a elaborar hasta
    /// HastaFecha: un lote puede hacer falta más tarde y empezar antes. Como Node, se suman los días
    /// que se juntan en una elaboración, la mayor antelación de los graneles y hasta 14 días sin
    /// laborables seguidos.
    /// </summary>
    procedure UltimoDiaConMargen(HastaFecha: Date): Date
    var
        Antelacion: Integer;
        MaxAntelacion: Integer;
        DiasNoLaborables: Integer;
        Dia: Date;
    begin
        Configuracion.LeerConfiguracion();
        LeerDatos();
        MaxAntelacion := Configuracion."Dias Antelacion Elaboracion";
        foreach Antelacion in AntelacionGranel.Values() do
            if Antelacion > MaxAntelacion then
                MaxAntelacion := Antelacion;
        DiasNoLaborables := 0;
        Dia := HastaFecha + 1;
        while (DiasNoLaborables < 14) and not Calendario.EsLaborable(Dia) do begin
            DiasNoLaborables += 1;
            Dia += 1;
        end;
        exit(HastaFecha + Configuracion."Dias Agrupar Elaboracion" + MaxAntelacion + DiasNoLaborables);
    end;

    /// <summary>
    /// Lee una vez por instancia lo que no cambia al mover fabricaciones: las fichas de almacén
    /// del almacén (reposición y plazo), todas las L.M. y los graneles (para la antelación de
    /// UltimoDiaConMargen). Los demás productos se leen al llegar a ellos (LeerProducto): solo los
    /// que intervienen en las fabricaciones. La configuración ya debe estar leída.
    /// </summary>
    local procedure LeerDatos()
    var
        FichaAlmacen: Record "Stockkeeping Unit";
        Producto: Record Item;
    begin
        if DatosLeidos then
            exit;
        DatosLeidos := true;

        FichaAlmacen.SetRange("Location Code", Configuracion.Almacen);
        FichaAlmacen.SetRange("Variant Code", '');
        FichaAlmacen.SetLoadFields("Lead Time Calculation", "Reordering Policy", "Reorder Point", "Reorder Quantity", "Maximum Inventory",
            "Safety Stock Quantity", "Minimum Order Quantity", "Order Multiple");
        if FichaAlmacen.FindSet() then
            repeat
                TempFichasAlmacen := FichaAlmacen;
                TempFichasAlmacen.Insert();
            until FichaAlmacen.Next() = 0;

        // Todas las L.M. (producto vacío), en una consulta.
        Producto.PLFComponentesBase(TempLM);

        FiltrarProducto(Producto);
        Producto.SetRange("Clase de articulo", Producto."Clase de articulo"::Granel);
        if Producto.FindSet() then
            repeat
                AnadirProducto(Producto);
            until Producto.Next() = 0;
    end;

    /// <summary>
    /// Campos del producto que usa el cálculo, con su stock en todos los almacenes (Inventory sin
    /// filtros: BC lo suma con su total precalculado) y si tiene L.M.
    /// </summary>
    local procedure FiltrarProducto(var Producto: Record Item)
    begin
        Producto.SetLoadFields("Clase de articulo", "PLF Stock DT", "Lead Time Calculation", "Reordering Policy", "Reorder Point", "Reorder Quantity",
            "Maximum Inventory", "Safety Stock Quantity", "Minimum Order Quantity", "Order Multiple");
        Producto.SetAutoCalcFields(Inventory, "Assembly BOM");
    end;

    /// <summary>
    /// Lee de BC el producto que aún no está en TempProductos. Falso si no existe.
    /// </summary>
    local procedure LeerProducto(NoProducto: Code[20]): Boolean
    var
        Producto: Record Item;
    begin
        FiltrarProducto(Producto);
        if not Producto.Get(NoProducto) then
            exit(false);
        AnadirProducto(Producto);
        exit(true);
    end;

    /// <summary>
    /// Fila del producto en TempProductos (clase, si se fabrica, stock y stock de seguridad) y, si
    /// es granel, su antelación: el plazo de su ficha de almacén o, si no tiene, el de su ficha; sin
    /// plazo, los días por defecto (como PLFDiasAntelacion).
    /// </summary>
    local procedure AnadirProducto(var Producto: Record Item)
    var
        TempReposicion: Record "Stockkeeping Unit" temporary;
        Plazo: DateFormula;
    begin
        Producto.PLFPoliticaReposicion(Configuracion.Almacen, TempFichasAlmacen, TempReposicion);
        TempProductos.Init();
        TempProductos."No. Producto" := Producto."No.";
        TempProductos."Es Granel" := Producto.PLFEsGranel();
        TempProductos.Fabricable := Producto.PLFFabricable();
        // Como Node: todos los almacenes más distribuidora (lo mismo que PLFStockMaterial).
        TempProductos."Existencias Inicio" := Producto.Inventory + Producto."PLF Stock DT";
        TempProductos."Stock Seguridad" := TempReposicion."Safety Stock Quantity";
        TempProductos.Insert();
        if not TempProductos."Es Granel" then
            exit;
        Plazo := Producto."Lead Time Calculation";
        if TempFichasAlmacen.Get(Configuracion.Almacen, Producto."No.", '') and (Format(TempFichasAlmacen."Lead Time Calculation") <> '') then
            Plazo := TempFichasAlmacen."Lead Time Calculation";
        AntelacionGranel.Set(Producto."No.", Producto.PLFDiasPlazo(Plazo, Configuracion."Dias Antelacion Elaboracion"));
    end;

    /// <summary>
    /// Pone la fecha (como pronto el primer día del cálculo) y el orden en la cola de consumo de la
    /// fabricación y añade lo que consume: un pedido de ensamblado, sus líneas reales; lo demás, su
    /// L.M. en unidad base por la cantidad.
    /// </summary>
    local procedure AnadirConsumosFabricacion(var TempFabricacion: Record "PLF Fabricacion" temporary; Nivel: Integer)
    var
        Producto: Record Item;
        LinEnsamblado: Record "Assembly Line";
        TempHijo: Record "BOM Component" temporary;
    begin
        if TempFabricacion.Fecha < PrimerDia then
            TempFabricacion.Fecha := PrimerDia;
        TempFabricacion."Orden Cola" := OrdenCola(TempFabricacion);
        TempFabricacion.Modify();
        if TempFabricacion.Tipo = TempFabricacion.Tipo::Pedido then begin
            // Solo las líneas de este pedido: no se leen las de pedidos fuera del periodo.
            LinEnsamblado.SetRange("Document Type", LinEnsamblado."Document Type"::Order);
            LinEnsamblado.SetRange("Document No.", TempFabricacion."No. Documento");
            LinEnsamblado.SetRange(Type, LinEnsamblado.Type::Item);
            LinEnsamblado.SetFilter("Remaining Quantity (Base)", '>0');
            LinEnsamblado.SetLoadFields("No.", "Remaining Quantity (Base)");
            if LinEnsamblado.FindSet() then
                repeat
                    AnadirConsumo(TempFabricacion, LinEnsamblado."No.", LinEnsamblado."Remaining Quantity (Base)", Nivel);
                until LinEnsamblado.Next() = 0;
            exit;
        end;
        // Al usar la L.M., error si un componente tiene una unidad sin dar de alta.
        if FiltrarHijos(TempFabricacion."No. Producto", TempHijo) then
            repeat
                Producto.PLFComprobarComponenteBase(TempHijo);
                AnadirConsumo(TempFabricacion, TempHijo."No.", TempFabricacion."Cantidad Base" * TempHijo."Quantity per", Nivel);
            until TempHijo.Next() = 0;
    end;

    /// <summary>
    /// Orden dentro del día: primero las elaboraciones, después los pedidos de ensamblado, las
    /// propuestas y lo pendiente del plan; dentro de cada grupo, por orden en el día.
    /// </summary>
    local procedure OrdenCola(TempFabricacion: Record "PLF Fabricacion" temporary): Integer
    var
        Grupo: Integer;
    begin
        case true of
            TempFabricacion."Es Elaboracion":
                Grupo := 0;
            TempFabricacion.Tipo = TempFabricacion.Tipo::Pedido:
                Grupo := 1;
            TempFabricacion.Tipo = TempFabricacion.Tipo::Propuesta:
                Grupo := 2;
            else
                Grupo := 3;
        end;
        exit(Grupo * 1000000 + TempFabricacion."Orden Dia");
    end;

    /// <summary>
    /// Suma a la fabricación y a la necesidad del día lo que consume de un componente. También un
    /// producto propio que va dentro de otro (un pack): se descuenta de su stock y, lo que falte,
    /// se fabrica (Node).
    /// </summary>
    local procedure AnadirConsumo(TempFabricacion: Record "PLF Fabricacion" temporary; NoComponente: Code[20]; Cantidad: Decimal; Nivel: Integer)
    begin
        if Cantidad <= 0 then
            exit;
        Visitar(NoComponente, Nivel);
        if not TempComponentes.Get(NoComponente, 0D) then
            exit;
        // Casi siempre es nuevo: se inserta y, si ya estaba (el componente se repite), se suma.
        TempConsumos.Init();
        TempConsumos."No. Mov. Fabricacion" := TempFabricacion."No. Mov.";
        TempConsumos."No. Componente" := NoComponente;
        TempConsumos.Fecha := TempFabricacion.Fecha;
        TempConsumos."Orden Cola" := TempFabricacion."Orden Cola";
        TempConsumos."No. Documento" := TempFabricacion."No. Documento";
        TempConsumos.Necesidad := Cantidad;
        if not TempConsumos.Insert() then begin
            TempConsumos.Get(TempFabricacion."No. Mov.", NoComponente, 0);
            TempConsumos.Necesidad += Cantidad;
            TempConsumos.Modify();
        end;
        SumarNecesidad(NoComponente, TempFabricacion.Fecha, Cantidad, 0, 0);
    end;

    /// <summary>
    /// Suma necesidad, recepciones y producción a la fila del componente y el día; la crea, con los
    /// datos del componente, si es el primer movimiento del día.
    /// </summary>
    local procedure SumarNecesidad(NoComponente: Code[20]; Fecha: Date; Bruta: Decimal; Recepcion: Decimal; Produccion: Decimal)
    begin
        if not TempNecesidades.Get(NoComponente, Fecha) then begin
            TempComponentes.Get(NoComponente, 0D);
            TempNecesidades := TempComponentes;
            TempNecesidades.Fecha := Fecha;
            TempNecesidades.Insert();
        end;
        TempNecesidades."Necesidad Bruta" += Bruta;
        TempNecesidades.Recepciones += Recepcion;
        TempNecesidades.Produccion += Produccion;
        TempNecesidades.Modify();
    end;

    /// <summary>
    /// Nivel de cada componente: el mayor con que se llega a él por las L.M. de lo que se fabrica.
    /// Protegido contra ciclos con la ruta en curso.
    /// </summary>
    local procedure Visitar(NoProducto: Code[20]; Nivel: Integer)
    var
        TempHijo: Record "BOM Component" temporary;
    begin
        if Ruta.Contains(NoProducto) then
            exit;
        if TempComponentes.Get(NoProducto, 0D) then begin
            if TempComponentes.Nivel >= Nivel then
                exit;
            TempComponentes.Nivel := Nivel;
            TempComponentes.Modify();
        end else
            if not Registrar(NoProducto, Nivel) then
                exit;
        if not TempComponentes.Fabricable then
            exit;
        Ruta.Add(NoProducto);
        if FiltrarHijos(NoProducto, TempHijo) then
            repeat
                Visitar(TempHijo."No.", Nivel + 1);
            until TempHijo.Next() = 0;
        Ruta.Remove(NoProducto);
    end;

    /// <summary>
    /// Fila del componente (fecha vacía) con su nivel y los datos leídos del producto en LeerDatos.
    /// Falso si el producto no existe.
    /// </summary>
    local procedure Registrar(NoProducto: Code[20]; Nivel: Integer): Boolean
    begin
        if not TempProductos.Get(NoProducto, 0D) then
            if not LeerProducto(NoProducto) then
                exit(false);
        TempComponentes := TempProductos;
        TempComponentes.Nivel := Nivel;
        TempComponentes.Insert();
        exit(true);
    end;

    /// <summary>
    /// Recorre los días con movimiento del componente. Saldo = stock + recepciones + producción −
    /// necesidad. En lo que se fabrica, lo que falta un día lo cubre primero una elaboración abierta
    /// que termina más tarde (llega tarde) y el resto se fabrica ese día y deja el saldo en 0, sin
    /// stock de seguridad, mínimo ni múltiplo (Node). Reparte cada día entre la cola de
    /// fabricaciones y, al final, propone lo que hay que fabricar.
    /// </summary>
    local procedure ProcesarComponente(NoComponente: Code[20]; Nivel: Integer)
    var
        TempDia: Record "PLF Necesidad Material" temporary;
        Saldo: Decimal;
        Fisico: Decimal;
        ComprasLibres: Decimal;
        VencidasLibres: Decimal;
        ElaboracionLibre: Decimal;
        PlanificadoLibre: Decimal;
        ProduccionPosterior: Decimal;
        Disponible: Decimal;
        TotalProduccion: Decimal;
        Holgura: Decimal;
        EsFabricable: Boolean;
        ConHolgura: Boolean;
    begin
        TempComponentes.Get(NoComponente, 0D);
        TempDia.Copy(TempNecesidades, true);
        TempDia.SetRange("No. Producto", NoComponente);
        if TempDia.IsEmpty() then
            exit;
        EsFabricable := TempComponentes.Fabricable;
        Saldo := TempComponentes."Existencias Inicio";
        if Saldo > 0 then
            Fisico := Saldo;
        CargarEntradas(NoComponente, EsFabricable);
        VencidasLibres := CompraVencida;
        TempDia.ModifyAll(Nivel, Nivel);
        // Lo que producen los días que quedan por recorrer: sin nada, no se busca qué adelantar.
        TempDia.CalcSums(Produccion);
        ProduccionPosterior := TempDia.Produccion;

        TempDia.FindSet();
        repeat
            ProduccionPosterior -= TempDia.Produccion;
            TempDia."Existencias Inicio" := Saldo;
            Disponible := Saldo + TempDia.Recepciones + TempDia.Produccion;
            TempDia.Neta := 0;
            if TempDia."Necesidad Bruta" > Disponible then
                TempDia.Neta := TempDia."Necesidad Bruta" - Disponible;
            if EsFabricable and (TempDia.Neta > 0) then begin
                if ProduccionPosterior > 0 then begin
                    TempDia."Adelantado Orden" := AdelantarOrdenPosterior(TempDia, TempDia.Neta);
                    ProduccionPosterior -= TempDia."Adelantado Orden";
                end;
                TempDia.Fabricar := TempDia.Neta - TempDia."Adelantado Orden";
            end;
            Saldo := Disponible + TempDia."Adelantado Orden" + TempDia.Fabricar - TempDia."Necesidad Bruta";
            if TempDia.Fabricar > 0 then
                Saldo := 0;
            TempDia.Saldo := Saldo;

            // Cola del día: el físico es lo que había antes de hoy (lo que termina hoy llega tarde) y
            // la compra solo si llegó antes; lo que se fabrica hoy cubre lo que falta.
            // Los pedidos abiertos que terminan hoy o se adelantan de otro día solo cubren como «posible».
            PlanificadoLibre := TempDia.Produccion + TempDia."Adelantado Orden";
            ElaboracionLibre := TempDia.Fabricar;
            CubrirCola(TempDia, Nivel, Fisico, ComprasLibres, VencidasLibres, PlanificadoLibre, ElaboracionLibre);
            Fisico += PlanificadoLibre + ElaboracionLibre;
            ComprasLibres += TempDia.Recepciones;
            if TempDia.Fecha = PrimerDia then
                ComprasLibres -= CompraVencida;

            // Sobrante de las elaboraciones abiertas: el menor saldo desde la primera.
            TotalProduccion += TempDia.Produccion;
            if TotalProduccion > 0 then begin
                if not ConHolgura then
                    Holgura := Saldo
                else
                    if Saldo < Holgura then
                        Holgura := Saldo;
                ConHolgura := true;
            end;
            TempDia.Modify();
        until TempDia.Next() = 0;

        if ConHolgura and (Holgura > 0) then begin
            TempDia.FindLast();
            TempDia.Sobrante := Holgura;
            if TempDia.Sobrante > TotalProduccion then
                TempDia.Sobrante := TotalProduccion;
            TempDia.Modify();
        end;
        if EsFabricable then
            ProponerFabricar(TempDia, TempComponentes."Es Granel", Nivel);
    end;

    /// <summary>
    /// Lo que entra del componente hasta el último día: las compras pendientes de cualquier almacén
    /// por su fecha de recepción esperada (sin fecha no cuentan; las vencidas, el primer día, y
    /// quedan en CompraVencida) y, si se fabrica, sus pedidos de ensamblado abiertos por su
    /// vencimiento (los vencidos, el primer día).
    /// </summary>
    local procedure CargarEntradas(NoComponente: Code[20]; EsFabricable: Boolean)
    var
        TempEntrada: Record "PLF Necesidad Material" temporary;
    begin
        if not CompraVencidaDe.Get(NoComponente, CompraVencida) then
            CompraVencida := 0;
        TempEntrada.Copy(TempEntradas, true);
        TempEntrada.SetRange("No. Producto", NoComponente);
        if TempEntrada.FindSet() then
            repeat
                if EsFabricable then
                    SumarNecesidad(NoComponente, TempEntrada.Fecha, 0, TempEntrada.Recepciones, TempEntrada.Produccion)
                else
                    if TempEntrada.Recepciones <> 0 then
                        SumarNecesidad(NoComponente, TempEntrada.Fecha, 0, TempEntrada.Recepciones, 0);
            until TempEntrada.Next() = 0;
    end;

    /// <summary>
    /// Lee de una vez lo que entra hasta el último día y lo deja por componente y día en
    /// TempEntradas: las compras pendientes de cualquier almacén por su fecha de recepción esperada
    /// (sin fecha no cuentan; las vencidas, el primer día, y suman en CompraVencidaDe) y los pedidos
    /// de ensamblado abiertos por su vencimiento (los vencidos, el primer día).
    /// </summary>
    local procedure CargarEntradasPendientes()
    var
        LinCompra: Record "Purchase Line";
        CabEnsamblado: Record "Assembly Header";
        Vencida: Decimal;
    begin
        TempEntradas.Reset();
        TempEntradas.DeleteAll();
        Clear(CompraVencidaDe);
        LinCompra.SetRange("Document Type", LinCompra."Document Type"::Order);
        LinCompra.SetRange(Type, LinCompra.Type::Item);
        LinCompra.SetFilter("Expected Receipt Date", '<>%1&..%2', 0D, UltimoDia);
        LinCompra.SetFilter("Outstanding Qty. (Base)", '>0');
        LinCompra.SetLoadFields("No.", "Expected Receipt Date", "Outstanding Qty. (Base)");
        if LinCompra.FindSet() then
            repeat
                if LinCompra."Expected Receipt Date" < WorkDate() then begin
                    if not CompraVencidaDe.Get(LinCompra."No.", Vencida) then
                        Vencida := 0;
                    CompraVencidaDe.Set(LinCompra."No.", Vencida + LinCompra."Outstanding Qty. (Base)");
                end;
                SumarEntrada(LinCompra."No.", LinCompra."Expected Receipt Date", LinCompra."Outstanding Qty. (Base)", 0);
            until LinCompra.Next() = 0;
        // Pedidos pasados no cuentan: solo los que vencen desde hoy.
        CabEnsamblado.PLFFiltrarAbiertas(Configuracion.Almacen, PrimerDia, UltimoDia);
        CabEnsamblado.SetLoadFields("Item No.", "Due Date", "Remaining Quantity (Base)");
        if CabEnsamblado.FindSet() then
            repeat
                SumarEntrada(CabEnsamblado."Item No.", CabEnsamblado."Due Date", 0, CabEnsamblado."Remaining Quantity (Base)");
            until CabEnsamblado.Next() = 0;
    end;

    local procedure SumarEntrada(NoComponente: Code[20]; Fecha: Date; Recepcion: Decimal; Produccion: Decimal)
    begin
        if Fecha < PrimerDia then
            Fecha := PrimerDia;
        if not TempEntradas.Get(NoComponente, Fecha) then begin
            TempEntradas.Init();
            TempEntradas."No. Producto" := NoComponente;
            TempEntradas.Fecha := Fecha;
            TempEntradas.Insert();
        end;
        TempEntradas.Recepciones += Recepcion;
        TempEntradas.Produccion += Produccion;
        TempEntradas.Modify();
    end;

    /// <summary>
    /// Regla PLAN-01 de Node: lo que falta un día lo cubre una elaboración abierta del mismo producto
    /// que termina después, empezando por la que termina más tarde, y se le resta a lo que produce
    /// ese día. Así no se propone ni se pide material dos veces, aunque llegue tarde. Devuelve lo
    /// cubierto.
    /// </summary>
    local procedure AdelantarOrdenPosterior(TempDia: Record "PLF Necesidad Material" temporary; Cantidad: Decimal) Cubierto: Decimal
    var
        TempPosterior: Record "PLF Necesidad Material" temporary;
        Tomado: Decimal;
    begin
        TempPosterior.Copy(TempNecesidades, true);
        TempPosterior.SetRange("No. Producto", TempDia."No. Producto");
        TempPosterior.SetFilter(Fecha, '>%1', TempDia.Fecha);
        TempPosterior.SetFilter(Produccion, '>0');
        TempPosterior.Ascending(false);
        if TempPosterior.FindSet() then
            repeat
                Tomado := Cantidad - Cubierto;
                if Tomado > TempPosterior.Produccion then
                    Tomado := TempPosterior.Produccion;
                TempPosterior.Produccion -= Tomado;
                TempPosterior.Modify();
                Cubierto += Tomado;
            until (TempPosterior.Next() = 0) or (Cubierto >= Cantidad);
    end;

    /// <summary>
    /// Convierte lo que hay que fabricar del componente en fabricaciones propuestas que consumen sus
    /// componentes. Un granel se junta en elaboraciones: cada una empieza en un día con algo que
    /// fabricar y recoge los días siguientes hasta «Días que se juntan en una elaboración»; va en
    /// ese primer día («A Elaborar», «Fecha Inicio» = la más temprana de sus días) y consume en su
    /// inicio. Lo demás que se fabrica (un producto propio dentro de un pack) se fabrica el mismo
    /// día, sin antelación (Node).
    /// </summary>
    local procedure ProponerFabricar(var TempDia: Record "PLF Necesidad Material" temporary; EsGranel: Boolean; Nivel: Integer)
    var
        TempPrimerDia: Record "PLF Necesidad Material" temporary;
        Inicio: Date;
        NoMovLote: Integer;
        EnLote: Boolean;
    begin
        NoMovLote := 0;
        TempDia.SetFilter(Fabricar, '>0');
        if not TempDia.FindSet() then begin
            TempDia.SetRange(Fabricar);
            exit;
        end;
        TempPrimerDia.Copy(TempNecesidades, true);
        repeat
            if not EsGranel then begin
                UltimoMov += 1;
                PropuestaDelDia.Set(ClaveDia(TempDia."No. Producto", TempDia.Fecha), UltimoMov);
                ProponerFabricacion(UltimoMov, TempDia."No. Producto", TempDia.Fabricar, TempDia.Fecha, Nivel);
            end else begin
                if EnLote and (TempDia.Fecha - TempPrimerDia.Fecha > Configuracion."Dias Agrupar Elaboracion") then begin
                    ProponerFabricacion(NoMovLote, TempPrimerDia."No. Producto", TempPrimerDia."A Elaborar", TempPrimerDia."Fecha Inicio", Nivel);
                    EnLote := false;
                end;
                if not EnLote then begin
                    TempPrimerDia.Get(TempDia."No. Producto", TempDia.Fecha);
                    UltimoMov += 1;
                    NoMovLote := UltimoMov;
                    EnLote := true;
                end;
                Inicio := FechaInicioElaboracion(TempDia."No. Producto", TempDia.Fecha);
                if (TempPrimerDia."Fecha Inicio" = 0D) or (Inicio < TempPrimerDia."Fecha Inicio") then
                    TempPrimerDia."Fecha Inicio" := Inicio;
                TempPrimerDia."A Elaborar" += TempDia.Fabricar;
                TempPrimerDia.Modify();
                PropuestaDelDia.Set(ClaveDia(TempDia."No. Producto", TempDia.Fecha), NoMovLote);
            end;
        until TempDia.Next() = 0;
        if EnLote then
            ProponerFabricacion(NoMovLote, TempPrimerDia."No. Producto", TempPrimerDia."A Elaborar", TempPrimerDia."Fecha Inicio", Nivel);
        TempDia.SetRange(Fabricar);
    end;

    /// <summary>
    /// Reparte el día entre las fabricaciones que consumen el componente, por orden de cola: cada
    /// una toma físico (verde), compras llegadas antes y no usadas (naranja), compras vencidas
    /// (rojo: no se sabe cuándo llegan), pedidos de ensamblado abiertos que terminan ese día o se
    /// adelantan de otro (posible: se cumple si se terminan a tiempo), lo que se propone fabricar ese día (lila, que AsignarEstados
    /// cambia por el estado de esa fabricación) y el resto falta (rojo). El estado del consumo es el
    /// peor tramo; un resto de hasta min(0,5; 1 %) de lo que consume no cuenta (Node).
    /// </summary>
    local procedure CubrirCola(TempDia: Record "PLF Necesidad Material" temporary; Nivel: Integer; var Fisico: Decimal; var ComprasLibres: Decimal; var VencidasLibres: Decimal; var PlanificadoLibre: Decimal; var ElaboracionLibre: Decimal)
    var
        Pendiente: Decimal;
        Vencido: Decimal;
        Tolerancia: Decimal;
    begin
        // Solo los consumos del componente ese día, en el orden de la cola de sus fabricaciones.
        TempCola.SetRange("No. Componente", TempDia."No. Producto");
        TempCola.SetRange(Fecha, TempDia.Fecha);
        if TempCola.FindSet() then
            repeat
                Pendiente := TempCola.Necesidad;
                TempCola."Cubierto Stock" := Tomar(Pendiente, Fisico);
                TempCola."Cubierto Compra" := Tomar(Pendiente, ComprasLibres);
                Vencido := Tomar(Pendiente, VencidasLibres);
                TempCola."Cubierto Compra" += Vencido;
                TempCola."Cubierto Planificado" := Tomar(Pendiente, PlanificadoLibre);
                TempCola."Cubierto Elaborar" := Tomar(Pendiente, ElaboracionLibre);
                TempCola.Falta := Pendiente;
                Tolerancia := TempCola.Necesidad / 100;
                if Tolerancia > 0.5 then
                    Tolerancia := 0.5;
                case true of
                    TempCola.Falta + Vencido > Tolerancia:
                        TempCola.Estado := TempCola.Estado::Falta;
                    TempCola."Cubierto Elaborar" > Tolerancia:
                        TempCola.Estado := TempCola.Estado::Elaborar;
                    TempCola."Cubierto Planificado" > Tolerancia:
                        TempCola.Estado := TempCola.Estado::Posible;
                    TempCola."Cubierto Compra" > Tolerancia:
                        TempCola.Estado := TempCola.Estado::Compra;
                    else
                        TempCola.Estado := TempCola.Estado::Hay;
                end;
                TempCola.Nivel := Nivel;
                TempCola.Modify();
            until TempCola.Next() = 0;
    end;

    /// <summary>
    /// Toma de la fuente lo que pueda de lo pendiente y lo descuenta de las dos.
    /// </summary>
    local procedure Tomar(var Pendiente: Decimal; var Fuente: Decimal) Tomado: Decimal
    begin
        if (Pendiente <= 0) or (Fuente <= 0) then
            exit(0);
        Tomado := Pendiente;
        if Tomado > Fuente then
            Tomado := Fuente;
        Pendiente -= Tomado;
        Fuente -= Tomado;
    end;

    /// <summary>
    /// Lo que se propone fabricar pasa a ser una fabricación (propuesta, elaboración, sin línea ni
    /// día) que consume sus componentes en la fecha dada.
    /// </summary>
    local procedure ProponerFabricacion(NoMov: Integer; NoProducto: Code[20]; Cantidad: Decimal; Fecha: Date; Nivel: Integer)
    begin
        TempFabricaciones.Init();
        TempFabricaciones."No. Mov." := NoMov;
        TempFabricaciones.Tipo := TempFabricaciones.Tipo::Propuesta;
        TempFabricaciones.Origen := TempFabricaciones.Origen::Planificador;
        TempFabricaciones."Es Elaboracion" := true;
        TempFabricaciones."No. Producto" := NoProducto;
        TempFabricaciones."Cantidad Base" := Cantidad;
        TempFabricaciones.Lunes := Calendario.LunesSemana(Fecha);
        TempFabricaciones.Fecha := Fecha;
        TempFabricaciones.Insert();
        AnadirConsumosFabricacion(TempFabricaciones, Nivel + 1);
    end;

    local procedure ClaveDia(NoProducto: Code[20]; Fecha: Date): Text
    begin
        exit(NoProducto + '|' + Format(Fecha, 0, 9));
    end;

    /// <summary>
    /// Estado de material de cada fabricación: el peor de sus consumos; sin consumos, sin L.M.
    /// </summary>
    local procedure AsignarEstados()
    var
        TempFabricacion: Record "PLF Fabricacion" temporary;
    begin
        TempFabricacion.Copy(TempFabricaciones, true);
        TempFabricacion.Reset();
        if TempFabricacion.FindSet() then
            repeat
                EstadoFabricacion(TempFabricacion."No. Mov.");
            until TempFabricacion.Next() = 0;
    end;

    /// <summary>
    /// Orden de gravedad de los estados para quedarse con el peor: hay, llega compra, posible si se
    /// termina el granel, falta elaborar, falta y sin L.M.
    /// </summary>
    local procedure Gravedad(Estado: Enum "PLF Estado Material"): Integer
    begin
        case Estado of
            Estado::Hay:
                exit(0);
            Estado::Compra:
                exit(1);
            Estado::Posible:
                exit(2);
            Estado::Elaborar:
                exit(3);
            Estado::Falta:
                exit(4);
        end;
        exit(5);
    end;

    /// <summary>
    /// Estado de material de la fabricación, que deja guardado en ella. Un consumo que se cubre con
    /// lo que se propone fabricar toma el estado de esa fabricación (Node): con todo su material en
    /// casa, falta elaborar (lila); si depende de una compra, llega compra; si le falta, falta.
    /// </summary>
    local procedure EstadoFabricacion(NoMov: Integer) Estado: Enum "PLF Estado Material"
    var
        TempFabricacion: Record "PLF Fabricacion" temporary;
        TempConsumo: Record "PLF Consumo Material" temporary;
        EstadoConsumo: Enum "PLF Estado Material";
        NoMovPropuesta: Integer;
    begin
        if EstadoResuelto.ContainsKey(NoMov) then
            exit(Enum::"PLF Estado Material".FromInteger(EstadoResuelto.Get(NoMov)));
        if EstadoEnCurso.Contains(NoMov) then
            exit(Estado::Falta);
        EstadoEnCurso.Add(NoMov);
        Estado := Estado::"Sin LM";
        TempConsumo.Copy(TempConsumos, true);
        TempConsumo.Reset();
        TempConsumo.SetRange("No. Mov. Fabricacion", NoMov);
        if TempConsumo.FindSet() then begin
            Estado := Estado::Hay;
            repeat
                EstadoConsumo := TempConsumo.Estado;
                if EstadoConsumo = EstadoConsumo::Elaborar then
                    if PropuestaDelDia.Get(ClaveDia(TempConsumo."No. Componente", TempConsumo.Fecha), NoMovPropuesta) then begin
                        case EstadoFabricacion(NoMovPropuesta) of
                            Estado::Compra:
                                EstadoConsumo := EstadoConsumo::Compra;
                            Estado::Falta:
                                EstadoConsumo := EstadoConsumo::Falta;
                        end;
                        if EstadoConsumo <> TempConsumo.Estado then begin
                            TempConsumo.Estado := EstadoConsumo;
                            TempConsumo.Modify();
                        end;
                    end;
                if Gravedad(EstadoConsumo) > Gravedad(Estado) then
                    Estado := EstadoConsumo;
            until TempConsumo.Next() = 0;
        end;
        TempFabricacion.Copy(TempFabricaciones, true);
        TempFabricacion.Reset();
        TempFabricacion.Get(NoMov);
        TempFabricacion."Estado Material" := Estado;
        TempFabricacion.Modify();
        EstadoEnCurso.Remove(NoMov);
        EstadoResuelto.Add(NoMov, Estado.AsInteger());
    end;

    /// <summary>
    /// La cantidad subida a la cantidad mínima y al múltiplo.
    /// </summary>
    local procedure AjustarCantidad(Cantidad: Decimal; CantidadMinima: Decimal; Multiplo: Decimal): Decimal
    begin
        if Cantidad <= 0 then
            exit(0);
        if Cantidad < CantidadMinima then
            Cantidad := CantidadMinima;
        if Multiplo > 0 then
            Cantidad := Round(Cantidad / Multiplo, 1, '>') * Multiplo;
        exit(Cantidad);
    end;

    /// <summary>
    /// La elaboración abierta del granel que vence ese día, si la hay.
    /// </summary>
    local procedure BuscarElaboracionAbierta(NoGranel: Code[20]; Fecha: Date; var CabEnsamblado: Record "Assembly Header"): Boolean
    begin
        CabEnsamblado.Reset();
        CabEnsamblado.PLFFiltrarAbiertas(Configuracion.Almacen, Fecha, Fecha);
        CabEnsamblado.SetRange("Item No.", NoGranel);
        exit(CabEnsamblado.FindFirst());
    end;

    /// <summary>
    /// Componentes de la L.M. del producto en unidad base, en un cursor propio sobre las L.M. leídas
    /// en LeerDatos: se puede recorrer en recursión.
    /// </summary>
    local procedure FiltrarHijos(NoProductoPadre: Code[20]; var TempHijo: Record "BOM Component" temporary): Boolean
    begin
        TempHijo.Copy(TempLM, true);
        TempHijo.SetRange("Parent Item No.", NoProductoPadre);
        exit(TempHijo.FindSet());
    end;
}
