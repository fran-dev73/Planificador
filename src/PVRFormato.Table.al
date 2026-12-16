namespace ProyectoVictor.MPS;

using Microsoft.Projects.Resources.Resource;

table 52001 "PVR Formato"
{
    Caption = 'Formato';
    DataClassification = CustomerContent;
    LookupPageId = "PVR Formatos";
    DrillDownPageId = "PVR Formatos";

    fields
    {
        field(1; "Code"; Code[20])
        {
            Caption = 'Código';
            ToolTip = 'Especifica el código del formato.';
            NotBlank = true;
        }
        field(2; Description; Text[100])
        {
            Caption = 'Descripción';
            ToolTip = 'Especifica la descripción del formato.';
        }
        field(10; "Safety Weeks High"; Decimal)
        {
            Caption = 'Semanas seguridad T. alta';
            ToolTip = 'Especifica cuántas semanas de previsión debe cubrir el stock en temporada alta antes de proponer. Con 0 se usa el valor de la configuración MPS.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(11; "Coverage Weeks High"; Decimal)
        {
            Caption = 'Semanas cobertura T. alta';
            ToolTip = 'Especifica cuántas semanas de previsión cubre una propuesta en temporada alta. Con 0 se usa el valor de la configuración MPS.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(12; "Safety Weeks Low"; Decimal)
        {
            Caption = 'Semanas seguridad T. baja';
            ToolTip = 'Especifica cuántas semanas de previsión debe cubrir el stock en temporada baja antes de proponer. Con 0 se usa el valor de la configuración MPS.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(13; "Coverage Weeks Low"; Decimal)
        {
            Caption = 'Semanas cobertura T. baja';
            ToolTip = 'Especifica cuántas semanas de previsión cubre una propuesta en temporada baja. Con 0 se usa el valor de la configuración MPS.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(20; "Annual Productions"; Integer)
        {
            Caption = 'Fabricaciones anuales';
            ToolTip = 'Especifica cuántas veces al año se fabrica el formato. El lote mínimo es la previsión anual entre este valor (1 si es 0).';
            MinValue = 0;
        }
        field(30; "Line No."; Code[20])
        {
            Caption = 'Línea';
            ToolTip = 'Especifica la línea de embotellado (recurso) donde se fabrica el formato. El secuenciador solo coloca el formato en esta línea.';
            TableRelation = Resource where("PVR Production Line" = const(true));
        }
        field(31; "Bottles per Hour"; Decimal)
        {
            Caption = 'Botellas por hora';
            ToolTip = 'Especifica la velocidad de la línea con este formato, en unidades base por hora. Sin velocidad el secuenciador no coloca el formato.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
        field(21; "Make-to-Order Limit"; Decimal)
        {
            Caption = 'Límite previsión bajo pedido';
            ToolTip = 'Especifica la previsión anual, en unidades base, por debajo de la cual un producto del formato pasa automáticamente a bajo pedido.';
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
    }

    keys
    {
        key(PK; "Code")
        {
            Clustered = true;
        }
    }
}
