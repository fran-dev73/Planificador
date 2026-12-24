namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Item;

/// <summary>
/// Pestaña Graneles: por granel y día, necesidad, elaboraciones abiertas, qué elaborar y cuándo empezar. Acciones: crear elaboraciones, abrir y detalle.
/// Guarda en memoria el cálculo de material de la última semana construida para las acciones.
/// </summary>
codeunit 53008 "PLF Vista Graneles"
{
    var
        TempNecesidad: Record "PLF Necesidad Material" temporary;
        TempConsumo: Record "PLF Consumo Material" temporary;
        VistaComun: Codeunit "PLF Vista Comun";
        LunesVista: Date;
        CrearTodasLbl: Label 'Crear elaboraciones de la semana';
        CrearElegidaLbl: Label 'Crear la elaboración elegida';
        AbrirLbl: Label 'Ver elaboraciones';
        DetalleLbl: Label 'Quién lo consume';
        ActualizarLbl: Label 'Actualizar';
        AccionDesconocidaErr: Label 'La acción %1 no existe en graneles.', Comment = '%1 = identificador de la acción';
        SinCalculoErr: Label 'No hay cálculo de graneles. Pulse en la semana para volver a cargarla.';
        ClaveErr: Label 'Elija con un clic la celda de un granel y un día.';
        NadaQueElaborarMsg: Label 'No hay nada que elaborar.';
        SinElaboracionesMsg: Label 'No hay elaboraciones abiertas de %1 el %2.', Comment = '%1 = granel, %2 = día';

    /// <summary>
    /// JSON de la vista para la semana de la fecha: por granel y día, necesidad, elaboración abierta,
    /// lo que hay que elaborar, cuándo empezar, saldo y estado, y lo que sobra.
    /// </summary>
    procedure Construir(Fecha: Date) Datos: JsonObject
    var
        Calendario: Codeunit "PLF Calendario";
        Dias: JsonArray;
        DiaJson: JsonObject;
        Dia: Date;
    begin
        LunesVista := Calendario.LunesSemana(Fecha);
        Datos := VistaComun.SobreSemana(Enum::"PLF Vista"::Graneles, Fecha);
        CalcularMaterial();

        for Dia := LunesVista to LunesVista + 6 do begin
            Clear(DiaJson);
            DiaJson.Add('fecha', VistaComun.TextoFecha(Dia));
            DiaJson.Add('etiqueta', Format(Dia, 0, '<Weekday Text,3> <Day,2>/<Month,2>'));
            DiaJson.Add('laborable', Calendario.EsLaborable(Dia));
            Dias.Add(DiaJson);
        end;
        Datos.Add('dias', Dias);
        Datos.Add('graneles', GranelesJson());

        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::CrearElaboraciones, CrearTodasLbl, false);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::CrearElaboraciones, CrearElegidaLbl, true);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::Actualizar, ActualizarLbl, false);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::Abrir, AbrirLbl, true);
        VistaComun.AnadirAccion(Datos, Enum::"PLF Accion Vista"::Detalle, DetalleLbl, true);
    end;

    /// <summary>
    /// Ejecuta una acción de la vista sobre la clave elegida «granel|fecha» (vacía si no hace falta).
    /// Devuelve el mensaje para la pantalla; vacío si no hay nada que decir.
    /// </summary>
    procedure Accion(AccionVista: Enum "PLF Accion Vista"; Clave: Text): Text
    var
        NoGranel: Code[20];
        Fecha: Date;
    begin
        if LunesVista = 0D then
            Error(SinCalculoErr);
        if Clave <> '' then
            LeerClave(Clave, NoGranel, Fecha);
        case AccionVista of
            AccionVista::CrearElaboraciones:
                exit(CrearElaboraciones(NoGranel, Fecha));
            AccionVista::Abrir:
                exit(AbrirElaboraciones(NoGranel, Fecha));
            AccionVista::Detalle:
                Detalle(NoGranel, Fecha);
            AccionVista::Actualizar:
                exit('');
            else
                Error(AccionDesconocidaErr, AccionVista);
        end;
        exit('');
    end;

    /// <summary>
    /// Material desde hoy hasta el domingo de la semana más el margen para ver lo que hay que empezar
    /// esta semana aunque haga falta después: el saldo de cada granel se arrastra desde hoy.
    /// </summary>
    local procedure CalcularMaterial()
    var
        TempFabricacion: Record "PLF Fabricacion" temporary;
        GestionSecuenciacion: Codeunit "PLF Gestion Secuenciacion";
        CalculoMaterial: Codeunit "PLF Calculo Material";
        UltimoDia: Date;
    begin
        TempNecesidad.Reset();
        TempNecesidad.DeleteAll();
        TempConsumo.Reset();
        TempConsumo.DeleteAll();
        if LunesVista + 6 < WorkDate() then
            exit;
        UltimoDia := CalculoMaterial.UltimoDiaConMargen(LunesVista + 6);
        GestionSecuenciacion.CargarFabricaciones(WorkDate(), UltimoDia, TempFabricacion);
        CalculoMaterial.Calcular(WorkDate(), UltimoDia, TempFabricacion, TempNecesidad, TempConsumo);
    end;

    /// <summary>
    /// Un objeto por granel con movimiento en la semana o con una elaboración que hay que empezar
    /// esta semana para un día posterior («empezarAntes»), en orden de granel.
    /// </summary>
    local procedure GranelesJson() Graneles: JsonArray
    var
        TempGranel: Record "PLF Necesidad Material" temporary;
    begin
        FiltrarSemana();
        AnadirGraneles(TempGranel);
        FiltrarEmpezarSemana();
        TempNecesidad.SetFilter(Fecha, '>%1', LunesVista + 6);
        AnadirGraneles(TempGranel);
        if TempGranel.FindSet() then
            repeat
                Graneles.Add(GranelJson(TempGranel."No. Producto"));
            until TempGranel.Next() = 0;
        TempNecesidad.Reset();
    end;

    local procedure AnadirGraneles(var TempGranel: Record "PLF Necesidad Material" temporary)
    begin
        if TempNecesidad.FindSet() then
            repeat
                TempGranel."No. Producto" := TempNecesidad."No. Producto";
                if TempGranel.Insert() then;
            until TempNecesidad.Next() = 0;
    end;

    local procedure GranelJson(NoGranel: Code[20]) Granel: JsonObject
    var
        Producto: Record Item;
        DiasGranel: JsonArray;
        EmpezarAntes: JsonArray;
        Lote: JsonObject;
        Sobrante: Decimal;
    begin
        Producto.SetLoadFields(Description, "Base Unit of Measure");
        Producto.Get(NoGranel);
        Granel.Add('producto', Producto."No.");
        Granel.Add('descripcion', Producto.Description);
        Granel.Add('unidad', Producto."Base Unit of Measure");
        Granel.Add('stock', Producto.PLFStockMaterial());
        FiltrarSemana();
        TempNecesidad.SetRange("No. Producto", NoGranel);
        if TempNecesidad.FindSet() then
            repeat
                DiasGranel.Add(DiaGranelJson());
            until TempNecesidad.Next() = 0;
        Granel.Add('dias', DiasGranel);

        FiltrarEmpezarSemana();
        TempNecesidad.SetRange("No. Producto", NoGranel);
        TempNecesidad.SetFilter(Fecha, '>%1', LunesVista + 6);
        if TempNecesidad.FindSet() then
            repeat
                Clear(Lote);
                Lote.Add('fecha', VistaComun.TextoFecha(TempNecesidad.Fecha));
                Lote.Add('aElaborar', TempNecesidad."A Elaborar");
                Lote.Add('inicio', VistaComun.TextoFecha(TempNecesidad."Fecha Inicio"));
                EmpezarAntes.Add(Lote);
            until TempNecesidad.Next() = 0;
        Granel.Add('empezarAntes', EmpezarAntes);

        // Lo que sobra de las elaboraciones abiertas va en el último día calculado del granel.
        TempNecesidad.Reset();
        TempNecesidad.SetRange("No. Producto", NoGranel);
        TempNecesidad.SetFilter(Sobrante, '>0');
        if TempNecesidad.FindSet() then
            repeat
                Sobrante += TempNecesidad.Sobrante;
            until TempNecesidad.Next() = 0;
        Granel.Add('sobrante', Sobrante);
    end;

    local procedure DiaGranelJson() DiaJson: JsonObject
    begin
        DiaJson.Add('fecha', VistaComun.TextoFecha(TempNecesidad.Fecha));
        DiaJson.Add('necesidad', TempNecesidad."Necesidad Bruta");
        DiaJson.Add('elaboracionAbierta', TempNecesidad.Produccion);
        DiaJson.Add('aElaborar', TempNecesidad."A Elaborar");
        DiaJson.Add('inicio', VistaComun.TextoFecha(TempNecesidad."Fecha Inicio"));
        DiaJson.Add('saldo', TempNecesidad.Saldo);
        DiaJson.Add('estado', VistaComun.Identificador(EstadoDia()));
    end;

    /// <summary>
    /// Estado del granel en el día: falta (lo cubre una elaboración abierta que termina más tarde, o
    /// el saldo queda negativo), hay que elaborar (o ya se va tarde porque el inicio es anterior a
    /// hoy) o está cubierto.
    /// </summary>
    local procedure EstadoDia(): Enum "PLF Estado Granel"
    begin
        if TempNecesidad."Adelantado Orden" > 0 then
            exit(Enum::"PLF Estado Granel"::Falta);
        if (TempNecesidad."A Elaborar" > 0) or (TempNecesidad.Fabricar > 0) then begin
            if (TempNecesidad."Fecha Inicio" <> 0D) and (TempNecesidad."Fecha Inicio" < WorkDate()) then
                exit(Enum::"PLF Estado Granel"::Tarde);
            exit(Enum::"PLF Estado Granel"::Elaborar);
        end;
        if TempNecesidad.Saldo < 0 then
            exit(Enum::"PLF Estado Granel"::Falta);
        exit(Enum::"PLF Estado Granel"::Hay);
    end;

    local procedure FiltrarSemana()
    begin
        TempNecesidad.Reset();
        TempNecesidad.SetRange("Es Granel", true);
        TempNecesidad.SetRange(Fecha, LunesVista, LunesVista + 6);
    end;

    /// <summary>
    /// Filtra las elaboraciones propuestas que hay que empezar hasta el domingo de la semana y hacen
    /// falta desde el lunes (también las de la semana siguiente que empiezan en esta).
    /// </summary>
    local procedure FiltrarEmpezarSemana()
    begin
        TempNecesidad.Reset();
        TempNecesidad.SetRange("Es Granel", true);
        TempNecesidad.SetFilter(Fecha, '>=%1', LunesVista);
        TempNecesidad.SetFilter("A Elaborar", '>0');
        TempNecesidad.SetRange("Fecha Inicio", 0D, LunesVista + 6);
    end;

    /// <summary>
    /// Crea las elaboraciones que hay que empezar esta semana o, con granel y día, solo la de esa
    /// celda.
    /// </summary>
    local procedure CrearElaboraciones(NoGranel: Code[20]; Fecha: Date): Text
    var
        TempElegida: Record "PLF Necesidad Material" temporary;
        CalculoMaterial: Codeunit "PLF Calculo Material";
    begin
        FiltrarEmpezarSemana();
        if NoGranel <> '' then begin
            TempNecesidad.SetRange("No. Producto", NoGranel);
            TempNecesidad.SetRange(Fecha, Fecha);
        end;
        if TempNecesidad.FindSet() then
            repeat
                TempElegida := TempNecesidad;
                TempElegida.Insert();
            until TempNecesidad.Next() = 0;
        TempNecesidad.Reset();
        if TempElegida.IsEmpty() then
            exit(NadaQueElaborarMsg);
        exit(CalculoMaterial.CrearElaboraciones(TempElegida));
    end;

    /// <summary>
    /// Abre los pedidos de ensamblado abiertos del granel que vencen ese día.
    /// </summary>
    local procedure AbrirElaboraciones(NoGranel: Code[20]; Fecha: Date): Text
    var
        Configuracion: Record "PLF Configuracion";
        CabEnsamblado: Record "Assembly Header";
    begin
        if NoGranel = '' then
            Error(ClaveErr);
        Configuracion.LeerConfiguracion();
        CabEnsamblado.SetRange("Document Type", CabEnsamblado."Document Type"::Order);
        CabEnsamblado.SetRange("Item No.", NoGranel);
        CabEnsamblado.SetRange("Location Code", Configuracion.Almacen);
        CabEnsamblado.SetRange("Due Date", Fecha);
        if CabEnsamblado.IsEmpty() then
            exit(StrSubstNo(SinElaboracionesMsg, NoGranel, Fecha));
        Page.Run(Page::"Assembly Orders", CabEnsamblado);
        exit('');
    end;

    /// <summary>
    /// Qué fabricaciones consumen el granel ese día y con qué se cubre cada una.
    /// </summary>
    local procedure Detalle(NoGranel: Code[20]; Fecha: Date)
    var
        DetalleMaterialPagina: Page "PLF Detalle Material";
    begin
        if NoGranel = '' then
            Error(ClaveErr);
        TempConsumo.Reset();
        TempConsumo.SetCurrentKey("No. Componente", Fecha);
        TempConsumo.SetRange("No. Componente", NoGranel);
        TempConsumo.SetRange(Fecha, Fecha);
        DetalleMaterialPagina.Cargar(TempConsumo);
        DetalleMaterialPagina.RunModal();
        TempConsumo.Reset();
    end;

    local procedure LeerClave(Clave: Text; var NoGranel: Code[20]; var Fecha: Date)
    var
        Partes: List of [Text];
    begin
        Partes := Clave.Split('|');
        if Partes.Count() <> 2 then
            Error(ClaveErr);
        NoGranel := CopyStr(Partes.Get(1), 1, MaxStrLen(NoGranel));
        Fecha := VistaComun.LeerFecha(Partes.Get(2));
        if (NoGranel = '') or (Fecha = 0D) then
            Error(ClaveErr);
    end;
}
