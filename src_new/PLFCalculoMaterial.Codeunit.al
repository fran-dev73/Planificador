namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;
using Microsoft.Inventory;
using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Requisition;
using Microsoft.Purchases.Document;

/// <summary>
/// Cálculo de material en una sola pasada por día y por nivel: qué granel elaborar, cuánto y
/// cuándo, qué insumos faltan y cuándo pedirlos, y el semáforo de material de cada fabricación.
/// Durante el cálculo trabaja sobre las temporales del llamador (compartidas) y guarda en
/// TempComponentes una fila por componente (fecha vacía) con su nivel, clase, stock y stock de
/// seguridad, y en TempLM las L.M. ya leídas.
/// </summary>
codeunit 53005 "PLF Calculo Material"
{
    var
        Configuracion: Record "PLF Configuracion";
        TempFabricaciones: Record "PLF Fabricacion" temporary;
        TempNecesidades: Record "PLF Necesidad Material" temporary;
        TempConsumos: Record "PLF Consumo Material" temporary;
        TempComponentes: Record "PLF Necesidad Material" temporary;
        TempLM: Record "BOM Component" temporary;
        Ruta: List of [Code[20]];
        PrimerDia: Date;
        UltimoDia: Date;
        UltimoMov: Integer;

    /// <summary>
    /// Calcula el material de las fabricaciones entre las dos fechas: devuelve las fabricaciones con
    /// su estado de material, la necesidad por componente y día y el consumo de cada fabricación.
    /// Si TempFabricacion llega vacía se carga con PLF Gestion Secuenciacion.CargarFabricaciones.
    /// Las elaboraciones de granel que se proponen se añaden a TempFabricacion (tipo propuesta,
    /// elaboración, sin línea ni día). Para que el saldo sea real, DesdeFecha debe ser hoy.
    /// </summary>
    procedure Calcular(DesdeFecha: Date; HastaFecha: Date; var TempFabricacion: Record "PLF Fabricacion" temporary; var TempNecesidad: Record "PLF Necesidad Material" temporary; var TempConsumo: Record "PLF Consumo Material" temporary)
    var
        TempOrden: Record "PLF Necesidad Material" temporary;
        GestionSecuenciacion: Codeunit "PLF Gestion Secuenciacion";
    begin
        Configuracion.LeerConfiguracion();
        Configuracion.TestField(Almacen);
        PrimerDia := DesdeFecha;
        if PrimerDia < WorkDate() then
            PrimerDia := WorkDate();
        UltimoDia := HastaFecha;
        TempFabricaciones.Copy(TempFabricacion, true);
        TempNecesidades.Copy(TempNecesidad, true);
        TempConsumos.Copy(TempConsumo, true);
        TempNecesidades.Reset();
        TempNecesidades.DeleteAll();
        TempConsumos.Reset();
        TempConsumos.DeleteAll();
        TempComponentes.Reset();
        TempComponentes.DeleteAll();
        TempLM.Reset();
        TempLM.DeleteAll();
        Clear(Ruta);

        // Las elaboraciones propuestas en un cálculo anterior se vuelven a proponer.
        TempFabricaciones.Reset();
        TempFabricaciones.SetRange(Tipo, TempFabricaciones.Tipo::Propuesta);
        TempFabricaciones.SetRange("Es Elaboracion", true);
        TempFabricaciones.DeleteAll();
        TempFabricaciones.Reset();
        if TempFabricaciones.IsEmpty() then
            GestionSecuenciacion.CargarFabricaciones(DesdeFecha, HastaFecha, TempFabricacion);
        if TempFabricaciones.FindLast() then
            UltimoMov := TempFabricaciones."No. Mov.";

        if TempFabricaciones.FindSet() then
            repeat
                AnadirConsumosFabricacion(TempFabricaciones, 1);
            until TempFabricaciones.Next() = 0;

        // Un componente siempre tiene más nivel que quien lo consume: al llegar a él ya tiene
        // toda su necesidad, también la de las elaboraciones propuestas en los niveles anteriores.
        TempOrden.Copy(TempComponentes, true);
        TempOrden.SetCurrentKey(Nivel, "No. Producto", Fecha);
        TempOrden.SetFilter(Nivel, '>0');
        if TempOrden.FindSet() then
            repeat
                ProcesarComponente(TempOrden."No. Producto", TempOrden.Nivel);
            until TempOrden.Next() = 0;

        AsignarEstados();
        TempNecesidades.Reset();
        TempConsumos.Reset();
        TempFabricaciones.Reset();
    end;

    /// <summary>
    /// Pasa la necesidad por días de los componentes que se compran a semanas ISO (fecha = lunes),
    /// solo las semanas con movimiento: neta = necesidad + stock de seguridad − (stock + entradas),
    /// a pedir con la cantidad mínima y el múltiplo y fecha de pedido para tenerlo el primer día de
    /// la semana en que falta. Lo pedido en una semana cuenta como stock en las siguientes.
    /// </summary>
    procedure ResumenSemanal(var TempNecesidad: Record "PLF Necesidad Material" temporary; var TempSemana: Record "PLF Necesidad Material" temporary)
    var
        TempDia: Record "PLF Necesidad Material" temporary;
        Producto: Record Item;
        Calendario: Codeunit "PLF Calendario";
        Lunes: Date;
        FechaFalta: Date;
        StockSeguridad: Decimal;
        CantidadMinima: Decimal;
        Multiplo: Decimal;
        Saldo: Decimal;
        Corriente: Decimal;
    begin
        TempSemana.Reset();
        TempSemana.DeleteAll();
        Configuracion.LeerConfiguracion();
        TempDia.Copy(TempNecesidad, true);
        TempDia.Reset();
        TempDia.SetRange(Fabricable, false);
        Producto.SetLoadFields("Safety Stock Quantity", "Minimum Order Quantity", "Order Multiple");
        if TempDia.FindSet() then
            repeat
                if TempDia."No. Producto" <> Producto."No." then begin
                    Producto.Get(TempDia."No. Producto");
                    Producto.PLFParametrosReposicion(Configuracion.Almacen, StockSeguridad, CantidadMinima, Multiplo);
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
                    TempSemana."Stock Seguridad" := StockSeguridad;
                    TempSemana.Insert();
                    FechaFalta := 0D;
                end;
                TempSemana."Necesidad Bruta" += TempDia."Necesidad Bruta";
                TempSemana.Recepciones += TempDia.Recepciones;
                TempSemana.Produccion += TempDia.Produccion;
                Corriente := TempSemana."Existencias Inicio" + TempSemana.Recepciones + TempSemana.Produccion - TempSemana."Necesidad Bruta";
                if (Corriente < StockSeguridad) and (FechaFalta = 0D) then
                    FechaFalta := TempDia.Fecha;
                TempSemana.Neta := 0;
                if Corriente < StockSeguridad then
                    TempSemana.Neta := StockSeguridad - Corriente;
                TempSemana."A Pedir" := AjustarCantidad(TempSemana.Neta, CantidadMinima, Multiplo);
                if TempSemana."A Pedir" = 0 then
                    TempSemana."Fecha Pedido" := 0D
                else
                    if TempSemana."Fecha Pedido" = 0D then
                        TempSemana."Fecha Pedido" := FechaPedido(TempSemana."No. Producto", false, FechaFalta);
                TempSemana.Saldo := Corriente + TempSemana."A Pedir";
                Saldo := TempSemana.Saldo;
                TempSemana.Modify();
            until TempDia.Next() = 0;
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
                GestionSecuenciacion.CrearPedidoEnsamblado(TempElaborar."No. Producto", TempElaborar."A Elaborar", TempElaborar.Fecha, '', 0);
        until TempElaborar.Next() = 0;
        exit(StrSubstNo(ElaboracionesCreadasMsg, Nuevas, Ampliadas));
    end;

    /// <summary>
    /// Fecha en que hay que pedir (compra) o empezar (ensamblado) un producto para tenerlo en la fecha
    /// de necesidad, con los plazos de BC: plazo del proveedor o de la ficha de almacén, plazo de
    /// seguridad, manipulación y calendarios.
    /// </summary>
    procedure FechaPedido(NoProducto: Code[20]; Fabricable: Boolean; FechaNecesidad: Date): Date
    var
        Producto: Record Item;
        GestionPlazos: Codeunit "Lead-Time Management";
        TipoPedido: Enum "Requisition Ref. Order Type";
        CodProveedor: Code[20];
        Plazo: Code[20];
        FechaFin: Date;
    begin
        Configuracion.LeerConfiguracion();
        if Fabricable then begin
            TipoPedido := TipoPedido::Assembly;
            Plazo := GestionPlazos.ManufacturingLeadTime(NoProducto, Configuracion.Almacen, '');
        end else begin
            Producto.SetLoadFields("Vendor No.");
            if Producto.Get(NoProducto) then
                CodProveedor := Producto."Vendor No.";
            TipoPedido := TipoPedido::Purchase;
            Plazo := GestionPlazos.PurchaseLeadTime(NoProducto, Configuracion.Almacen, '', CodProveedor);
        end;
        FechaFin := GestionPlazos.GetPlannedEndingDate(NoProducto, Configuracion.Almacen, '', FechaNecesidad, CodProveedor, TipoPedido);
        exit(GestionPlazos.GetPlannedStartingDate(NoProducto, Configuracion.Almacen, '', CodProveedor, Plazo, TipoPedido, FechaFin));
    end;

    /// <summary>
    /// Pone la fecha (como pronto el primer día del cálculo) y el orden en la cola de consumo de la
    /// fabricación y añade lo que consume: un pedido de ensamblado, sus líneas reales; lo demás, su
    /// L.M. en unidad base por la cantidad.
    /// </summary>
    local procedure AnadirConsumosFabricacion(var TempFabricacion: Record "PLF Fabricacion" temporary; Nivel: Integer)
    var
        LinEnsamblado: Record "Assembly Line";
        TempHijo: Record "BOM Component" temporary;
    begin
        if TempFabricacion.Fecha < PrimerDia then
            TempFabricacion.Fecha := PrimerDia;
        TempFabricacion."Orden Cola" := OrdenCola(TempFabricacion);
        TempFabricacion.Modify();
        if TempFabricacion.Tipo = TempFabricacion.Tipo::Pedido then begin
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
        if FiltrarHijos(TempFabricacion."No. Producto", TempHijo) then
            repeat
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
    /// Suma a la fabricación y a la necesidad del día lo que consume de un componente. Los productos
    /// propios no cuentan: su demanda es su propia fabricación.
    /// </summary>
    local procedure AnadirConsumo(TempFabricacion: Record "PLF Fabricacion" temporary; NoComponente: Code[20]; Cantidad: Decimal; Nivel: Integer)
    begin
        if Cantidad <= 0 then
            exit;
        Visitar(NoComponente, Nivel);
        if not TempComponentes.Get(NoComponente, 0D) then
            exit;
        if EsAcabado(TempComponentes) then
            exit;
        if TempConsumos.Get(TempFabricacion."No. Mov.", NoComponente) then begin
            TempConsumos.Necesidad += Cantidad;
            TempConsumos.Modify();
        end else begin
            TempConsumos.Init();
            TempConsumos."No. Mov. Fabricacion" := TempFabricacion."No. Mov.";
            TempConsumos."No. Componente" := NoComponente;
            TempConsumos.Fecha := TempFabricacion.Fecha;
            TempConsumos.Necesidad := Cantidad;
            TempConsumos.Insert();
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
    /// Nivel de cada componente: el mayor con que se llega a él por las L.M. de los graneles que se
    /// elaboran. Protegido contra ciclos con la ruta en curso.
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
        if not (TempComponentes."Es Granel" and TempComponentes.Fabricable) then
            exit;
        Ruta.Add(NoProducto);
        if FiltrarHijos(NoProducto, TempHijo) then
            repeat
                Visitar(TempHijo."No.", Nivel + 1);
            until TempHijo.Next() = 0;
        Ruta.Remove(NoProducto);
    end;

    /// <summary>
    /// Fila del componente (fecha vacía) con su nivel, clase, stock en el almacén y stock de
    /// seguridad. Fabricable: producto propio, o granel con L.M. de ensamblado (se elabora).
    /// </summary>
    local procedure Registrar(NoProducto: Code[20]; Nivel: Integer): Boolean
    var
        Producto: Record Item;
        StockSeguridad: Decimal;
        CantidadMinima: Decimal;
        Multiplo: Decimal;
    begin
        Producto.SetLoadFields("Clase de articulo", "Safety Stock Quantity", "Minimum Order Quantity", "Order Multiple");
        if not Producto.Get(NoProducto) then
            exit(false);
        Producto.SetRange("Location Filter", Configuracion.Almacen);
        Producto.CalcFields(Inventory);
        Producto.PLFParametrosReposicion(Configuracion.Almacen, StockSeguridad, CantidadMinima, Multiplo);
        TempComponentes.Init();
        TempComponentes."No. Producto" := NoProducto;
        TempComponentes.Fecha := 0D;
        TempComponentes.Nivel := Nivel;
        TempComponentes."Es Granel" := Producto.PLFEsGranel();
        TempComponentes.Fabricable := Producto.PLFEsProductoPropio() or Producto.PLFFabricable();
        TempComponentes."Existencias Inicio" := Producto.Inventory;
        TempComponentes."Stock Seguridad" := StockSeguridad;
        TempComponentes.Insert();
        exit(true);
    end;

    /// <summary>
    /// Producto propio: se fabrica y no se compra ni se elabora como granel.
    /// </summary>
    local procedure EsAcabado(TempComponente: Record "PLF Necesidad Material" temporary): Boolean
    begin
        exit(TempComponente.Fabricable and not TempComponente."Es Granel");
    end;

    /// <summary>
    /// Recorre los días con movimiento del componente. Saldo proyectado = stock + recepciones +
    /// producción + a elaborar − necesidad. En un granel que se elabora, donde no llega a la
    /// necesidad más el stock de seguridad se propone elaborar la diferencia (con cantidad mínima,
    /// salvo que ya haya una elaboración abierta ese día, y múltiplo) y sus componentes se piden en
    /// la fecha de inicio. Después reparte el día entre la cola de fabricaciones.
    /// </summary>
    local procedure ProcesarComponente(NoComponente: Code[20]; Nivel: Integer)
    var
        Producto: Record Item;
        TempDia: Record "PLF Necesidad Material" temporary;
        StockSeguridad: Decimal;
        CantidadMinima: Decimal;
        Multiplo: Decimal;
        Saldo: Decimal;
        Fisico: Decimal;
        ComprasLibres: Decimal;
        ElaboracionLibre: Decimal;
        Disponible: Decimal;
        TotalProduccion: Decimal;
        Holgura: Decimal;
        Elaborable: Boolean;
        ConHolgura: Boolean;
    begin
        TempComponentes.Get(NoComponente, 0D);
        if EsAcabado(TempComponentes) then
            exit;
        TempDia.Copy(TempNecesidades, true);
        TempDia.SetRange("No. Producto", NoComponente);
        if TempDia.IsEmpty() then
            exit;
        Elaborable := TempComponentes."Es Granel" and TempComponentes.Fabricable;
        Saldo := TempComponentes."Existencias Inicio";
        if Saldo > 0 then
            Fisico := Saldo;
        Producto.SetLoadFields("Safety Stock Quantity", "Minimum Order Quantity", "Order Multiple");
        Producto.Get(NoComponente);
        Producto.PLFParametrosReposicion(Configuracion.Almacen, StockSeguridad, CantidadMinima, Multiplo);
        CargarEntradas(NoComponente, Elaborable);
        TempDia.ModifyAll(Nivel, Nivel);

        TempDia.FindSet();
        repeat
            TempDia."Existencias Inicio" := Saldo;
            Disponible := Saldo + TempDia.Recepciones + TempDia.Produccion;
            TempDia.Neta := 0;
            if TempDia."Necesidad Bruta" + StockSeguridad > Disponible then
                TempDia.Neta := TempDia."Necesidad Bruta" + StockSeguridad - Disponible;
            if Elaborable and (TempDia.Neta > 0) then begin
                if TempDia.Produccion > 0 then
                    TempDia."A Elaborar" := AjustarCantidad(TempDia.Neta, 0, Multiplo)
                else
                    TempDia."A Elaborar" := AjustarCantidad(TempDia.Neta, CantidadMinima, Multiplo);
                TempDia."Fecha Inicio" := FechaPedido(NoComponente, true, TempDia.Fecha);
            end;
            Saldo := Disponible + TempDia."A Elaborar" - TempDia."Necesidad Bruta";
            TempDia.Saldo := Saldo;

            // Cola del día: lo producido hasta hoy es físico; la compra solo si llegó antes.
            Fisico += TempDia.Produccion;
            ElaboracionLibre := TempDia."A Elaborar";
            CubrirCola(TempDia, Nivel, Fisico, ComprasLibres, ElaboracionLibre);
            Fisico += ElaboracionLibre;
            ComprasLibres += TempDia.Recepciones;

            // Sobrante de las elaboraciones abiertas: el menor exceso sobre el stock de seguridad
            // desde la primera.
            TotalProduccion += TempDia.Produccion;
            if TotalProduccion > 0 then begin
                if not ConHolgura then
                    Holgura := Saldo - StockSeguridad
                else
                    if Saldo - StockSeguridad < Holgura then
                        Holgura := Saldo - StockSeguridad;
                ConHolgura := true;
            end;
            TempDia.Modify();
            if TempDia."A Elaborar" > 0 then
                ProponerElaboracion(TempDia, Nivel);
        until TempDia.Next() = 0;

        if ConHolgura and (Holgura > 0) then begin
            TempDia.FindLast();
            TempDia.Sobrante := Holgura;
            if TempDia.Sobrante > TotalProduccion then
                TempDia.Sobrante := TotalProduccion;
            TempDia.Modify();
        end;
    end;

    /// <summary>
    /// Lo que entra del componente en el almacén hasta el último día: las compras pendientes por su
    /// fecha de recepción esperada (las atrasadas, el primer día) y, si es un granel que se elabora,
    /// sus elaboraciones abiertas por su fecha de vencimiento.
    /// </summary>
    local procedure CargarEntradas(NoComponente: Code[20]; Elaborable: Boolean)
    var
        LinCompra: Record "Purchase Line";
        CabEnsamblado: Record "Assembly Header";
        Fecha: Date;
    begin
        LinCompra.SetRange("Document Type", LinCompra."Document Type"::Order);
        LinCompra.SetRange(Type, LinCompra.Type::Item);
        LinCompra.SetRange("No.", NoComponente);
        LinCompra.SetRange("Location Code", Configuracion.Almacen);
        LinCompra.SetRange("Expected Receipt Date", 0D, UltimoDia);
        LinCompra.SetFilter("Outstanding Qty. (Base)", '>0');
        LinCompra.SetLoadFields("Expected Receipt Date", "Outstanding Qty. (Base)");
        if LinCompra.FindSet() then
            repeat
                Fecha := LinCompra."Expected Receipt Date";
                if Fecha < PrimerDia then
                    Fecha := PrimerDia;
                SumarNecesidad(NoComponente, Fecha, 0, LinCompra."Outstanding Qty. (Base)", 0);
            until LinCompra.Next() = 0;
        if not Elaborable then
            exit;
        CabEnsamblado.PLFFiltrarAbiertas(Configuracion.Almacen, PrimerDia, UltimoDia);
        CabEnsamblado.SetRange("Item No.", NoComponente);
        CabEnsamblado.SetLoadFields("Due Date", "Remaining Quantity (Base)");
        if CabEnsamblado.FindSet() then
            repeat
                SumarNecesidad(NoComponente, CabEnsamblado."Due Date", 0, 0, CabEnsamblado."Remaining Quantity (Base)");
            until CabEnsamblado.Next() = 0;
    end;

    /// <summary>
    /// Reparte el día entre las fabricaciones que consumen el componente, por orden de cola: cada
    /// una toma físico (verde), compras llegadas antes y no usadas (naranja), granel propuesto ese
    /// día (lila) y el resto falta (rojo). El estado del consumo es el peor tramo.
    /// </summary>
    local procedure CubrirCola(TempDia: Record "PLF Necesidad Material" temporary; Nivel: Integer; var Fisico: Decimal; var ComprasLibres: Decimal; var ElaboracionLibre: Decimal)
    var
        TempCola: Record "PLF Fabricacion" temporary;
        Pendiente: Decimal;
    begin
        TempCola.Copy(TempFabricaciones, true);
        TempCola.SetCurrentKey(Fecha, "Orden Cola", "No. Documento");
        TempCola.SetRange(Fecha, TempDia.Fecha);
        if TempCola.FindSet() then
            repeat
                if TempConsumos.Get(TempCola."No. Mov.", TempDia."No. Producto") then begin
                    Pendiente := TempConsumos.Necesidad;
                    TempConsumos."Cubierto Stock" := Tomar(Pendiente, Fisico);
                    TempConsumos."Cubierto Compra" := Tomar(Pendiente, ComprasLibres);
                    TempConsumos."Cubierto Elaborar" := Tomar(Pendiente, ElaboracionLibre);
                    TempConsumos.Falta := Pendiente;
                    case true of
                        TempConsumos.Falta > 0:
                            TempConsumos.Estado := TempConsumos.Estado::Falta;
                        TempConsumos."Cubierto Elaborar" > 0:
                            TempConsumos.Estado := TempConsumos.Estado::Elaborar;
                        TempConsumos."Cubierto Compra" > 0:
                            TempConsumos.Estado := TempConsumos.Estado::Compra;
                        else
                            TempConsumos.Estado := TempConsumos.Estado::Hay;
                    end;
                    TempConsumos.Nivel := Nivel;
                    TempConsumos.Modify();
                end;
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
    /// La elaboración propuesta del granel pasa a ser una fabricación (propuesta, elaboración, sin
    /// línea ni día) que consume sus componentes en la fecha de inicio.
    /// </summary>
    local procedure ProponerElaboracion(TempDia: Record "PLF Necesidad Material" temporary; Nivel: Integer)
    var
        Calendario: Codeunit "PLF Calendario";
    begin
        UltimoMov += 1;
        TempFabricaciones.Init();
        TempFabricaciones."No. Mov." := UltimoMov;
        TempFabricaciones.Tipo := TempFabricaciones.Tipo::Propuesta;
        TempFabricaciones.Origen := TempFabricaciones.Origen::Planificador;
        TempFabricaciones."Es Elaboracion" := true;
        TempFabricaciones."No. Producto" := TempDia."No. Producto";
        TempFabricaciones."Cantidad Base" := TempDia."A Elaborar";
        TempFabricaciones.Lunes := Calendario.LunesSemana(TempDia.Fecha);
        TempFabricaciones.Fecha := TempDia."Fecha Inicio";
        TempFabricaciones.Insert();
        AnadirConsumosFabricacion(TempFabricaciones, Nivel + 1);
    end;

    /// <summary>
    /// Estado de material de cada fabricación: el peor de sus consumos; sin consumos, sin L.M.
    /// </summary>
    local procedure AsignarEstados()
    var
        Estado: Enum "PLF Estado Material";
    begin
        TempFabricaciones.Reset();
        if TempFabricaciones.FindSet() then
            repeat
                Estado := Estado::"Sin LM";
                TempConsumos.SetRange("No. Mov. Fabricacion", TempFabricaciones."No. Mov.");
                if TempConsumos.FindSet() then begin
                    Estado := Estado::Hay;
                    repeat
                        if TempConsumos.Estado.AsInteger() > Estado.AsInteger() then
                            Estado := TempConsumos.Estado;
                    until TempConsumos.Next() = 0;
                end;
                TempFabricaciones."Estado Material" := Estado;
                TempFabricaciones.Modify();
            until TempFabricaciones.Next() = 0;
        TempConsumos.Reset();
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
    /// Componentes de la L.M. del producto en unidad base, en un cursor propio sobre las L.M. ya
    /// leídas: cada L.M. se lee de BC una sola vez y se puede recorrer en recursión.
    /// </summary>
    local procedure FiltrarHijos(NoProductoPadre: Code[20]; var TempHijo: Record "BOM Component" temporary): Boolean
    var
        Producto: Record Item;
    begin
        TempHijo.Copy(TempLM, true);
        TempHijo.SetRange("Parent Item No.", NoProductoPadre);
        if TempHijo.IsEmpty() then begin
            Producto."No." := NoProductoPadre;
            Producto.PLFComponentesBase(TempLM);
        end;
        exit(TempHijo.FindSet());
    end;
}
