namespace AntonioNadal.PlanificadorFabrica;

/// <summary>
/// Consulta de la previsión de venta por producto y semana que calcula el motor de previsión.
/// </summary>
page 53003 "PLF Previsiones Semanales"
{
    Caption = 'Prev. venta semanales';
    PageType = List;
    SourceTable = "PLF Prevision Semanal";
    ApplicationArea = All;
    UsageCategory = Lists;
    Editable = false;



    layout
    {
        area(Content)
        {
            repeater(Lineas)
            {
                field("No. Producto"; Rec."No. Producto") { }
                field("Descripcion Producto"; Rec."Descripcion Producto") { }
                field("Lunes"; Rec."Lunes") { }
                field("Base Propia"; Rec."Base Propia") { }
                field("Base DT"; Rec."Base DT") { }
                field("Prevision Propia"; Rec."Prevision Propia") { }
                field("Prevision DT"; Rec."Prevision DT") { }
                field("Prevision"; Rec."Prevision") { }
                field("Tiene Ajuste"; Rec."Tiene Ajuste") { }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(RecalcularPrevision)
            {
                Caption = 'Recalcular previsión';
                ToolTip = 'Recalcula la previsión de todos los productos del plan con las ventas hasta la semana pasada y los ajustes vigentes.';
                Image = Calculate;

                trigger OnAction()
                var
                    MotorPrevision: Codeunit "PLF Motor Prevision";
                    Mensaje: Text;
                begin
                    Mensaje := MotorPrevision.RecalcularConfirmando();
                    if Mensaje <> '' then
                        Message(Mensaje);
                    CurrPage.Update(false);
                end;
            }
            action(ImportarSalidasDT)
            {
                Caption = 'Importar ventas de la distribuidora';
                ToolTip = 'Importa del Excel de la distribuidora su venta por producto y semana. Sustituye las semanas que trae el fichero.';
                Image = ImportExcel;

                trigger OnAction()
                var
                    MotorPrevision: Codeunit "PLF Motor Prevision";
                begin
                    MotorPrevision.ImportarSalidasDT();
                end;
            }
            action(ProductosDT)
            {
                Caption = 'Productos de la distribuidora';
                ToolTip = 'Abre las referencias de producto del cliente distribuidora de la configuración: qué productos vende, con qué código y si están de alta (fechas inicial y final de la referencia). La previsión de la distribuidora solo se calcula para los que tienen la referencia vigente.';
                Image = Customer;

                trigger OnAction()
                var
                    MotorPrevision: Codeunit "PLF Motor Prevision";
                begin
                    MotorPrevision.AbrirProductosDT();
                end;
            }
            action(ImportarStockDT)
            {
                Caption = 'Importar stock de la distribuidora';
                ToolTip = 'Importa del Excel de la distribuidora (hoja Paletizados_StockProdAcab) su stock por producto. El plan de fabricación lo suma al stock del almacén. Una celda vacía no cambia el producto.';
                Image = ImportExcel;

                trigger OnAction()
                var
                    MotorPrevision: Codeunit "PLF Motor Prevision";
                begin
                    MotorPrevision.ImportarStockDT();
                end;
            }
            action(ExportarStockDT)
            {
                Caption = 'Exportar stock de la distribuidora';
                ToolTip = 'Descarga el stock de la distribuidora importado, en el mismo formato que lee «Importar stock de la distribuidora».';
                Image = ExportToExcel;

                trigger OnAction()
                var
                    MotorPrevision: Codeunit "PLF Motor Prevision";
                begin
                    MotorPrevision.ExportarStockDT();
                end;
            }
        }
        area(Promoted)
        {
            group(Category_Process)
            {
                actionref(RecalcularPrevision_Promoted; RecalcularPrevision) { }
                actionref(ImportarSalidasDT_Promoted; ImportarSalidasDT) { }
                actionref(ProductosDT_Promoted; ProductosDT) { }
                actionref(ImportarStockDT_Promoted; ImportarStockDT) { }
                actionref(ExportarStockDT_Promoted; ExportarStockDT) { }
            }
        }
    }
}
