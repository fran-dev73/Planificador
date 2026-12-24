namespace AntonioNadal.PlanificadorFabrica;

using Microsoft.Foundation.Calendar;
using Microsoft.Foundation.Company;
using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Item.Catalog;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Setup;
using Microsoft.Purchases.Vendor;
using System.IO;
using System.Utilities;

/// <summary>
/// Carga inicial desde los ficheros de la extensión anterior, tal cual:
/// - Excel de paquetes de configuración: PLN-FORMATOS (formatos y atributo de envase de botellas y
///   cajas; con ellos se calcula una vez el formato de los productos propios que no tienen),
///   PLN-BAJOPEDIDO (acción bajo pedido) y PLN-STOCKFIJO (directiva, punto y cantidad de pedido).
///   Cada hoja se reconoce por su paquete (A1) y su tabla (C1); sus columnas, por la cabecera de la
///   fila 3.
/// - JSON de «Descargar configuración base» (ConfiguracionPlanificador.json): configuración MPS y de
///   previsión, formatos y semanas de temporada, por número de tabla y de campo.
/// - JSON de «Exportar configuración inicial» de este planificador, con el mismo formato: todo lo
///   que es configuración o ajuste del planificador y todo lo de BC que leen sus cálculos.
/// Un error no deja nada importado.
/// </summary>
codeunit 53012 "PLF Configuracion Inicial"
{
    var
        LectorExcel: Codeunit "PLF Lector Excel";
        CodigosFormato: List of [Code[20]];
        BotellasFormato: List of [Code[20]];
        CajasFormato: List of [Code[20]];
        AtributoComponente: Dictionary of [Code[20], Code[20]];
        HayFormatos: Boolean;
        HayAtributos: Boolean;
        FormatosNuevos: Integer;
        FormatosActualizados: Integer;
        LineasNuevas: Integer;
        Resumen: TextBuilder;
        FilaCabecera: Integer;
        SeleccionarFicheroLbl: Label 'Seleccione una configuración exportada (.json), la configuración base de la extensión anterior (ConfiguracionPlanificador.json) o un Excel de configuración (PLN-FORMATOS, PLN-BAJOPEDIDO o PLN-STOCKFIJO)';
        FiltroFicherosTok: Label 'Configuración o Excel (*.json;*.xlsx)|*.json;*.xlsx', Locked = true;
        TablasTok: Label 'tablas', Locked = true;
        IdTok: Label 'id', Locked = true;
        RegistrosTok: Label 'registros', Locked = true;
        JsonNoValidoErr: Label 'El fichero no es una configuración del planificador (le falta «tablas»). No se ha importado nada.';
        SinTablasErr: Label 'El fichero no trae ninguna tabla de configuración conocida. No se ha importado nada.';
        ExportarLbl: Label 'Exportar configuración inicial';
        FiltroJsonTok: Label 'Configuración (*.json)|*.json', Locked = true;
        NombreExportacionTok: Label 'ConfiguracionPlanificadorFabrica.json', Locked = true;
        TablaMsg: Label '%1: %2 nuevos, %3 actualizados, %4 sin cambios y %5 que no existen (no se crean).', Comment = '%1 = nombre de la tabla, %2 = registros nuevos, %3 = actualizados, %4 = sin cambios, %5 = desconocidos';
        ConfiguracionMsg: Label 'Configuración del planificador: %1 valores cargados.', Comment = '%1 = número de campos';
        SemanasMsg: Label 'Semanas de temporada: %1 cargadas.', Comment = '%1 = número de semanas';
        PaqueteFormatosTok: Label 'PLN-FORMATOS', Locked = true;
        PaqueteBajoPedidoTok: Label 'PLN-BAJOPEDIDO', Locked = true;
        PaqueteStockFijoTok: Label 'PLN-STOCKFIJO', Locked = true;
        TablaProductoTok: Label '27', Locked = true;
        TablaFormatoTok: Label '52001', Locked = true;
        ColNoTok: Label 'Nº', Locked = true;
        ColCodigoTok: Label 'Código', Locked = true;
        ColDescripcionTok: Label 'Descripción', Locked = true;
        ColAtributoBotellaTok: Label 'Atributo botella', Locked = true;
        ColAtributoCajaTok: Label 'Atributo caja', Locked = true;
        ColSegAltaTok: Label 'Semanas seguridad T. alta', Locked = true;
        ColCobAltaTok: Label 'Semanas cobertura T. alta', Locked = true;
        ColSegBajaTok: Label 'Semanas seguridad T. baja', Locked = true;
        ColCobBajaTok: Label 'Semanas cobertura T. baja', Locked = true;
        ColFabricacionesTok: Label 'Fabricaciones anuales', Locked = true;
        ColLimiteTok: Label 'Límite previsión bajo pedido', Locked = true;
        ColLineaTok: Label 'Línea', Locked = true;
        ColBotellasHoraTok: Label 'Botellas por hora', Locked = true;
        ColAtributoEnvaseTok: Label 'Atributo envase', Locked = true;
        ColAccionTok: Label 'Acción bajo pedido', Locked = true;
        ColDirectivaTok: Label 'Directiva reaprov.', Locked = true;
        ColPuntoTok: Label 'Punto pedido', Locked = true;
        ColCantidadTok: Label 'Cantidad pedido', Locked = true;
        AccionForzadaTok: Label 'forzar bajo pedido', Locked = true;
        AccionExcluidaTok: Label 'excluir de bajo pedido', Locked = true;
        AccionAutomaticaTok: Label 'automático', Locked = true;
        DirectivaCantFijaTok: Label 'cant. fija pedido', Locked = true;
        SinHojasErr: Label 'El fichero no tiene ninguna hoja de los paquetes PLN-FORMATOS, PLN-BAJOPEDIDO o PLN-STOCKFIJO. No se ha importado nada.';
        AccionInvalidaErr: Label 'Hoja «%1», fila %2: la acción bajo pedido «%3» no se conoce. No se ha importado nada.', Comment = '%1 = hoja, %2 = fila, %3 = texto de la celda';
        DirectivaInvalidaErr: Label 'Hoja «%1», fila %2: la directiva de reaprovisionamiento «%3» no se conoce. No se ha importado nada.', Comment = '%1 = hoja, %2 = fila, %3 = texto de la celda';
        FormatosMsg: Label 'Formatos: %1 nuevos y %2 actualizados. Líneas de embotellado: %3 nuevas.', Comment = '%1 = formatos nuevos, %2 = formatos actualizados, %3 = líneas creadas';
        FormatoProductoMsg: Label 'Formato de los productos propios sin formato: %1 asignados, %2 sin pareja botella-caja que case y %3 dudosos (casan con varios formatos; asígnelos a mano).', Comment = '%1 = asignados, %2 = sin formato, %3 = dudosos';
        FaltanAtributosMsg: Label 'El formato de los productos no se ha calculado: hacen falta en el mismo fichero las hojas de formatos y de atributo de envase de los productos.';
        BajoPedidoMsg: Label 'Bajo pedido: %1 productos actualizados, %2 ya estaban igual y %3 no existen.', Comment = '%1 = actualizados, %2 = sin cambios, %3 = desconocidos';
        StockFijoMsg: Label 'Stock fijo: %1 productos actualizados y %2 no existen.', Comment = '%1 = actualizados, %2 = desconocidos';

    /// <summary>
    /// Pide un Excel de configuración o la configuración base, lo importa y enseña el resumen.
    /// </summary>
    procedure Importar()
    begin
        if not LectorExcel.PedirFichero(SeleccionarFicheroLbl, FiltroFicherosTok) then
            exit;
        if LectorExcel.EsExcel() then
            ImportarExcel()
        else
            ImportarConfiguracionBase();
        Message(Resumen.ToText());
    end;

    /// <summary>
    /// Importa todas las hojas reconocidas del Excel y, si trae formatos y atributos de envase,
    /// calcula el formato de los productos.
    /// </summary>
    local procedure ImportarExcel()
    var
        TempExcel: Record "Excel Buffer" temporary;
        NombreHoja: Text;
        Reconocidas: Integer;
    begin
        FilaCabecera := 3;
        foreach NombreHoja in LectorExcel.Hojas() do
            if LectorExcel.LeerHoja(TempExcel, NombreHoja) then
                if ImportarHoja(TempExcel, NombreHoja) then
                    Reconocidas += 1;
        if Reconocidas = 0 then
            Error(SinHojasErr);
        if HayFormatos or HayAtributos then
            if HayFormatos and HayAtributos then
                AsignarFormatosProductos()
            else
                Resumen.AppendLine(FaltanAtributosMsg);
    end;

    /// <summary>
    /// Importa la hoja según su paquete y su tabla. Falso si no es de ningún paquete conocido.
    /// </summary>
    local procedure ImportarHoja(var TempExcel: Record "Excel Buffer" temporary; NombreHoja: Text): Boolean
    var
        Paquete: Text;
        Tabla: Text;
    begin
        Paquete := LectorExcel.ValorCelda(TempExcel, 1, 1).ToUpper();
        Tabla := LectorExcel.ValorCelda(TempExcel, 1, 3);
        case true of
            (Paquete = PaqueteFormatosTok) and (Tabla = TablaFormatoTok):
                ImportarFormatos(TempExcel, NombreHoja);
            (Paquete = PaqueteFormatosTok) and (Tabla = TablaProductoTok):
                LeerAtributosEnvase(TempExcel, NombreHoja);
            (Paquete = PaqueteBajoPedidoTok) and (Tabla = TablaProductoTok):
                ImportarBajoPedido(TempExcel, NombreHoja);
            (Paquete = PaqueteStockFijoTok) and (Tabla = TablaProductoTok):
                ImportarStockFijo(TempExcel, NombreHoja);
            else
                exit(false);
        end;
        exit(true);
    end;

    /// <summary>
    /// Formatos de la hoja 52001 con su línea, velocidad, semanas, fabricaciones, límite y pareja de
    /// atributos de botella y caja.
    /// </summary>
    local procedure ImportarFormatos(var TempExcel: Record "Excel Buffer" temporary; NombreHoja: Text)
    var
        Formato: Record "PLF Formato";
        Codigo: Code[20];
        ColCodigo: Integer;
        ColDescripcion: Integer;
        ColBotella: Integer;
        ColCaja: Integer;
        ColSegAlta: Integer;
        ColCobAlta: Integer;
        ColSegBaja: Integer;
        ColCobBaja: Integer;
        ColFabricaciones: Integer;
        ColLimite: Integer;
        ColLinea: Integer;
        ColBotellasHora: Integer;
        Fila: Integer;
    begin
        ColCodigo := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColCodigoTok);
        ColDescripcion := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColDescripcionTok);
        ColBotella := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColAtributoBotellaTok);
        ColCaja := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColAtributoCajaTok);
        ColSegAlta := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColSegAltaTok);
        ColCobAlta := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColCobAltaTok);
        ColSegBaja := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColSegBajaTok);
        ColCobBaja := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColCobBajaTok);
        ColFabricaciones := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColFabricacionesTok);
        ColLimite := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColLimiteTok);
        ColLinea := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColLineaTok);
        ColBotellasHora := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColBotellasHoraTok);

        for Fila := FilaCabecera + 1 to LectorExcel.UltimaFila(TempExcel) do begin
            Codigo := CopyStr(LectorExcel.ValorCelda(TempExcel, Fila, ColCodigo), 1, MaxStrLen(Codigo));
            if Codigo <> '' then begin
                Formato.Init();
                Formato.Codigo := Codigo;
                Formato.Descripcion := CopyStr(LectorExcel.ValorCelda(TempExcel, Fila, ColDescripcion), 1, MaxStrLen(Formato.Descripcion));
                Formato.Linea := CopyStr(LectorExcel.ValorCelda(TempExcel, Fila, ColLinea), 1, MaxStrLen(Formato.Linea));
                Formato."Botellas Hora" := LectorExcel.ValorDecimal(TempExcel, NombreHoja, Fila, ColBotellasHora);
                Formato."Sem. Seguridad Alta" := LectorExcel.ValorDecimal(TempExcel, NombreHoja, Fila, ColSegAlta);
                Formato."Sem. Cobertura Alta" := LectorExcel.ValorDecimal(TempExcel, NombreHoja, Fila, ColCobAlta);
                Formato."Sem. Seguridad Baja" := LectorExcel.ValorDecimal(TempExcel, NombreHoja, Fila, ColSegBaja);
                Formato."Sem. Cobertura Baja" := LectorExcel.ValorDecimal(TempExcel, NombreHoja, Fila, ColCobBaja);
                Formato."Fabricaciones Anuales" := Round(LectorExcel.ValorDecimal(TempExcel, NombreHoja, Fila, ColFabricaciones), 1);
                Formato."Limite Bajo Pedido" := LectorExcel.ValorDecimal(TempExcel, NombreHoja, Fila, ColLimite);
                GuardarFormato(Formato,
                    CopyStr(LectorExcel.ValorCelda(TempExcel, Fila, ColBotella), 1, 20),
                    CopyStr(LectorExcel.ValorCelda(TempExcel, Fila, ColCaja), 1, 20));
            end;
        end;
        AnadirResumenFormatos();
    end;

    /// <summary>
    /// Crea o actualiza el formato con los valores que trae, da de alta su línea si no existe y
    /// guarda en memoria su pareja de atributos de botella y caja para calcular el formato de los
    /// productos. Los formatos sin atributo de botella no casan con ningún producto.
    /// </summary>
    local procedure GuardarFormato(FormatoLeido: Record "PLF Formato"; AtributoBotella: Code[20]; AtributoCaja: Code[20])
    var
        Formato: Record "PLF Formato";
        Linea: Record "PLF Linea";
    begin
        if FormatoLeido.Linea <> '' then
            if not Linea.Get(FormatoLeido.Linea) then begin
                Linea.Init();
                Linea.Codigo := FormatoLeido.Linea;
                Linea.Insert(true);
                LineasNuevas += 1;
            end;
        if Formato.Get(FormatoLeido.Codigo) then begin
            Formato.TransferFields(FormatoLeido, false);
            Formato.Modify(true);
            FormatosActualizados += 1;
        end else begin
            Formato := FormatoLeido;
            Formato.Insert(true);
            FormatosNuevos += 1;
        end;
        if AtributoBotella <> '' then begin
            CodigosFormato.Add(Formato.Codigo);
            BotellasFormato.Add(AtributoBotella);
            CajasFormato.Add(AtributoCaja);
        end;
        HayFormatos := true;
    end;

    local procedure AnadirResumenFormatos()
    begin
        Resumen.AppendLine(StrSubstNo(FormatosMsg, FormatosNuevos, FormatosActualizados, LineasNuevas));
    end;

    /// <summary>
    /// Guarda en memoria el atributo de envase de cada botella y caja (0 o vacío: sin atributo).
    /// Solo sirve para calcular el formato de los productos; no se guarda en BC.
    /// </summary>
    local procedure LeerAtributosEnvase(var TempExcel: Record "Excel Buffer" temporary; NombreHoja: Text)
    var
        NoComponente: Code[20];
        Atributo: Code[20];
        ColNo: Integer;
        ColAtributo: Integer;
        Fila: Integer;
    begin
        ColNo := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColNoTok);
        ColAtributo := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColAtributoEnvaseTok);
        for Fila := FilaCabecera + 1 to LectorExcel.UltimaFila(TempExcel) do begin
            NoComponente := CopyStr(LectorExcel.ValorCelda(TempExcel, Fila, ColNo), 1, MaxStrLen(NoComponente));
            Atributo := CopyStr(LectorExcel.ValorCelda(TempExcel, Fila, ColAtributo), 1, MaxStrLen(Atributo));
            if (NoComponente <> '') and not (Atributo in ['', '0']) then
                AtributoComponente.Set(NoComponente, Atributo);
        end;
        HayAtributos := true;
    end;

    /// <summary>
    /// Pone formato a los productos propios que no tienen, por la pareja botella-caja de su L.M. de
    /// ensamblado. El Excel no dice qué componente es botella y cuál caja, así que un formato casa si
    /// un componente tiene su atributo de botella y otro distinto el de caja (sin caja: si la L.M. solo
    /// tiene un componente con atributo). Con un solo formato que case se asigna; con varios, no.
    /// </summary>
    local procedure AsignarFormatosProductos()
    var
        Producto: Record Item;
        ProductoModificar: Record Item;
        Atributos: List of [Code[20]];
        Coincidencias: Integer;
        FormatoElegido: Code[20];
        Indice: Integer;
        Asignados: Integer;
        SinFormato: Integer;
        Dudosos: Integer;
    begin
        Producto.SetRange("Clase de articulo", Producto."Clase de articulo"::"Prod. Propio");
        Producto.SetRange("PLF Cod. Formato", '');
        Producto.SetLoadFields("No.");
        if Producto.FindSet() then
            repeat
                Atributos := AtributosLM(Producto."No.");
                Coincidencias := 0;
                for Indice := 1 to CodigosFormato.Count() do
                    if CasaFormato(Atributos, BotellasFormato.Get(Indice), CajasFormato.Get(Indice)) then begin
                        Coincidencias += 1;
                        FormatoElegido := CodigosFormato.Get(Indice);
                    end;
                case Coincidencias of
                    0:
                        SinFormato += 1;
                    1:
                        begin
                            ProductoModificar.Get(Producto."No.");
                            ProductoModificar."PLF Cod. Formato" := FormatoElegido;
                            ProductoModificar.Modify(true);
                            Asignados += 1;
                        end;
                    else
                        Dudosos += 1;
                end;
            until Producto.Next() = 0;
        Resumen.AppendLine(StrSubstNo(FormatoProductoMsg, Asignados, SinFormato, Dudosos));
    end;

    /// <summary>
    /// Atributos de envase de los componentes de la L.M. de ensamblado del producto, uno por componente.
    /// </summary>
    local procedure AtributosLM(NoProducto: Code[20]) Atributos: List of [Code[20]]
    var
        ComponenteLM: Record "BOM Component";
        Atributo: Code[20];
    begin
        ComponenteLM.SetRange("Parent Item No.", NoProducto);
        ComponenteLM.SetRange(Type, ComponenteLM.Type::Item);
        ComponenteLM.SetLoadFields("No.");
        if ComponenteLM.FindSet() then
            repeat
                if AtributoComponente.Get(ComponenteLM."No.", Atributo) then
                    Atributos.Add(Atributo);
            until ComponenteLM.Next() = 0;
    end;

    local procedure CasaFormato(Atributos: List of [Code[20]]; AtributoBotella: Code[20]; AtributoCaja: Code[20]): Boolean
    var
        PosicionBotella: Integer;
        Resto: List of [Code[20]];
    begin
        PosicionBotella := Atributos.IndexOf(AtributoBotella);
        if PosicionBotella = 0 then
            exit(false);
        if AtributoCaja = '' then
            exit(Atributos.Count() = 1);
        Resto.AddRange(Atributos);
        Resto.RemoveAt(PosicionBotella);
        exit(Resto.Contains(AtributoCaja));
    end;

    /// <summary>
    /// Acción bajo pedido de cada producto: «Forzar bajo pedido», «Excluir de bajo pedido» o
    /// «Automático» (también vale el texto de este planificador).
    /// </summary>
    local procedure ImportarBajoPedido(var TempExcel: Record "Excel Buffer" temporary; NombreHoja: Text)
    var
        Producto: Record Item;
        NoProducto: Code[20];
        Accion: Enum "PLF Accion Bajo Pedido";
        ColNo: Integer;
        ColAccion: Integer;
        Fila: Integer;
        Actualizados: Integer;
        SinCambios: Integer;
        Desconocidos: Integer;
    begin
        ColNo := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColNoTok);
        ColAccion := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColAccionTok);
        Producto.SetLoadFields("No.", "PLF Accion Bajo Pedido");
        for Fila := FilaCabecera + 1 to LectorExcel.UltimaFila(TempExcel) do begin
            NoProducto := CopyStr(LectorExcel.ValorCelda(TempExcel, Fila, ColNo), 1, MaxStrLen(NoProducto));
            if NoProducto <> '' then begin
                Accion := LeerAccion(LectorExcel.ValorCelda(TempExcel, Fila, ColAccion), NombreHoja, Fila);
                case true of
                    not Producto.Get(NoProducto):
                        Desconocidos += 1;
                    Producto."PLF Accion Bajo Pedido" = Accion:
                        SinCambios += 1;
                    else begin
                        Producto."PLF Accion Bajo Pedido" := Accion;
                        Producto.Modify(true);
                        Actualizados += 1;
                    end;
                end;
            end;
        end;
        Resumen.AppendLine(StrSubstNo(BajoPedidoMsg, Actualizados, SinCambios, Desconocidos));
    end;

    local procedure LeerAccion(Texto: Text; NombreHoja: Text; Fila: Integer) Accion: Enum "PLF Accion Bajo Pedido"
    begin
        case Texto.ToLower() of
            AccionForzadaTok:
                exit(Accion::Forzada);
            AccionExcluidaTok:
                exit(Accion::Excluida);
            AccionAutomaticaTok, '':
                exit(Accion::Automatica);
        end;
        if not Evaluate(Accion, Texto) then
            Error(AccionInvalidaErr, NombreHoja, Fila, Texto);
    end;

    /// <summary>
    /// Directiva de reaprovisionamiento, punto de pedido y cantidad de pedido de cada producto, con la
    /// validación de BC.
    /// </summary>
    local procedure ImportarStockFijo(var TempExcel: Record "Excel Buffer" temporary; NombreHoja: Text)
    var
        Producto: Record Item;
        NoProducto: Code[20];
        Directiva: Enum "Reordering Policy";
        Texto: Text;
        ColNo: Integer;
        ColDirectiva: Integer;
        ColPunto: Integer;
        ColCantidad: Integer;
        Fila: Integer;
        Actualizados: Integer;
        Desconocidos: Integer;
    begin
        ColNo := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColNoTok);
        ColDirectiva := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColDirectivaTok);
        ColPunto := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColPuntoTok);
        ColCantidad := LectorExcel.BuscarColumna(TempExcel, NombreHoja, FilaCabecera, ColCantidadTok);
        for Fila := FilaCabecera + 1 to LectorExcel.UltimaFila(TempExcel) do begin
            NoProducto := CopyStr(LectorExcel.ValorCelda(TempExcel, Fila, ColNo), 1, MaxStrLen(NoProducto));
            if NoProducto <> '' then begin
                Texto := LectorExcel.ValorCelda(TempExcel, Fila, ColDirectiva);
                // El texto del Excel está en español; con BC en otro idioma no lo reconoce Evaluate.
                if Texto.ToLower() = DirectivaCantFijaTok then
                    Directiva := Directiva::"Fixed Reorder Qty."
                else
                    if not Evaluate(Directiva, Texto) then
                        Error(DirectivaInvalidaErr, NombreHoja, Fila, Texto);
                if Producto.Get(NoProducto) then begin
                    Producto.Validate("Reordering Policy", Directiva);
                    Producto.Validate("Reorder Point", LectorExcel.ValorDecimal(TempExcel, NombreHoja, Fila, ColPunto));
                    Producto.Validate("Reorder Quantity", LectorExcel.ValorDecimal(TempExcel, NombreHoja, Fila, ColCantidad));
                    Producto.Modify(true);
                    Actualizados += 1;
                end else
                    Desconocidos += 1;
            end;
        end;
        Resumen.AppendLine(StrSubstNo(StockFijoMsg, Actualizados, Desconocidos));
    end;

    #region Configuración base (JSON)

    /// <summary>
    /// Lee el JSON de «Descargar configuración base» de la extensión anterior: por tabla, sus
    /// registros con el valor de cada campo por número de campo (formato XML).
    /// </summary>
    local procedure ImportarConfiguracionBase()
    var
        Raiz: JsonObject;
        Token: JsonToken;
        TablaToken: JsonToken;
        Tabla: JsonObject;
        Registros: JsonArray;
        TablaId: Integer;
        Reconocidas: Integer;
    begin
        if not Raiz.ReadFrom(LectorExcel.TextoFichero()) then
            Error(JsonNoValidoErr);
        if not Raiz.Get(TablasTok, Token) then
            Error(JsonNoValidoErr);
        foreach TablaToken in Token.AsArray() do begin
            Tabla := TablaToken.AsObject();
            Tabla.Get(RegistrosTok, Token);
            Registros := Token.AsArray();
            Tabla.Get(IdTok, Token);
            TablaId := Token.AsValue().AsInteger();
            case TablaId of
                52000:
                    ConfiguracionMPS(Registros);
                52006:
                    ConfiguracionPrevision(Registros);
                52001:
                    FormatosBase(Registros);
                52002:
                    SemanasTemporada(Registros);
                else
                    if TablasConfiguracion().Contains(TablaId) then
                        ImportarTabla(TablaId, Registros)
                    else
                        Reconocidas -= 1;
            end;
            Reconocidas += 1;
        end;
        if Reconocidas = 0 then
            Error(SinTablasErr);
    end;

    /// <summary>
    /// PLN Config. MPS: almacén, horizonte, semanas por defecto, minutos de línea de cada día y
    /// ajustes de la secuenciación.
    /// </summary>
    local procedure ConfiguracionMPS(Registros: JsonArray)
    var
        Configuracion: Record "PLF Configuracion";
        Registro: JsonObject;
        Cargados: Integer;
    begin
        if not PrimerRegistro(Registros, Registro) then
            exit;
        Configuracion.LeerConfiguracion();
        Cargados += Asignar(Configuracion, Configuracion.FieldNo(Almacen), Registro, 70);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Semanas Horizonte"), Registro, 11);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Sem. Seguridad Alta"), Registro, 20);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Sem. Cobertura Alta"), Registro, 21);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Sem. Seguridad Baja"), Registro, 22);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Sem. Cobertura Baja"), Registro, 23);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Semanas Ventana"), Registro, 31);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("% Capacidad Util"), Registro, 32);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Min. Lunes"), Registro, 50);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Min. Martes"), Registro, 51);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Min. Miercoles"), Registro, 52);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Min. Jueves"), Registro, 53);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Min. Viernes"), Registro, 54);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Min. Sabado"), Registro, 55);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Min. Domingo"), Registro, 56);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Permitir Partir Bloque"), Registro, 33);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Min. Cambio Formato"), Registro, 34);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Min. Limpieza"), Registro, 35);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Min. Minimos Fabricacion"), Registro, 36);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Penalizacion Partir"), Registro, 38);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Min. Por Punto"), Registro, 39);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Penalizacion No Urgente"), Registro, 47);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Peso Falta Pedido"), Registro, 40);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Peso Deficit"), Registro, 41);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Peso Agrupar Granel"), Registro, 42);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Peso Equilibrio"), Registro, 43);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Peso Lote Grande"), Registro, 44);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Peso Desplazar Semana"), Registro, 45);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Peso Agregar Producto"), Registro, 46);
        Configuracion.Modify(true);
        Resumen.AppendLine(StrSubstNo(ConfiguracionMsg, Cargados));
    end;

    /// <summary>
    /// PLN Config. Prevision: cliente distribuidora, años de historia (a semanas), tendencia, perfil
    /// del grupo y semanas de Pascua.
    /// </summary>
    local procedure ConfiguracionPrevision(Registros: JsonArray)
    var
        Configuracion: Record "PLF Configuracion";
        Registro: JsonObject;
        Anios: Integer;
        Cargados: Integer;
    begin
        if not PrimerRegistro(Registros, Registro) then
            exit;
        Configuracion.LeerConfiguracion();
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Cliente DT"), Registro, 13);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Amortiguacion Tendencia"), Registro, 20);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Crecimiento Minimo"), Registro, 21);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Crecimiento Maximo"), Registro, 22);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Peso Perfil Grupo"), Registro, 29);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Semanas Antes Pascua"), Registro, 31);
        Cargados += Asignar(Configuracion, Configuracion.FieldNo("Semanas Despues Pascua"), Registro, 32);
        if Evaluate(Anios, ValorCampo(Registro, 14), 9) and (Anios > 0) then begin
            Configuracion.Validate("Semanas Historia", Anios * 52);
            Cargados += 1;
        end;
        Configuracion.Modify(true);
        Resumen.AppendLine(StrSubstNo(ConfiguracionMsg, Cargados));
    end;

    /// <summary>
    /// PLN Formato: los mismos datos que la hoja de formatos del Excel PLN-FORMATOS.
    /// </summary>
    local procedure FormatosBase(Registros: JsonArray)
    var
        Formato: Record "PLF Formato";
        Token: JsonToken;
        Registro: JsonObject;
    begin
        foreach Token in Registros do begin
            Registro := Token.AsObject();
            Formato.Init();
            Formato.Codigo := CopyStr(ValorCampo(Registro, 1), 1, MaxStrLen(Formato.Codigo));
            if Formato.Codigo <> '' then begin
                Formato.Descripcion := CopyStr(ValorCampo(Registro, 2), 1, MaxStrLen(Formato.Descripcion));
                Formato."Sem. Seguridad Alta" := DecimalCampo(Registro, 10);
                Formato."Sem. Cobertura Alta" := DecimalCampo(Registro, 11);
                Formato."Sem. Seguridad Baja" := DecimalCampo(Registro, 12);
                Formato."Sem. Cobertura Baja" := DecimalCampo(Registro, 13);
                Formato."Fabricaciones Anuales" := Round(DecimalCampo(Registro, 20), 1);
                Formato."Limite Bajo Pedido" := DecimalCampo(Registro, 21);
                Formato.Linea := CopyStr(ValorCampo(Registro, 30), 1, MaxStrLen(Formato.Linea));
                Formato."Botellas Hora" := DecimalCampo(Registro, 31);
                GuardarFormato(Formato, CopyStr(ValorCampo(Registro, 3), 1, 20), CopyStr(ValorCampo(Registro, 4), 1, 20));
            end;
        end;
        AnadirResumenFormatos();
    end;

    /// <summary>
    /// PLN Semana Temporada: temporada alta o baja de cada semana del año.
    /// </summary>
    local procedure SemanasTemporada(Registros: JsonArray)
    var
        SemanaTemporada: Record "PLF Semana Temporada";
        Token: JsonToken;
        Registro: JsonObject;
        Semana: Integer;
        Temporada: Enum "PLF Temporada";
        Cargadas: Integer;
    begin
        foreach Token in Registros do begin
            Registro := Token.AsObject();
            if Evaluate(Semana, ValorCampo(Registro, 1), 9) then begin
                if not Evaluate(Temporada, ValorCampo(Registro, 2), 9) then
                    Evaluate(Temporada, ValorCampo(Registro, 2));
                if SemanaTemporada.Get(Semana) then begin
                    SemanaTemporada.Temporada := Temporada;
                    SemanaTemporada.Modify(true);
                end else begin
                    SemanaTemporada.Init();
                    SemanaTemporada.Semana := Semana;
                    SemanaTemporada.Temporada := Temporada;
                    SemanaTemporada.Insert(true);
                end;
                Cargadas += 1;
            end;
        end;
        Resumen.AppendLine(StrSubstNo(SemanasMsg, Cargadas));
    end;

    local procedure PrimerRegistro(Registros: JsonArray; var Registro: JsonObject): Boolean
    var
        Token: JsonToken;
    begin
        if not Registros.Get(0, Token) then
            exit(false);
        Registro := Token.AsObject();
        exit(true);
    end;

    /// <summary>
    /// Valida en el campo de la configuración el valor del campo antiguo, si viene. Devuelve 1 si lo
    /// ha cargado y 0 si no venía.
    /// </summary>
    local procedure Asignar(var Configuracion: Record "PLF Configuracion"; CampoNuevo: Integer; Registro: JsonObject; CampoAntiguo: Integer): Integer
    var
        RecRef: RecordRef;
        CampoRef: FieldRef;
        Valor: Text;
        Numero: Decimal;
    begin
        Valor := ValorCampo(Registro, CampoAntiguo);
        if Valor = '' then
            exit(0);
        RecRef.GetTable(Configuracion);
        CampoRef := RecRef.Field(CampoNuevo);
        // Los minutos eran decimales y ahora son enteros: se redondean.
        if (CampoRef.Type() = FieldType::Integer) and Evaluate(Numero, Valor, 9) then
            Valor := Format(Round(Numero, 1), 0, 9);
        Evaluate(CampoRef, Valor, 9);
        CampoRef.Validate();
        RecRef.SetTable(Configuracion);
        exit(1);
    end;

    local procedure ValorCampo(Registro: JsonObject; Campo: Integer): Text
    var
        Token: JsonToken;
    begin
        if Registro.Get(Format(Campo), Token) then
            exit(Token.AsValue().AsText());
        exit('');
    end;

    local procedure DecimalCampo(Registro: JsonObject; Campo: Integer) Numero: Decimal
    begin
        if not Evaluate(Numero, ValorCampo(Registro, Campo), 9) then
            Numero := 0;
    end;

    #endregion

    #region Configuración inicial de este planificador (JSON)

    /// <summary>
    /// Descarga en un JSON que «Importar configuración inicial» vuelve a cargar todo lo que es
    /// configuración o ajuste del planificador y todo lo de BC que leen sus cálculos (ver
    /// TablasConfiguracion y CamposTabla).
    /// </summary>
    procedure Exportar()
    var
        Fichero: Codeunit "Temp Blob";
        Raiz: JsonObject;
        Tablas: JsonArray;
        TablaId: Integer;
        Salida: OutStream;
        Entrada: InStream;
        NombreFichero: Text;
    begin
        foreach TablaId in TablasConfiguracion() do
            Tablas.Add(TablaJson(TablaId));
        Raiz.Add(TablasTok, Tablas);
        Fichero.CreateOutStream(Salida, TextEncoding::UTF8);
        Raiz.WriteTo(Salida);
        Fichero.CreateInStream(Entrada, TextEncoding::UTF8);
        NombreFichero := NombreExportacionTok;
        DownloadFromStream(Entrada, ExportarLbl, '', FiltroJsonTok, NombreFichero);
    end;

    /// <summary>
    /// Tablas de la configuración inicial, en el orden en que se importan: lo que otra tabla valida
    /// va antes (calendarios antes que almacén, empresa y proveedores; líneas antes que formatos;
    /// proveedores y formatos antes que productos).
    /// </summary>
    local procedure TablasConfiguracion() Tablas: List of [Integer]
    begin
        // Calendario laboral
        Tablas.Add(Database::"Base Calendar");
        Tablas.Add(Database::"Base Calendar Change");
        Tablas.Add(Database::"Customized Calendar Change");
        Tablas.Add(Database::"Company Information");
        Tablas.Add(Database::Location);
        // Plazos
        Tablas.Add(Database::"Inventory Setup");
        Tablas.Add(Database::Vendor);
        // Planificador
        Tablas.Add(Database::"PLF Configuracion");
        Tablas.Add(Database::"PLF Linea");
        Tablas.Add(Database::"PLF Formato");
        Tablas.Add(Database::"PLF Semana Temporada");
        Tablas.Add(Database::"PLF Ajuste Prevision");
        // Parámetros de los productos
        Tablas.Add(Database::Item);
        Tablas.Add(Database::"Stockkeeping Unit");
        Tablas.Add(Database::"Item Vendor");
        Tablas.Add(Database::"Item Reference");
    end;

    local procedure TablaJson(TablaId: Integer) Tabla: JsonObject
    var
        RecRef: RecordRef;
        Campos: List of [Integer];
        Campo: Integer;
        Registros: JsonArray;
    begin
        RecRef.Open(TablaId);
        FiltrarExportacion(RecRef);
        Campos := CamposTabla(RecRef);
        foreach Campo in Campos do
            RecRef.AddLoadFields(Campo);
        if RecRef.FindSet() then
            repeat
                Registros.Add(RegistroJson(RecRef, Campos));
            until RecRef.Next() = 0;
        Tabla.Add(IdTok, TablaId);
        Tabla.Add(RegistrosTok, Registros);
    end;

    /// <summary>
    /// Qué registros de BC van: el almacén de la configuración y sus fichas de almacén, y las
    /// referencias de producto del cliente distribuidora. Del resto, todos.
    /// </summary>
    local procedure FiltrarExportacion(var RecRef: RecordRef)
    var
        ConfiguracionPlanificador: Record "PLF Configuracion";
        Almacen: Record Location;
        FichaAlmacen: Record "Stockkeeping Unit";
        ReferenciaDT: Record "Item Reference";
    begin
        ConfiguracionPlanificador.LeerConfiguracion();
        case RecRef.Number() of
            Database::Location:
                begin
                    Almacen.SetRange(Code, ConfiguracionPlanificador.Almacen);
                    RecRef.SetView(Almacen.GetView());
                end;
            Database::"Stockkeeping Unit":
                begin
                    FichaAlmacen.SetRange("Location Code", ConfiguracionPlanificador.Almacen);
                    RecRef.SetView(FichaAlmacen.GetView());
                end;
            Database::"Item Reference":
                begin
                    ReferenciaDT.SetRange("Reference Type", ReferenciaDT."Reference Type"::Customer);
                    ReferenciaDT.SetRange("Reference Type No.", ConfiguracionPlanificador."Cliente DT");
                    RecRef.SetView(ReferenciaDT.GetView());
                end;
        end;
    end;

    local procedure RegistroJson(var RecRef: RecordRef; Campos: List of [Integer]) Registro: JsonObject
    var
        Campo: Integer;
    begin
        foreach Campo in Campos do
            Registro.Add(Format(Campo), Format(RecRef.Field(Campo).Value(), 0, 9));
    end;

    /// <summary>
    /// Campos de cada tabla, los mismos al exportar y al importar. Tablas del planificador y
    /// calendarios: todos los normales, menos el estado (últimos cálculos, fecha de importación) y el
    /// nº automático de los ajustes. Tablas de BC: la clave y lo que leen los cálculos, en el orden en
    /// que se validan.
    /// </summary>
    local procedure CamposTabla(var RecRef: RecordRef) Campos: List of [Integer]
    var
        Configuracion: Record "PLF Configuracion";
        AjustePrevision: Record "PLF Ajuste Prevision";
        ReferenciaProducto: Record "Item Reference";
        Producto: Record Item;
        FichaAlmacen: Record "Stockkeeping Unit";
        ProveedorProducto: Record "Item Vendor";
        Proveedor: Record Vendor;
        Almacen: Record Location;
        InformacionEmpresa: Record "Company Information";
        ConfInventario: Record "Inventory Setup";
    begin
        case RecRef.Number() of
            Database::Item:
                Campos.AddRange(Producto.FieldNo("No."), Producto.FieldNo("Clase de articulo"), Producto.FieldNo("Estado Producto"),
                    Producto.FieldNo("Tipo Familia"), Producto.FieldNo(Blocked), Producto.FieldNo("Replenishment System"),
                    Producto.FieldNo("Vendor No."), Producto.FieldNo("Reordering Policy"), Producto.FieldNo("Reorder Point"),
                    Producto.FieldNo("Reorder Quantity"), Producto.FieldNo("Maximum Inventory"), Producto.FieldNo("Safety Stock Quantity"), Producto.FieldNo("Minimum Order Quantity"),
                    Producto.FieldNo("Order Multiple"), Producto.FieldNo("Lead Time Calculation"), Producto.FieldNo("Safety Lead Time"),
                    Producto.FieldNo("PLF Cod. Formato"), Producto.FieldNo("PLF Accion Bajo Pedido"), Producto.FieldNo("PLF Excluir Plan"));
            Database::"Stockkeeping Unit":
                Campos.AddRange(FichaAlmacen.FieldNo("Location Code"), FichaAlmacen.FieldNo("Item No."), FichaAlmacen.FieldNo("Variant Code"),
                    FichaAlmacen.FieldNo("Replenishment System"), FichaAlmacen.FieldNo("Vendor No."), FichaAlmacen.FieldNo("Reordering Policy"),
                    FichaAlmacen.FieldNo("Reorder Point"), FichaAlmacen.FieldNo("Reorder Quantity"), FichaAlmacen.FieldNo("Maximum Inventory"), FichaAlmacen.FieldNo("Safety Stock Quantity"),
                    FichaAlmacen.FieldNo("Minimum Order Quantity"), FichaAlmacen.FieldNo("Order Multiple"),
                    FichaAlmacen.FieldNo("Lead Time Calculation"), FichaAlmacen.FieldNo("Safety Lead Time"));
            Database::"Item Vendor":
                Campos.AddRange(ProveedorProducto.FieldNo("Vendor No."), ProveedorProducto.FieldNo("Item No."),
                    ProveedorProducto.FieldNo("Variant Code"), ProveedorProducto.FieldNo("Lead Time Calculation"));
            Database::"Item Reference":
                Campos.AddRange(ReferenciaProducto.FieldNo("Item No."), ReferenciaProducto.FieldNo("Variant Code"),
                    ReferenciaProducto.FieldNo("Unit of Measure"), ReferenciaProducto.FieldNo("Reference Type"),
                    ReferenciaProducto.FieldNo("Reference Type No."), ReferenciaProducto.FieldNo("Reference No."),
                    ReferenciaProducto.FieldNo(Description), ReferenciaProducto.FieldNo("Starting Date"), ReferenciaProducto.FieldNo("Ending Date"));
            Database::Vendor:
                Campos.AddRange(Proveedor.FieldNo("No."), Proveedor.FieldNo("Lead Time Calculation"), Proveedor.FieldNo("Base Calendar Code"));
            Database::Location:
                Campos.AddRange(Almacen.FieldNo(Code), Almacen.FieldNo("Base Calendar Code"),
                    Almacen.FieldNo("Inbound Whse. Handling Time"), Almacen.FieldNo("Outbound Whse. Handling Time"));
            Database::"Company Information":
                Campos.AddRange(InformacionEmpresa.FieldNo("Primary Key"), InformacionEmpresa.FieldNo("Base Calendar Code"));
            Database::"Inventory Setup":
                Campos.AddRange(ConfInventario.FieldNo("Primary Key"), ConfInventario.FieldNo("Default Safety Lead Time"),
                    ConfInventario.FieldNo("Inbound Whse. Handling Time"), ConfInventario.FieldNo("Outbound Whse. Handling Time"));
            else begin
                Campos := CamposNormales(RecRef);
                case RecRef.Number() of
                    Database::"PLF Configuracion":
                        begin
                            Campos.Remove(Configuracion.FieldNo("Prevision Calculada El"));
                            Campos.Remove(Configuracion.FieldNo("Plan Calculado El"));
                            Campos.Remove(Configuracion.FieldNo("Plan Desactualizado"));
                        end;
                    Database::"PLF Ajuste Prevision":
                        Campos.Remove(AjustePrevision.FieldNo("No. Mov."));
                end;
            end;
        end;
    end;

    local procedure CamposNormales(var RecRef: RecordRef) Campos: List of [Integer]
    var
        CampoRef: FieldRef;
        Indice: Integer;
    begin
        for Indice := 1 to RecRef.FieldCount() do begin
            CampoRef := RecRef.FieldIndex(Indice);
            if (CampoRef.Class() = FieldClass::Normal) and CampoRef.Active() and (CampoRef.Number() < 2000000000) then
                Campos.Add(CampoRef.Number());
        end;
    end;

    /// <summary>
    /// Crea o actualiza los registros de una tabla exportada, buscándolos por sus campos clave; solo
    /// se escriben los que cambian. Productos, proveedores, almacén y configuraciones de BC solo se
    /// actualizan; las fichas de almacén y los proveedores de un producto que no existe se saltan.
    /// Los campos de BC se validan; las tablas del planificador se copian tal cual.
    /// </summary>
    local procedure ImportarTabla(TablaId: Integer; Registros: JsonArray)
    var
        RecRef: RecordRef;
        Token: JsonToken;
        Registro: JsonObject;
        Campos: List of [Integer];
        Clave: List of [Integer];
        Campo: Integer;
        SoloActualizar: Boolean;
        Validar: Boolean;
        Existe: Boolean;
        Cambiado: Boolean;
        Nuevos: Integer;
        Actualizados: Integer;
        SinCambios: Integer;
        Desconocidos: Integer;
    begin
        RecRef.Open(TablaId);
        Campos := CamposTabla(RecRef);
        Clave := CamposClave(RecRef);
        SoloActualizar := TablaId in [Database::Item, Database::Vendor, Database::Location, Database::"Company Information",
                                      Database::"Inventory Setup"];
        Validar := not (TablaId in [53000 .. 53999]);
        foreach Token in Registros do begin
            Registro := Token.AsObject();
            Existe := BuscarRegistro(RecRef, Registro, Clave);
            if not Existe and (SoloActualizar or not ExisteProducto(TablaId, Registro)) then
                Desconocidos += 1
            else begin
                Cambiado := false;
                foreach Campo in Campos do
                    if not Clave.Contains(Campo) and Registro.Contains(Format(Campo)) then
                        if AsignarCampo(RecRef, Campo, ValorCampo(Registro, Campo), Validar) then
                            Cambiado := true;
                case true of
                    not Existe:
                        begin
                            RecRef.Insert(true);
                            Nuevos += 1;
                        end;
                    Cambiado:
                        begin
                            RecRef.Modify(true);
                            Actualizados += 1;
                        end;
                    else
                        SinCambios += 1;
                end;
            end;
        end;
        Resumen.AppendLine(StrSubstNo(TablaMsg, RecRef.Caption(), Nuevos, Actualizados, SinCambios, Desconocidos));
    end;

    /// <summary>
    /// Busca el registro por sus campos clave. Si no está, deja el registro nuevo con la clave puesta.
    /// </summary>
    local procedure BuscarRegistro(var RecRef: RecordRef; Registro: JsonObject; Clave: List of [Integer]): Boolean
    var
        Campo: Integer;
    begin
        RecRef.Reset();
        RecRef.Init();
        foreach Campo in Clave do begin
            AsignarCampo(RecRef, Campo, ValorCampo(Registro, Campo), false);
            RecRef.Field(Campo).SetRange(RecRef.Field(Campo).Value());
        end;
        if RecRef.FindFirst() then
            exit(true);
        RecRef.Init();
        foreach Campo in Clave do
            AsignarCampo(RecRef, Campo, ValorCampo(Registro, Campo), false);
        exit(false);
    end;

    /// <summary>
    /// Las fichas de almacén, los proveedores y las referencias de un producto solo se crean si el
    /// producto existe.
    /// </summary>
    local procedure ExisteProducto(TablaId: Integer; Registro: JsonObject): Boolean
    var
        Producto: Record Item;
        FichaAlmacen: Record "Stockkeeping Unit";
        ProveedorProducto: Record "Item Vendor";
        ReferenciaProducto: Record "Item Reference";
    begin
        case TablaId of
            Database::"Stockkeeping Unit":
                Producto.SetRange("No.", ValorCampo(Registro, FichaAlmacen.FieldNo("Item No.")));
            Database::"Item Vendor":
                Producto.SetRange("No.", ValorCampo(Registro, ProveedorProducto.FieldNo("Item No.")));
            Database::"Item Reference":
                Producto.SetRange("No.", ValorCampo(Registro, ReferenciaProducto.FieldNo("Item No.")));
            else
                exit(true);
        end;
        exit(not Producto.IsEmpty());
    end;

    /// <summary>
    /// Campos que identifican un registro entre empresas: la clave primaria o, en los ajustes de
    /// previsión (su nº es automático y no coincide), a qué se aplican, cuándo y a qué venta.
    /// </summary>
    local procedure CamposClave(var RecRef: RecordRef) Clave: List of [Integer]
    var
        AjustePrevision: Record "PLF Ajuste Prevision";
        ClaveRef: KeyRef;
        Indice: Integer;
    begin
        if RecRef.Number() = Database::"PLF Ajuste Prevision" then begin
            Clave.AddRange(AjustePrevision.FieldNo(Eje), AjustePrevision.FieldNo(Codigo), AjustePrevision.FieldNo("Desde Fecha"),
                AjustePrevision.FieldNo("Hasta Fecha"), AjustePrevision.FieldNo("Aplica Propia"), AjustePrevision.FieldNo("Aplica DT"));
            exit;
        end;
        ClaveRef := RecRef.KeyIndex(1);
        for Indice := 1 to ClaveRef.FieldCount() do
            Clave.Add(ClaveRef.FieldIndex(Indice).Number());
    end;

    /// <summary>
    /// Pone el valor en el campo si es distinto (y lo valida si se pide). Verdadero si lo ha cambiado.
    /// </summary>
    local procedure AsignarCampo(var RecRef: RecordRef; Campo: Integer; Valor: Text; Validar: Boolean): Boolean
    var
        CampoRef: FieldRef;
    begin
        CampoRef := RecRef.Field(Campo);
        if Format(CampoRef.Value(), 0, 9) = Valor then
            exit(false);
        if CampoRef.Type() in [FieldType::Code, FieldType::Text] then
            CampoRef.Value(Valor)
        else
            Evaluate(CampoRef, Valor, 9);
        if Validar then
            CampoRef.Validate();
        exit(true);
    end;

    #endregion
}
