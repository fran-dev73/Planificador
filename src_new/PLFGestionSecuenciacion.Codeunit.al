namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;

/// <summary>
/// Secuenciación con datos de BC: ventana de semanas, grupos de lo pendiente del plan, huecos de las
/// líneas, propuesta guardada (común a todos los usuarios), mover fabricaciones, crear pedidos de
/// ensamblado y la lista unificada de fabricaciones (pedidos de ensamblado, propuestas y pendiente).
/// </summary>
codeunit 53004 "PLF Gestion Secuenciacion"
{
    var
        Configuracion: Record "PLF Configuracion";
        TempDatosProducto: Record "PLF Fabricacion" temporary;
        TempFormato: Record "PLF Formato" temporary;
        Calendario: Codeunit "PLF Calendario";
        Secuenciador: Codeunit "PLF Secuenciador";
        CalculoPlan: Codeunit "PLF Calculo Plan";
        UltimoNoMov: Integer;
        ConfiguracionLeida: Boolean;
        PedidoTok: Label 'P:', Locked = true;
        PropuestaTok: Label 'S:', Locked = true;
        NadaQueSecuenciarMsg: Label 'No hay nada pendiente de fabricar en el plan.';
        PropuestaGeneradaMsg: Label 'Propuesta generada: %1 fabricaciones colocadas y %2 sin colocar.', Comment = '%1 = fabricaciones colocadas, %2 = fabricaciones sin colocar';
        SustituirPropuestaQst: Label 'Ya hay una propuesta de secuenciación, común a todos los usuarios.\\Sí: se borra, también lo que se haya movido a mano, y se genera otra con lo pendiente del plan.\\No: no se cambia nada.\\¿Generar una propuesta nueva?';
        SinColocadasErr: Label 'La propuesta no tiene ninguna fabricación con día.';
        CrearPedidosQst: Label 'Sí: se crea un pedido de ensamblado por cada una de las %1 fabricaciones con día de la propuesta, en su línea, día y orden; se recalcula el plan de esos productos y se borra la propuesta. Lo que no tiene día no se crea y vuelve a quedar pendiente en el plan.\\No: no se crea nada y la propuesta queda como está.\\¿Crear los pedidos de ensamblado?', Comment = '%1 = número de fabricaciones con día';
        PedidosCreadosMsg: Label 'Se han creado %1 pedidos de ensamblado.', Comment = '%1 = número de pedidos de ensamblado';
        FabricacionNoEncontradaErr: Label 'No se encuentra la fabricación %1. Actualice la vista.', Comment = '%1 = clave de la fabricación';
        SinLineaErr: Label 'El producto %1 no tiene línea de embotellado. Asigne en su ficha un formato con línea.', Comment = '%1 = nº de producto';
        OtraLineaErr: Label 'El producto %1 se embotella en la línea %2. No se puede llevar a la línea %3.', Comment = '%1 = nº de producto, %2 = línea de su formato, %3 = línea de destino';
        DiaPasadoTxt: Label 'El día %1 es hoy o ya ha pasado.', Comment = '%1 = día';
        TardeTxt: Label '%1 se fabrica después de la semana del %2, en la que hace falta.', Comment = '%1 = nº de producto, %2 = lunes de la semana en que hace falta';
        SinCapacidadDiaTxt: Label 'La línea %1 no tiene capacidad el %2.', Comment = '%1 = línea, %2 = día';
        ExcesoCapacidadTxt: Label 'La línea %1 necesita el %2 %3 min, con cambios y limpiezas, y tiene %4 min.', Comment = '%1 = línea, %2 = día, %3 = minutos ocupados, %4 = minutos de capacidad';

    #region Propuesta

    /// <summary>
    /// Borra la propuesta y la vuelve a generar con lo pendiente del plan en la ventana. Si ya hay
    /// propuesta, pregunta antes. Devuelve un resumen para el usuario; vacío si no se ha confirmado.
    /// </summary>
    procedure GenerarPropuesta(): Text
    var
        PropuestaGuardada: Record "PLF Fabricacion";
        TempGrupo: Record "PLF Fabricacion" temporary;
        TempHueco: Record "PLF Hueco Linea" temporary;
        PrimerLunes: Date;
        UltimoLunes: Date;
        InicioVentana: Date;
        PrimerDia: Date;
        SemanasPrevias: Integer;
        Colocadas: Integer;
    begin
        LeerConfiguracion();
        if GuiAllowed() and not PropuestaGuardada.IsEmpty() then
            if not Confirm(SustituirPropuestaQst) then
                exit('');
        PropuestaGuardada.DeleteAll();
        if not PrimeraSemanaPendiente(PrimerLunes) then
            exit(NadaQueSecuenciarMsg);

        // La ventana cuenta desde la semana del siguiente laborable; si la primera semana con
        // pendiente es anterior, se alarga para que lo pendiente siga siendo candidato.
        InicioVentana := Calendario.LunesSemana(Calendario.SiguienteLaborable(WorkDate()));
        SemanasPrevias := (InicioVentana - PrimerLunes) div 7;
        if SemanasPrevias < 0 then
            SemanasPrevias := 0;
        UltimoLunes := PrimerLunes + (SemanasPrevias + SemanasVentana() - 1) * 7;

        CargarGrupos(PrimerLunes, UltimoLunes, TempGrupo);
        if TempGrupo.IsEmpty() then
            exit(NadaQueSecuenciarMsg);
        // La propuesta empieza mañana.
        PrimerDia := WorkDate() + 1;
        if PrimerDia < PrimerLunes then
            PrimerDia := PrimerLunes;
        ConstruirHuecos(PrimerDia, UltimoLunes + 6, TempHueco);
        Secuenciador.Secuenciar(TempGrupo, TempHueco, Configuracion);
        Colocadas := GuardarPropuesta(TempGrupo);
        exit(StrSubstNo(PropuestaGeneradaMsg, Colocadas, TempGrupo.Count() - Colocadas));
    end;

    /// <summary>
    /// Coloca en la propuesta lo pendiente del plan de una sola semana que aún no está en ella. Lo ya
    /// colocado y los pedidos de ensamblado con día ocupan su hueco; no toca otras semanas. Devuelve
    /// si ha colocado algo.
    /// </summary>
    procedure ProponerSemana(Lunes: Date): Boolean
    var
        PropuestaGuardada: Record "PLF Fabricacion";
        TempGrupo: Record "PLF Fabricacion" temporary;
        TempHueco: Record "PLF Hueco Linea" temporary;
        PrimerDia: Date;
    begin
        Lunes := Calendario.LunesSemana(Lunes);
        if (Lunes = 0D) or (Lunes + 6 <= WorkDate()) then
            exit(false);
        LeerConfiguracion();
        CargarGrupos(Lunes, Lunes, TempGrupo);

        // Ya está en la propuesta si un grupo de la misma ventana empieza en esta semana o antes.
        PropuestaGuardada.SetCurrentKey("No. Producto", Lunes);
        PropuestaGuardada.SetRange(Lunes, Lunes - (SemanasVentana() - 1) * 7, Lunes);
        if TempGrupo.FindSet() then
            repeat
                PropuestaGuardada.SetRange("No. Producto", TempGrupo."No. Producto");
                if not PropuestaGuardada.IsEmpty() then
                    TempGrupo.Delete();
            until TempGrupo.Next() = 0;
        if TempGrupo.IsEmpty() then
            exit(false);

        PrimerDia := WorkDate() + 1;
        if PrimerDia < Lunes then
            PrimerDia := Lunes;
        ConstruirHuecos(PrimerDia, Lunes + 6, TempHueco);
        Secuenciador.Secuenciar(TempGrupo, TempHueco, Configuracion);
        exit(GuardarPropuesta(TempGrupo) > 0);
    end;

    /// <summary>
    /// La primera semana, desde la actual, con algo pendiente de fabricar: propuesta mayor que lo
    /// imputado y sin cancelar.
    /// </summary>
    local procedure PrimeraSemanaPendiente(var PrimerLunes: Date): Boolean
    var
        PlanSemanal: Record "PLF Plan Semanal";
    begin
        PlanSemanal.SetCurrentKey(Lunes, "No. Producto");
        PlanSemanal.SetFilter(Lunes, '>=%1', Calendario.LunesSemana(WorkDate()));
        PlanSemanal.SetRange("Propuesta Cancelada", false);
        PlanSemanal.SetFilter(Propuesta, '>0');
        PlanSemanal.SetLoadFields(Lunes, Propuesta, Imputada);
        if PlanSemanal.FindSet() then
            repeat
                if PlanSemanal.Propuesta > PlanSemanal.Imputada then begin
                    PrimerLunes := PlanSemanal.Lunes;
                    exit(true);
                end;
            until PlanSemanal.Next() = 0;
        exit(false);
    end;

    /// <summary>
    /// Un grupo por producto con lo pendiente del plan entre las dos semanas: la suma, la semana más
    /// temprana, cuántas semanas junta, si falta para pedidos de venta y si hay déficit.
    /// </summary>
    local procedure CargarGrupos(PrimerLunes: Date; UltimoLunes: Date; var TempGrupo: Record "PLF Fabricacion" temporary)
    var
        PlanSemanal: Record "PLF Plan Semanal";
    begin
        PlanSemanal.SetRange(Lunes, PrimerLunes, UltimoLunes);
        PlanSemanal.SetRange("Propuesta Cancelada", false);
        PlanSemanal.SetFilter(Propuesta, '>0');
        PlanSemanal.SetLoadFields("No. Producto", Lunes, Propuesta, Imputada, "Existencias Inicio");
        if PlanSemanal.FindSet() then
            repeat
                if PlanSemanal.Propuesta > PlanSemanal.Imputada then begin
                    // El plan viene por producto y semana: el grupo se abre con su primera semana.
                    if TempGrupo."No. Producto" <> PlanSemanal."No. Producto" then begin
                        TempGrupo.Init();
                        TempGrupo."No. Mov." += 1;
                        TempGrupo.Tipo := TempGrupo.Tipo::Propuesta;
                        TempGrupo.Origen := TempGrupo.Origen::Planificador;
                        TempGrupo."No. Producto" := PlanSemanal."No. Producto";
                        TempGrupo.Lunes := PlanSemanal.Lunes;
                        TempGrupo.Fecha := PlanSemanal.Lunes;
                        TempGrupo."Falta Pedido Venta" := CalculoPlan.FaltaPedidosVenta(PlanSemanal."No. Producto") > 0;
                        TempGrupo.Insert();
                    end;
                    TempGrupo."Cantidad Base" += PlanSemanal.Propuesta - PlanSemanal.Imputada;
                    TempGrupo."Semanas Juntas" += 1;
                    if PlanSemanal."Existencias Inicio" < 0 then
                        TempGrupo.Deficit := true;
                    TempGrupo.Modify();
                end;
            until PlanSemanal.Next() = 0;

        if TempGrupo.FindSet() then
            repeat
                CompletarDatos(TempGrupo);
                TempGrupo.Modify();
            until TempGrupo.Next() = 0;
    end;

    /// <summary>
    /// Un hueco por línea y día con minutos entre las dos fechas. Los pedidos de ensamblado con día y
    /// las propuestas ya colocadas ocupan el suyo, en su orden.
    /// </summary>
    local procedure ConstruirHuecos(PrimerDia: Date; UltimoDia: Date; var TempHueco: Record "PLF Hueco Linea" temporary)
    var
        TempOcupada: Record "PLF Fabricacion" temporary;
        ListaLineas: List of [Code[20]];
        CodLinea: Code[20];
        DiaHueco: Date;
        Capacidad: Integer;
    begin
        Calendario.Lineas(ListaLineas);
        for DiaHueco := PrimerDia to UltimoDia do
            foreach CodLinea in ListaLineas do begin
                Capacidad := Calendario.MinutosLinea(CodLinea, DiaHueco);
                if Capacidad > 0 then begin
                    TempHueco.Init();
                    TempHueco.Linea := CodLinea;
                    TempHueco.Dia := DiaHueco;
                    TempHueco.Lunes := Calendario.LunesSemana(DiaHueco);
                    TempHueco."Capacidad Min" := Capacidad;
                    TempHueco.Insert();
                end;
            end;

        IniciarNumeracion();
        AnadirPropuestas(PrimerDia, UltimoDia, TempOcupada);
        AnadirPedidos(PrimerDia, UltimoDia, TempOcupada);
        TempOcupada.SetCurrentKey(Linea, Dia, "Orden Dia");
        if TempOcupada.FindSet() then
            repeat
                if TempHueco.Get(TempOcupada.Linea, TempOcupada.Dia) then
                    Secuenciador.Ocupar(TempHueco, TempOcupada, Configuracion);
            until TempOcupada.Next() = 0;
    end;

    /// <summary>
    /// Añade los grupos a la propuesta guardada, detrás de lo que ya tenga. Devuelve cuántos se han
    /// colocado.
    /// </summary>
    local procedure GuardarPropuesta(var TempGrupo: Record "PLF Fabricacion" temporary) Colocadas: Integer
    var
        PropuestaGuardada: Record "PLF Fabricacion";
        NoMov: Integer;
    begin
        PropuestaGuardada.SetLoadFields("No. Mov.");
        if PropuestaGuardada.FindLast() then
            NoMov := PropuestaGuardada."No. Mov.";
        TempGrupo.Reset();
        if TempGrupo.FindSet() then
            repeat
                NoMov += 1;
                PropuestaGuardada := TempGrupo;
                PropuestaGuardada."No. Mov." := NoMov;
                PropuestaGuardada.Insert();
                if TempGrupo.Estado = TempGrupo.Estado::Colocada then
                    Colocadas += 1;
            until TempGrupo.Next() = 0;
    end;

    local procedure SemanasVentana(): Integer
    begin
        if Configuracion."Semanas Ventana" < 1 then
            exit(1);
        exit(Configuracion."Semanas Ventana");
    end;

    #endregion

    #region Mover

    /// <summary>
    /// Mueve una fabricación (clave «P:nº pedido de ensamblado» o «S:nº propuesta») a una línea, día y
    /// posición (desde 0) en la celda, solo dentro de la línea de su formato; sin día, se le quita el
    /// día. El pedido de ensamblado cambia su fecha de vencimiento con la validación de BC. Devuelve
    /// los avisos del movimiento.
    /// </summary>
    procedure Mover(Clave: Text; Linea: Code[20]; Dia: Date; Posicion: Integer) Avisos: List of [Text]
    var
        CabEnsamblado: Record "Assembly Header";
        PropuestaGuardada: Record "PLF Fabricacion";
        TempMovida: Record "PLF Fabricacion" temporary;
        LineaDelFormato: Code[20];
        AvisoCapacidad: Text;
    begin
        LeerConfiguracion();
        IniciarNumeracion();
        if not BuscarFabricacion(Clave, TempMovida) then
            Error(FabricacionNoEncontradaErr, Clave);
        if Dia = 0D then begin
            QuitarDia(TempMovida);
            exit;
        end;
        LineaDelFormato := LineaFormato(TempMovida."No. Producto");
        if LineaDelFormato = '' then
            Error(SinLineaErr, TempMovida."No. Producto");
        if LineaDelFormato <> Linea then
            Error(OtraLineaErr, TempMovida."No. Producto", LineaDelFormato, Linea);

        if Dia <= WorkDate() then
            Avisos.Add(StrSubstNo(DiaPasadoTxt, Dia));
        case TempMovida.Tipo of
            TempMovida.Tipo::Pedido:
                begin
                    CabEnsamblado.Get(CabEnsamblado."Document Type"::Order, TempMovida."No. Documento");
                    if CabEnsamblado."Due Date" <> Dia then
                        CabEnsamblado.Validate("Due Date", Dia);
                    CabEnsamblado."Linea Fabricacion" := CopyStr(Linea, 1, MaxStrLen(CabEnsamblado."Linea Fabricacion"));
                    CabEnsamblado."PLF Con Dia" := true;
                    CabEnsamblado.Modify(true);
                end;
            TempMovida.Tipo::Propuesta:
                begin
                    PropuestaGuardada.Get(TempMovida."No. Mov.");
                    PropuestaGuardada.Linea := Linea;
                    PropuestaGuardada.Dia := Dia;
                    PropuestaGuardada.Fecha := Dia;
                    PropuestaGuardada.Estado := PropuestaGuardada.Estado::Colocada;
                    PropuestaGuardada.Modify();
                    if Calendario.LunesSemana(Dia) > PropuestaGuardada.Lunes then
                        Avisos.Add(StrSubstNo(TardeTxt, PropuestaGuardada."No. Producto", PropuestaGuardada.Lunes));
                end;
        end;
        OrdenarCelda(TempMovida, Linea, Dia, Posicion);
        AvisoCapacidad := ComprobarCapacidad(Linea, Dia);
        if AvisoCapacidad <> '' then
            Avisos.Add(AvisoCapacidad);
    end;

    local procedure BuscarFabricacion(Clave: Text; var TempMovida: Record "PLF Fabricacion" temporary): Boolean
    var
        CabEnsamblado: Record "Assembly Header";
        PropuestaGuardada: Record "PLF Fabricacion";
        NoMov: Integer;
    begin
        case CopyStr(Clave, 1, StrLen(PedidoTok)) of
            PedidoTok:
                begin
                    if not CabEnsamblado.Get(CabEnsamblado."Document Type"::Order, CopyStr(Clave, StrLen(PedidoTok) + 1, MaxStrLen(CabEnsamblado."No."))) then
                        exit(false);
                    AnadirPedido(CabEnsamblado, TempMovida);
                end;
            PropuestaTok:
                begin
                    if not Evaluate(NoMov, CopyStr(Clave, StrLen(PropuestaTok) + 1)) then
                        exit(false);
                    if not PropuestaGuardada.Get(NoMov) then
                        exit(false);
                    AnadirPropuesta(PropuestaGuardada, 0D, TempMovida);
                end;
            else
                exit(false);
        end;
        exit(true);
    end;

    /// <summary>
    /// Quita el día: el pedido de ensamblado conserva su fecha de vencimiento pero deja de ocupar
    /// capacidad; la propuesta vuelve a su semana sin día.
    /// </summary>
    local procedure QuitarDia(TempMovida: Record "PLF Fabricacion" temporary)
    var
        CabEnsamblado: Record "Assembly Header";
        PropuestaGuardada: Record "PLF Fabricacion";
    begin
        case TempMovida.Tipo of
            TempMovida.Tipo::Pedido:
                begin
                    CabEnsamblado.Get(CabEnsamblado."Document Type"::Order, TempMovida."No. Documento");
                    CabEnsamblado."PLF Con Dia" := false;
                    CabEnsamblado."PLF Orden Dia" := 0;
                    CabEnsamblado.Modify();
                end;
            TempMovida.Tipo::Propuesta:
                begin
                    PropuestaGuardada.Get(TempMovida."No. Mov.");
                    PropuestaGuardada.Dia := 0D;
                    PropuestaGuardada."Orden Dia" := 0;
                    PropuestaGuardada.Fecha := PropuestaGuardada.Lunes;
                    PropuestaGuardada.Estado := PropuestaGuardada.Estado::Pendiente;
                    PropuestaGuardada.Modify();
                end;
        end;
    end;

    /// <summary>
    /// Pone la fabricación movida en la posición pedida de la celda y numera de nuevo el orden de
    /// todas las de la celda, pedidos de ensamblado y propuestas juntos.
    /// </summary>
    local procedure OrdenarCelda(TempMovida: Record "PLF Fabricacion" temporary; Linea: Code[20]; Dia: Date; Posicion: Integer)
    var
        TempCelda: Record "PLF Fabricacion" temporary;
        Orden: Integer;
        MovidaPuesta: Boolean;
    begin
        CargarCelda(Linea, Dia, TempCelda);
        Orden := 0;
        if TempCelda.FindSet() then
            repeat
                if not EsLaMisma(TempCelda, TempMovida) then begin
                    if not MovidaPuesta and (Orden >= Posicion) then begin
                        Orden += 1;
                        GuardarOrden(TempMovida, Orden);
                        MovidaPuesta := true;
                    end;
                    Orden += 1;
                    GuardarOrden(TempCelda, Orden);
                end;
            until TempCelda.Next() = 0;
        if not MovidaPuesta then
            GuardarOrden(TempMovida, Orden + 1);
    end;

    local procedure EsLaMisma(TempCelda: Record "PLF Fabricacion" temporary; TempMovida: Record "PLF Fabricacion" temporary): Boolean
    begin
        if TempCelda.Tipo <> TempMovida.Tipo then
            exit(false);
        if TempCelda.Tipo = TempCelda.Tipo::Pedido then
            exit(TempCelda."No. Documento" = TempMovida."No. Documento");
        exit(TempCelda."No. Mov." = TempMovida."No. Mov.");
    end;

    local procedure GuardarOrden(TempFabricacion: Record "PLF Fabricacion" temporary; Orden: Integer)
    var
        CabEnsamblado: Record "Assembly Header";
        PropuestaGuardada: Record "PLF Fabricacion";
    begin
        case TempFabricacion.Tipo of
            TempFabricacion.Tipo::Pedido:
                begin
                    CabEnsamblado.Get(CabEnsamblado."Document Type"::Order, TempFabricacion."No. Documento");
                    if CabEnsamblado."PLF Orden Dia" <> Orden then begin
                        CabEnsamblado."PLF Orden Dia" := Orden;
                        CabEnsamblado.Modify();
                    end;
                end;
            TempFabricacion.Tipo::Propuesta:
                begin
                    PropuestaGuardada.Get(TempFabricacion."No. Mov.");
                    if PropuestaGuardada."Orden Dia" <> Orden then begin
                        PropuestaGuardada."Orden Dia" := Orden;
                        PropuestaGuardada.Modify();
                    end;
                end;
        end;
    end;

    /// <summary>
    /// Aviso si la línea no tiene capacidad ese día o si lo que tiene la celda, con los cambios de
    /// formato y las limpiezas, no cabe. Vacío si cabe.
    /// </summary>
    local procedure ComprobarCapacidad(Linea: Code[20]; Dia: Date): Text
    var
        TempHueco: Record "PLF Hueco Linea" temporary;
        TempCelda: Record "PLF Fabricacion" temporary;
        Capacidad: Integer;
    begin
        Capacidad := Calendario.MinutosLinea(Linea, Dia);
        if Capacidad <= 0 then
            exit(StrSubstNo(SinCapacidadDiaTxt, Linea, Dia));
        TempHueco.Linea := Linea;
        TempHueco.Dia := Dia;
        TempHueco."Capacidad Min" := Capacidad;
        TempHueco.Insert();
        CargarCelda(Linea, Dia, TempCelda);
        if TempCelda.FindSet() then
            repeat
                Secuenciador.Ocupar(TempHueco, TempCelda, Configuracion);
            until TempCelda.Next() = 0;
        if TempHueco."Ocupado Min" > Capacidad then
            exit(StrSubstNo(ExcesoCapacidadTxt, Linea, Dia, TempHueco."Ocupado Min", Capacidad));
        exit('');
    end;

    /// <summary>
    /// Las fabricaciones con día de una línea y día (pedidos de ensamblado y propuestas), en su orden.
    /// </summary>
    local procedure CargarCelda(Linea: Code[20]; Dia: Date; var TempCelda: Record "PLF Fabricacion" temporary)
    begin
        AnadirPropuestas(Dia, Dia, TempCelda);
        AnadirPedidos(Dia, Dia, TempCelda);
        TempCelda.SetCurrentKey(Linea, Dia, "Orden Dia");
        TempCelda.SetRange(Linea, Linea);
        TempCelda.SetRange(Dia, Dia);
    end;

    #endregion

    #region Pedidos de ensamblado

    /// <summary>
    /// Crea un pedido de ensamblado por cada propuesta con día, previa confirmación, recalcula el plan
    /// de esos productos y borra la propuesta. Devuelve un resumen para el usuario; vacío si no se ha
    /// confirmado.
    /// </summary>
    procedure CrearPedidosPropuesta(): Text
    var
        PropuestaGuardada: Record "PLF Fabricacion";
        NumPedidos: Integer;
    begin
        LeerConfiguracion();
        PropuestaGuardada.SetRange(Estado, PropuestaGuardada.Estado::Colocada);
        if PropuestaGuardada.IsEmpty() then
            Error(SinColocadasErr);
        if GuiAllowed() then
            if not Confirm(CrearPedidosQst, false, PropuestaGuardada.Count()) then
                exit('');
        PropuestaGuardada.SetCurrentKey(Linea, Dia, "Orden Dia");
        PropuestaGuardada.SetLoadFields("No. Producto", "Cantidad Base", Dia, Linea, "Orden Dia");
        if PropuestaGuardada.FindSet() then
            repeat
                CrearPedidoEnsamblado(PropuestaGuardada."No. Producto", PropuestaGuardada."Cantidad Base", PropuestaGuardada.Dia, PropuestaGuardada.Linea, PropuestaGuardada."Orden Dia");
                NumPedidos += 1;
            until PropuestaGuardada.Next() = 0;
        // Con el recálculo al cambiar un pedido de ensamblado activado, el plan ya se ha recalculado.
        if not Configuracion."Recalcular Al Cambiar" then
            RecalcularPlanPropuesta();
        PropuestaGuardada.Reset();
        PropuestaGuardada.DeleteAll();
        exit(StrSubstNo(PedidosCreadosMsg, NumPedidos));
    end;

    /// <summary>
    /// Crea un pedido de ensamblado del planificador en el almacén de la configuración, con
    /// vencimiento el día dado, su línea y orden en el día (orden 0 = al final de la celda) y el tipo
    /// de documento según la clase del producto. Sin línea no tiene día de línea (elaboración). BC
    /// calcula la fecha de inicio y crea las líneas desde la L.M. Devuelve su número.
    /// </summary>
    procedure CrearPedidoEnsamblado(NoProducto: Code[20]; CantidadBase: Decimal; Dia: Date; Linea: Code[20]; OrdenDia: Integer): Code[20]
    var
        CabEnsamblado: Record "Assembly Header";
        TempCelda: Record "PLF Fabricacion" temporary;
    begin
        LeerConfiguracion();
        Configuracion.TestField(Almacen);
        if (Linea <> '') and (OrdenDia <= 0) then begin
            IniciarNumeracion();
            CargarCelda(Linea, Dia, TempCelda);
            OrdenDia := 1;
            if TempCelda.FindLast() then
                OrdenDia := TempCelda."Orden Dia" + 1;
        end;
        CabEnsamblado.Init();
        CabEnsamblado."Document Type" := CabEnsamblado."Document Type"::Order;
        CabEnsamblado.Insert(true);
        CabEnsamblado.Validate("Item No.", NoProducto);
        CabEnsamblado.Validate("Location Code", Configuracion.Almacen);
        CabEnsamblado.Validate("Due Date", Dia);
        CabEnsamblado.Validate(Quantity, CantidadBase / CabEnsamblado."Qty. per Unit of Measure");
        if Linea <> '' then begin
            CabEnsamblado."Linea Fabricacion" := CopyStr(Linea, 1, MaxStrLen(CabEnsamblado."Linea Fabricacion"));
            CabEnsamblado."PLF Con Dia" := true;
            CabEnsamblado."PLF Orden Dia" := OrdenDia;
        end;
        CabEnsamblado."PLF Origen" := CabEnsamblado."PLF Origen"::Planificador;
        CabEnsamblado.PLFAsignarTipoDocumento();
        CabEnsamblado.Modify(true);
        exit(CabEnsamblado."No.");
    end;

    local procedure RecalcularPlanPropuesta()
    var
        PropuestaGuardada: Record "PLF Fabricacion";
        ProductoAnterior: Code[20];
    begin
        ProductoAnterior := '';
        PropuestaGuardada.SetCurrentKey("No. Producto", Lunes);
        PropuestaGuardada.SetRange(Estado, PropuestaGuardada.Estado::Colocada);
        PropuestaGuardada.SetLoadFields("No. Producto");
        if PropuestaGuardada.FindSet() then
            repeat
                if PropuestaGuardada."No. Producto" <> ProductoAnterior then begin
                    ProductoAnterior := PropuestaGuardada."No. Producto";
                    CalculoPlan.RecalcularProducto(ProductoAnterior);
                end;
            until PropuestaGuardada.Next() = 0;
    end;

    #endregion

    #region Fabricaciones

    /// <summary>
    /// Llena TempFabricacion con las fabricaciones entre las dos fechas: pedidos de ensamblado
    /// abiertos no vencidos (embotellados y elaboraciones), la propuesta (con día, o sin día en su
    /// semana) y lo pendiente del plan que la propuesta no cubre, en su semana. Lo que no tiene día
    /// lleva de fecha el lunes de su semana, y no antes de DesdeFecha. Deja el orden de consumo de
    /// cada fecha: elaboraciones, pedidos de ensamblado por su orden en el día, y después propuestas y
    /// pendiente.
    /// </summary>
    procedure CargarFabricaciones(DesdeFecha: Date; HastaFecha: Date; var TempFabricacion: Record "PLF Fabricacion" temporary)
    begin
        LeerConfiguracion();
        IniciarNumeracion();
        TempFabricacion.Reset();
        TempFabricacion.DeleteAll();
        AnadirPropuestas(DesdeFecha, HastaFecha, TempFabricacion);
        AnadirPedidos(DesdeFecha, HastaFecha, TempFabricacion);
        AnadirPendiente(DesdeFecha, HastaFecha, TempFabricacion);
        AsignarOrdenCola(TempFabricacion);
    end;

    /// <summary>
    /// La propuesta guardada entre las dos fechas: las colocadas por su día y las que no tienen día
    /// por su semana. Conservan su número.
    /// </summary>
    local procedure AnadirPropuestas(DesdeFecha: Date; HastaFecha: Date; var TempFabricacion: Record "PLF Fabricacion" temporary)
    var
        PropuestaGuardada: Record "PLF Fabricacion";
    begin
        PropuestaGuardada.SetRange(Dia, DesdeFecha, HastaFecha);
        if PropuestaGuardada.FindSet() then
            repeat
                AnadirPropuesta(PropuestaGuardada, DesdeFecha, TempFabricacion);
            until PropuestaGuardada.Next() = 0;
        PropuestaGuardada.SetRange(Dia, 0D);
        PropuestaGuardada.SetRange(Lunes, DesdeFecha - 6, HastaFecha);
        if PropuestaGuardada.FindSet() then
            repeat
                AnadirPropuesta(PropuestaGuardada, DesdeFecha, TempFabricacion);
            until PropuestaGuardada.Next() = 0;
    end;

    local procedure AnadirPropuesta(PropuestaGuardada: Record "PLF Fabricacion"; DesdeFecha: Date; var TempFabricacion: Record "PLF Fabricacion" temporary)
    begin
        TempFabricacion := PropuestaGuardada;
        TempFabricacion.Tipo := TempFabricacion.Tipo::Propuesta;
        TempFabricacion.Origen := TempFabricacion.Origen::Planificador;
        TempFabricacion.Fecha := TempFabricacion.Dia;
        if TempFabricacion.Fecha = 0D then
            TempFabricacion.Fecha := FechaSinDia(TempFabricacion.Lunes, DesdeFecha);
        CompletarDatos(TempFabricacion);
        TempFabricacion.Insert();
    end;

    /// <summary>
    /// Los pedidos de ensamblado abiertos no vencidos del almacén que vencen entre las dos fechas.
    /// </summary>
    local procedure AnadirPedidos(DesdeFecha: Date; HastaFecha: Date; var TempFabricacion: Record "PLF Fabricacion" temporary)
    var
        CabEnsamblado: Record "Assembly Header";
    begin
        CabEnsamblado.PLFFiltrarAbiertas(Configuracion.Almacen, DesdeFecha, HastaFecha);
        CabEnsamblado.SetLoadFields("No.", "Item No.", "Due Date", "Remaining Quantity (Base)", "Linea Fabricacion", "PLF Con Dia", "PLF Orden Dia", "PLF Origen");
        if CabEnsamblado.FindSet() then
            repeat
                AnadirPedido(CabEnsamblado, TempFabricacion);
            until CabEnsamblado.Next() = 0;
    end;

    local procedure AnadirPedido(CabEnsamblado: Record "Assembly Header"; var TempFabricacion: Record "PLF Fabricacion" temporary)
    begin
        UltimoNoMov += 1;
        TempFabricacion.Init();
        TempFabricacion."No. Mov." := UltimoNoMov;
        TempFabricacion.Tipo := TempFabricacion.Tipo::Pedido;
        TempFabricacion.Origen := CabEnsamblado."PLF Origen";
        TempFabricacion."No. Documento" := CabEnsamblado."No.";
        TempFabricacion."No. Producto" := CabEnsamblado."Item No.";
        TempFabricacion."Cantidad Base" := CabEnsamblado."Remaining Quantity (Base)";
        TempFabricacion.Lunes := Calendario.LunesSemana(CabEnsamblado."Due Date");
        TempFabricacion.Fecha := CabEnsamblado."Due Date";
        TempFabricacion.Linea := CabEnsamblado."Linea Fabricacion";
        TempFabricacion."Semanas Juntas" := 1;
        if CabEnsamblado."PLF Con Dia" then begin
            TempFabricacion.Dia := CabEnsamblado."Due Date";
            TempFabricacion."Orden Dia" := CabEnsamblado."PLF Orden Dia";
            TempFabricacion.Estado := TempFabricacion.Estado::Colocada;
        end;
        CompletarDatos(TempFabricacion);
        // Las elaboraciones toman material antes que los embotellados del mismo día.
        if not TempFabricacion."Es Elaboracion" then
            TempFabricacion."Orden Cola" := CabEnsamblado."PLF Orden Dia" + 1;
        TempFabricacion.Insert();
    end;

    /// <summary>
    /// Lo pendiente del plan (propuesta − imputada, sin cancelar) que no cubre la propuesta guardada:
    /// lo propuesto de cada producto cubre sus semanas desde la actual, en orden. Se añaden las
    /// semanas que tocan las dos fechas.
    /// </summary>
    local procedure AnadirPendiente(DesdeFecha: Date; HastaFecha: Date; var TempFabricacion: Record "PLF Fabricacion" temporary)
    var
        PlanSemanal: Record "PLF Plan Semanal";
        PropuestaGuardada: Record "PLF Fabricacion";
        ProductoAnterior: Code[20];
        Cubierto: Decimal;
        Pendiente: Decimal;
    begin
        ProductoAnterior := '';
        PropuestaGuardada.SetCurrentKey("No. Producto", Lunes);
        PlanSemanal.SetRange(Lunes, Calendario.LunesSemana(WorkDate()), HastaFecha);
        PlanSemanal.SetRange("Propuesta Cancelada", false);
        PlanSemanal.SetFilter(Propuesta, '>0');
        PlanSemanal.SetLoadFields("No. Producto", Lunes, Propuesta, Imputada, "Existencias Inicio");
        if PlanSemanal.FindSet() then
            repeat
                if PlanSemanal."No. Producto" <> ProductoAnterior then begin
                    ProductoAnterior := PlanSemanal."No. Producto";
                    PropuestaGuardada.SetRange("No. Producto", ProductoAnterior);
                    PropuestaGuardada.CalcSums("Cantidad Base");
                    Cubierto := PropuestaGuardada."Cantidad Base";
                end;
                Pendiente := PlanSemanal.Propuesta - PlanSemanal.Imputada;
                if Cubierto >= Pendiente then begin
                    Cubierto -= Pendiente;
                    Pendiente := 0;
                end else begin
                    Pendiente -= Cubierto;
                    Cubierto := 0;
                end;
                if (Pendiente > 0) and (PlanSemanal.Lunes + 6 >= DesdeFecha) then begin
                    UltimoNoMov += 1;
                    TempFabricacion.Init();
                    TempFabricacion."No. Mov." := UltimoNoMov;
                    TempFabricacion.Tipo := TempFabricacion.Tipo::Pendiente;
                    TempFabricacion.Origen := TempFabricacion.Origen::Planificador;
                    TempFabricacion."No. Producto" := PlanSemanal."No. Producto";
                    TempFabricacion."Cantidad Base" := Pendiente;
                    TempFabricacion.Lunes := PlanSemanal.Lunes;
                    TempFabricacion.Fecha := FechaSinDia(PlanSemanal.Lunes, DesdeFecha);
                    TempFabricacion."Semanas Juntas" := 1;
                    TempFabricacion.Deficit := PlanSemanal."Existencias Inicio" < 0;
                    CompletarDatos(TempFabricacion);
                    TempFabricacion.Insert();
                end;
            until PlanSemanal.Next() = 0;
    end;

    /// <summary>
    /// Orden de consumo de las propuestas y lo pendiente: detrás de los pedidos de ensamblado de su
    /// misma fecha, por su orden en el día.
    /// </summary>
    local procedure AsignarOrdenCola(var TempFabricacion: Record "PLF Fabricacion" temporary)
    var
        TempPedido: Record "PLF Fabricacion" temporary;
        OrdenPedidos: Integer;
    begin
        TempPedido.Copy(TempFabricacion, true);
        TempPedido.Reset();
        TempPedido.SetCurrentKey(Fecha, "Orden Cola", "No. Documento");
        TempPedido.SetRange(Tipo, TempPedido.Tipo::Pedido);
        TempFabricacion.SetFilter(Tipo, '<>%1', TempFabricacion.Tipo::Pedido);
        if TempFabricacion.FindSet() then
            repeat
                TempPedido.SetRange(Fecha, TempFabricacion.Fecha);
                OrdenPedidos := 0;
                if TempPedido.FindLast() then
                    OrdenPedidos := TempPedido."Orden Cola";
                TempFabricacion."Orden Cola" := OrdenPedidos + 1 + TempFabricacion."Orden Dia";
                TempFabricacion.Modify();
            until TempFabricacion.Next() = 0;
        TempFabricacion.Reset();
    end;

    local procedure FechaSinDia(Lunes: Date; DesdeFecha: Date): Date
    begin
        if Lunes < DesdeFecha then
            exit(DesdeFecha);
        exit(Lunes);
    end;

    #endregion

    #region Datos del producto

    /// <summary>
    /// Formato, granel, si es elaboración, línea del formato (si no trae línea) y minutos de la
    /// fabricación según su producto y cantidad.
    /// </summary>
    local procedure CompletarDatos(var TempFabricacion: Record "PLF Fabricacion" temporary)
    begin
        LeerProducto(TempFabricacion."No. Producto");
        TempFabricacion."Cod. Formato" := TempDatosProducto."Cod. Formato";
        TempFabricacion.Granel := TempDatosProducto.Granel;
        TempFabricacion."Es Elaboracion" := TempDatosProducto."Es Elaboracion";
        if TempFabricacion.Linea = '' then
            TempFabricacion.Linea := TempDatosProducto.Linea;
        TempFabricacion.Minutos := Secuenciador.CalcularMinutos(TempFabricacion."Cantidad Base", TempFormato."Botellas Hora", Configuracion);
    end;

    local procedure LineaFormato(NoProducto: Code[20]): Code[20]
    begin
        LeerProducto(NoProducto);
        exit(TempDatosProducto.Linea);
    end;

    /// <summary>
    /// Deja TempDatosProducto en los datos del producto y TempFormato en su formato. Se leen una vez
    /// por producto y formato.
    /// </summary>
    local procedure LeerProducto(NoProducto: Code[20])
    var
        Producto: Record Item;
        Formato: Record "PLF Formato";
    begin
        TempDatosProducto.SetCurrentKey("No. Producto", Lunes);
        TempDatosProducto.SetRange("No. Producto", NoProducto);
        if not TempDatosProducto.FindFirst() then begin
            TempDatosProducto.SetRange("No. Producto");
            TempDatosProducto.Init();
            TempDatosProducto."No. Mov." := TempDatosProducto.Count() + 1;
            TempDatosProducto."No. Producto" := NoProducto;
            Producto.SetLoadFields("No.", "PLF Cod. Formato", "Clase de articulo");
            if Producto.Get(NoProducto) then begin
                TempDatosProducto."Cod. Formato" := Producto."PLF Cod. Formato";
                TempDatosProducto."Es Elaboracion" := Producto.PLFEsGranel();
                if not TempDatosProducto."Es Elaboracion" then
                    TempDatosProducto.Granel := Producto.PLFGranel();
            end;
            TempDatosProducto.Insert();
        end;

        if not TempFormato.Get(TempDatosProducto."Cod. Formato") then begin
            TempFormato.Init();
            if (TempDatosProducto."Cod. Formato" <> '') and Formato.Get(TempDatosProducto."Cod. Formato") then
                TempFormato := Formato;
            TempFormato.Codigo := TempDatosProducto."Cod. Formato";
            TempFormato.Insert();
        end;
        if TempDatosProducto.Linea <> TempFormato.Linea then begin
            TempDatosProducto.Linea := TempFormato.Linea;
            TempDatosProducto.Modify();
        end;
    end;

    #endregion

    /// <summary>
    /// Las fabricaciones que no son propuesta se numeran detrás de la última propuesta guardada, para
    /// que las propuestas conserven su número en la lista.
    /// </summary>
    local procedure IniciarNumeracion()
    var
        PropuestaGuardada: Record "PLF Fabricacion";
    begin
        UltimoNoMov := 0;
        PropuestaGuardada.SetLoadFields("No. Mov.");
        if PropuestaGuardada.FindLast() then
            UltimoNoMov := PropuestaGuardada."No. Mov.";
    end;

    local procedure LeerConfiguracion()
    begin
        if ConfiguracionLeida then
            exit;
        Configuracion.LeerConfiguracion();
        ConfiguracionLeida := true;
    end;
}
