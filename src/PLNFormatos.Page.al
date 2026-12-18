namespace AntonioNadal.Planificador;

/// <summary>
/// Formatos con su línea, velocidad y parámetros del MPS.
/// </summary>
page 52001 "PLN Formatos"
{
    Caption = 'Formatos';
    PageType = List;
    SourceTable = "PLN Formato";
    ApplicationArea = All;
    UsageCategory = Administration;

    layout
    {
        area(Content)
        {
            repeater(Formats)
            {
                field("Codigo"; Rec."Codigo") { }
                field("Descripcion"; Rec."Descripcion") { }
                field("Atributo Botella"; Rec."Atributo Botella") { }
                field("Atributo Caja"; Rec."Atributo Caja") { }
                field("Semanas Seguridad Alta"; Rec."Semanas Seguridad Alta") { }
                field("Semanas Cobertura Alta"; Rec."Semanas Cobertura Alta") { }
                field("Semanas Seguridad Baja"; Rec."Semanas Seguridad Baja") { }
                field("Semanas Cobertura Baja"; Rec."Semanas Cobertura Baja") { }
                field("Fabricaciones Anuales"; Rec."Fabricaciones Anuales") { }
                field("Limite Bajo Pedido"; Rec."Limite Bajo Pedido") { }
                field("Linea"; Rec."Linea") { }
                field("Botellas Hora"; Rec."Botellas Hora") { }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(PaqueteConfiguracion)
            {
                Caption = 'Paquete de configuración';
                ToolTip = 'Crea, si no existe, el paquete de configuración PLN-FORMATOS (atributos de envase, formatos y atributo de envase de los productos) y lo abre, para exportarlo a Excel, rellenarlo e importarlo.';
                Image = ImportExcel;

                trigger OnAction()
                begin
                    Rec.CrearPaqueteConfiguracion();
                end;
            }
            action(AsignarFormatos)
            {
                Caption = 'Asignar formatos';
                ToolTip = 'Calcula el formato de todos los productos propios a partir de los atributos de la botella y la caja de su L.M. de ensamblado.';
                Image = BOM;

                trigger OnAction()
                begin
                    Rec.AsignarFormatos('', false);
                end;
            }
            action(ProductosSinFormato)
            {
                Caption = 'Productos sin formato';
                ToolTip = 'Muestra los productos propios activos que no tienen formato o tienen el formato comodín, y que por eso no se planifican en ninguna línea.';
                Image = ItemLines;

                trigger OnAction()
                begin
                    Rec.MostrarProductosSinFormato();
                end;
            }
        }
        area(Promoted)
        {
            actionref(AsignarFormatos_Promoted; AsignarFormatos) { }
            actionref(ProductosSinFormato_Promoted; ProductosSinFormato) { }
        }
    }
}
