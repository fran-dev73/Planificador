namespace AntonioNadal.Planificador;

using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using System.IO;

/// <summary>
/// Formatos de fabricación (pareja botella + caja) con su línea, velocidad, semanas de seguridad y
/// cobertura, fabricaciones al año y límite de bajo pedido. Son los parámetros con que el MPS y el
/// secuenciador tratan a los productos del formato.
/// </summary>
table 52001 "PLN Formato"
{
    Caption = 'Formato';
    DataClassification = CustomerContent;
    LookupPageId = "PLN Formatos";
    DrillDownPageId = "PLN Formatos";

    fields
    {
        field(1; "Codigo"; Code[20])
        {
            Caption = 'Código';
            ToolTip = 'Especifica el código del formato.';
            NotBlank = true;
        }
        field(2; "Descripcion"; Text[100])
        {
            Caption = 'Descripción';
            ToolTip = 'Especifica la descripción del formato.';
        }
        field(3; "Atributo Botella"; Code[20])
        {
            Caption = 'Atributo botella';
            ToolTip = 'Especifica el atributo de envase de la botella del formato. En blanco el formato no se asigna automáticamente (comodín).';
            TableRelation = "PLN Atributo Envase".Codigo where(Tipo = const(Bottle));

            trigger OnValidate()
            begin
                ComprobarParUnico();
            end;
        }
        field(4; "Atributo Caja"; Code[20])
        {
            Caption = 'Atributo caja';
            ToolTip = 'Especifica el atributo de envase de la caja del formato. En blanco el formato es sin caja (DRUM, IBC...).';
            TableRelation = "PLN Atributo Envase".Codigo where(Tipo = const(Box));

            trigger OnValidate()
            begin
                ComprobarParUnico();
            end;
        }
        field(10; "Semanas Seguridad Alta"; Decimal)
        {
            Caption = 'Semanas seguridad T. alta';
            ToolTip = 'Especifica cuántas semanas de previsión debe cubrir el stock en temporada alta antes de proponer. Con 0 se usa el valor de la configuración MPS.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(11; "Semanas Cobertura Alta"; Decimal)
        {
            Caption = 'Semanas cobertura T. alta';
            ToolTip = 'Especifica cuántas semanas de previsión cubre una propuesta en temporada alta. Con 0 se usa el valor de la configuración MPS.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(12; "Semanas Seguridad Baja"; Decimal)
        {
            Caption = 'Semanas seguridad T. baja';
            ToolTip = 'Especifica cuántas semanas de previsión debe cubrir el stock en temporada baja antes de proponer. Con 0 se usa el valor de la configuración MPS.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(13; "Semanas Cobertura Baja"; Decimal)
        {
            Caption = 'Semanas cobertura T. baja';
            ToolTip = 'Especifica cuántas semanas de previsión cubre una propuesta en temporada baja. Con 0 se usa el valor de la configuración MPS.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(20; "Fabricaciones Anuales"; Integer)
        {
            Caption = 'Fabricaciones anuales';
            ToolTip = 'Especifica cuántas veces al año se fabrica el formato. El lote mínimo es la previsión anual entre este valor (1 si es 0).';
            MinValue = 0;
        }
        field(30; "Linea"; Code[3])
        {
            Caption = 'Línea';
            ToolTip = 'Especifica la línea de fabricación (L1, L2...) donde se fabrica el formato, con el mismo código que la línea de fabricación del pedido de ensamblado. El secuenciador solo coloca el formato en esta línea y las líneas del tablero son las de los formatos.';
        }
        field(31; "Botellas Hora"; Decimal)
        {
            Caption = 'Botellas por hora';
            ToolTip = 'Especifica la velocidad de la línea con este formato, en unidades base por hora. Sin velocidad el secuenciador no coloca el formato.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(21; "Limite Bajo Pedido"; Decimal)
        {
            Caption = 'Límite previsión bajo pedido';
            ToolTip = 'Especifica la previsión anual, en unidades base, por debajo de la cual un producto del formato pasa automáticamente a bajo pedido.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
    }

    keys
    {
        key(PK; "Codigo")
        {
            Clustered = true;
        }
        key(ParAtributos; "Atributo Botella", "Atributo Caja") { }
        key(Lineas; Linea) { }
    }

    var
        ParRepetidoErr: Label 'La pareja de atributos %1-%2 ya es del formato %3.', Comment = '%1 = atributo botella, %2 = atributo caja, %3 = código del formato';
        PaqueteTok: Label 'PLN-FORMATOS', Locked = true;
        PaqueteNombreLbl: Label 'Planificador: atributos de envase y formatos';
        ResultadoMsg: Label 'Asignación de formatos terminada.\%1 productos con formato.\%2 productos sin formato.\%3 productos han cambiado de formato.', Comment = '%1 = productos con formato, %2 = productos sin formato, %3 = productos cambiados';
        ProductoNoPropioErr: Label 'El producto %1 no es un producto propio: solo los productos propios llevan formato.', Comment = '%1 = número de producto';
        FormatoAsignadoMsg: Label 'Formato del producto %1: %2.', Comment = '%1 = número de producto, %2 = código del formato';

    /// <summary>
    /// Asigna el formato a los productos propios (a uno si ItemNo no está en blanco) por la pareja de atributos
    /// de envase de la botella y la caja de su L.M. de ensamblado. Réplica de Node (asignacion-formato.js).
    /// En modo silencioso no avisa ni da error si falta la configuración. Devuelve si algún producto ha cambiado.
    /// </summary>
    procedure AsignarFormatos(ItemNo: Code[20]; Silencioso: Boolean): Boolean
    var
        ConfigMPS: Record "PLN Config. MPS";
        Item: Record Item;
        TempFormato: Record "PLN Formato" temporary;
        AtributosBotella: Dictionary of [Code[20], Code[20]];
        AtributosCaja: Dictionary of [Code[20], Code[20]];
        NuevoFormato: Code[20];
        ConFormato: Integer;
        SinFormato: Integer;
        Cambiados: Integer;
    begin
        if not ConfigMPS.Get() then
            ConfigMPS.Init();
        if (ConfigMPS."Categoria Botella" = '') or (ConfigMPS."Categoria Caja" = '') then begin
            if Silencioso then
                exit(false);
            ConfigMPS.TestField("Categoria Botella");
            ConfigMPS.TestField("Categoria Caja");
        end;

        Item.SetRange("Clase de articulo", Item."Clase de articulo"::"Prod. Propio");
        if ItemNo <> '' then
            Item.SetRange("No.", ItemNo);
        Item.SetLoadFields("No.", "PLN Cod. Formato");
        if not Item.FindSet(true) then begin
            if (ItemNo <> '') and not Silencioso then
                Error(ProductoNoPropioErr, ItemNo);
            exit(false);
        end;

        CargarFormatos(TempFormato);
        repeat
            NuevoFormato := CalcularFormato(Item."No.", ConfigMPS, TempFormato, AtributosBotella, AtributosCaja);
            if NuevoFormato in ['', ConfigMPS."Formato Sin Asignar"] then
                SinFormato += 1
            else
                ConFormato += 1;
            if Item."PLN Cod. Formato" <> NuevoFormato then begin
                Item."PLN Cod. Formato" := NuevoFormato;
                Item.Modify();
                Cambiados += 1;
            end;
        until Item.Next() = 0;

        if not Silencioso then
            if ItemNo = '' then
                Message(ResultadoMsg, ConFormato, SinFormato, Cambiados)
            else
                Message(FormatoAsignadoMsg, ItemNo, NuevoFormato);
        exit(Cambiados > 0);
    end;

    /// <summary>
    /// Crea (si no existe) el paquete de configuración para cargar desde Excel los atributos de envase,
    /// los formatos y el atributo de envase de botellas y cajas, en ese orden, y lo abre.
    /// </summary>
    procedure CrearPaqueteConfiguracion()
    var
        ConfigPackage: Record "Config. Package";
        ConfigPackageField: Record "Config. Package Field";
        Item: Record Item;
        ConfigPackageManagement: Codeunit "Config. Package Management";
    begin
        if not ConfigPackage.Get(PaqueteTok) then begin
            ConfigPackageManagement.InsertPackage(ConfigPackage, PaqueteTok, PaqueteNombreLbl, true);
            InsertarTablaPaquete(Database::"PLN Atributo Envase", 1);
            InsertarTablaPaquete(Database::"PLN Formato", 2);
            InsertarTablaPaquete(Database::Item, 3);
            // Del producto solo el número y el atributo de envase.
            ConfigPackageField.SetRange("Package Code", PaqueteTok);
            ConfigPackageField.SetRange("Table ID", Database::Item);
            ConfigPackageField.SetFilter("Field ID", '<>%1&<>%2', Item.FieldNo("No."), Item.FieldNo("PLN Atributo Envase"));
            ConfigPackageField.ModifyAll("Include Field", false);
        end;
        Page.Run(Page::"Config. Package Card", ConfigPackage);
    end;

    local procedure InsertarTablaPaquete(TableID: Integer; Orden: Integer)
    var
        ConfigPackageTable: Record "Config. Package Table";
        ConfigPackageManagement: Codeunit "Config. Package Management";
    begin
        ConfigPackageManagement.InsertPackageTable(ConfigPackageTable, PaqueteTok, TableID);
        ConfigPackageTable."Processing Order" := Orden;
        ConfigPackageTable.Modify();
    end;

    /// <summary>
    /// Productos propios activos sin formato o con el formato comodín: no se planifican en ninguna línea.
    /// </summary>
    procedure MostrarProductosSinFormato()
    var
        ConfigMPS: Record "PLN Config. MPS";
        Item: Record Item;
    begin
        ConfigMPS.GetSetup();
        Item.SetRange("Clase de articulo", Item."Clase de articulo"::"Prod. Propio");
        Item.SetRange("Estado Producto", Item."Estado Producto"::Activo);
        Item.SetFilter("PLN Cod. Formato", '%1|%2', '', ConfigMPS."Formato Sin Asignar");
        Page.Run(Page::"Item List", Item);
    end;

    local procedure CargarFormatos(var TempFormato: Record "PLN Formato" temporary)
    var
        Formato: Record "PLN Formato";
    begin
        Formato.SetFilter("Atributo Botella", '<>%1', '');
        Formato.SetLoadFields(Codigo, "Atributo Botella", "Atributo Caja");
        if Formato.FindSet() then
            repeat
                TempFormato := Formato;
                TempFormato.Insert();
            until Formato.Next() = 0;
    end;

    local procedure CalcularFormato(ItemNo: Code[20]; ConfigMPS: Record "PLN Config. MPS"; var TempFormato: Record "PLN Formato" temporary; var AtributosBotella: Dictionary of [Code[20], Code[20]]; var AtributosCaja: Dictionary of [Code[20], Code[20]]): Code[20]
    var
        BOMComponent: Record "BOM Component";
        Botellas: List of [Code[20]];
        Cajas: List of [Code[20]];
        Atributo: Code[20];
    begin
        BOMComponent.SetRange("Parent Item No.", ItemNo);
        BOMComponent.SetRange(Type, BOMComponent.Type::Item);
        BOMComponent.SetLoadFields("No.");
        if BOMComponent.FindSet() then
            repeat
                LeerAtributo(BOMComponent."No.", ConfigMPS, AtributosBotella, AtributosCaja);
                if AtributosBotella.Get(BOMComponent."No.", Atributo) then
                    if (Atributo <> '') and not Botellas.Contains(Atributo) then
                        Botellas.Add(Atributo);
                if AtributosCaja.Get(BOMComponent."No.", Atributo) then
                    if (Atributo <> '') and not Cajas.Contains(Atributo) then
                        Cajas.Add(Atributo);
            until BOMComponent.Next() = 0;

        // El primer formato (por código) cuya pareja casa; sin caja con atributo en la L.M. solo casa un formato sin caja.
        if TempFormato.FindSet() then
            repeat
                if Botellas.Contains(TempFormato."Atributo Botella") then
                    if Cajas.Contains(TempFormato."Atributo Caja") or ((Cajas.Count() = 0) and (TempFormato."Atributo Caja" = '')) then
                        exit(TempFormato.Codigo);
            until TempFormato.Next() = 0;
        exit(ConfigMPS."Formato Sin Asignar");
    end;

    /// <summary>
    /// Lee una sola vez por componente su atributo de envase, como botella o como caja según su categoría.
    /// </summary>
    local procedure LeerAtributo(ComponentNo: Code[20]; ConfigMPS: Record "PLN Config. MPS"; var AtributosBotella: Dictionary of [Code[20], Code[20]]; var AtributosCaja: Dictionary of [Code[20], Code[20]])
    var
        Componente: Record Item;
    begin
        if AtributosBotella.ContainsKey(ComponentNo) or AtributosCaja.ContainsKey(ComponentNo) then
            exit;
        Componente.SetLoadFields("Item Category Code", "PLN Atributo Envase");
        if not Componente.Get(ComponentNo) then
            exit;
        case Componente."Item Category Code" of
            ConfigMPS."Categoria Botella":
                AtributosBotella.Add(ComponentNo, Componente."PLN Atributo Envase");
            ConfigMPS."Categoria Caja":
                AtributosCaja.Add(ComponentNo, Componente."PLN Atributo Envase");
        end;
    end;

    local procedure ComprobarParUnico()
    var
        Formato: Record "PLN Formato";
    begin
        if "Atributo Botella" = '' then
            exit;
        Formato.SetRange("Atributo Botella", "Atributo Botella");
        Formato.SetRange("Atributo Caja", "Atributo Caja");
        Formato.SetFilter(Codigo, '<>%1', Codigo);
        if Formato.FindFirst() then
            Error(ParRepetidoErr, "Atributo Botella", "Atributo Caja", Formato.Codigo);
    end;
}
