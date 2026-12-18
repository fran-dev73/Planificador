namespace AntonioNadal.Planificador;

/// <summary>
/// Previsión de demanda por producto y semana. Desde aquí se recalcula todo, se calcula el espejo y
/// se aplican los ajustes.
/// </summary>
page 52009 "PLN Previsiones Semanales"
{
    Caption = 'Previsión semanal';
    PageType = List;
    SourceTable = "PLN Prevision Semanal";
    ApplicationArea = All;
    UsageCategory = Lists;
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("No. Producto"; Rec."No. Producto") { }
                field("Descripcion Producto"; Rec."Descripcion Producto") { }
                field("Anio"; Rec."Anio") { }
                field("Semana"; Rec."Semana") { }
                field("Lunes Semana"; Rec."Lunes Semana") { }
                field("Espejo AND"; Rec."Espejo AND") { }
                field("Espejo DT"; Rec."Espejo DT") { }
                field("Metodo Espejo AND"; Rec."Metodo Espejo AND") { }
                field("Metodo Espejo DT"; Rec."Metodo Espejo DT") { }
                field("Base AND"; Rec."Base AND") { }
                field("Base DT"; Rec."Base DT") { }
                field("Metodo Base AND"; Rec."Metodo Base AND") { }
                field("Metodo Base DT"; Rec."Metodo Base DT") { }
                field("Tiene Base"; Rec."Tiene Base") { }
                field("Factor AND"; Rec."Factor AND") { }
                field("Factor DT"; Rec."Factor DT") { }
                field("Ajuste AND"; Rec."Ajuste AND") { }
                field("Ajuste DT"; Rec."Ajuste DT") { }
                field("Final AND"; Rec."Final AND") { }
                field("Final DT"; Rec."Final DT") { }
                field("Final Total"; Rec."Final Total") { }
                field("Espejo Calculado El"; Rec."Espejo Calculado El") { }
                field("Base Calculada El"; Rec."Base Calculada El") { }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(RecalcularTodo)
            {
                Caption = 'Recalcular previsión';
                ToolTip = 'Calcula las salidas de AND, el motor y los ajustes. El MPS lee la previsión total resultante.';
                Image = Calculate;

                trigger OnAction()
                var
                    GestionPrevision: Codeunit "PLN Gestion Prevision";
                begin
                    GestionPrevision.RecalcularTodo(true);
                end;
            }
            action(CalcularEspejo)
            {
                Caption = 'Calcular espejo';
                ToolTip = 'Rellena las columnas de espejo (lo que salió la misma semana del año anterior) para compararlas con el motor. No cambia la previsión que lee el MPS.';
                Image = CalculateLines;

                trigger OnAction()
                var
                    GestionPrevision: Codeunit "PLN Gestion Prevision";
                begin
                    GestionPrevision.RecalcularEspejo();
                end;
            }
            action(AplicarAjustes)
            {
                Caption = 'Aplicar ajustes';
                ToolTip = 'Aplica los ajustes a la base del motor y actualiza la previsión total que lee el MPS, sin recalcular el motor.';
                Image = Apply;

                trigger OnAction()
                var
                    GestionPrevision: Codeunit "PLN Gestion Prevision";
                begin
                    GestionPrevision.AplicarAjustes(true);
                end;
            }
            action(ImportarDT)
            {
                Caption = 'Importar salidas DT';
                ToolTip = 'Importa la hoja Historico de salidas del Excel de la distribuidora. Son las salidas de DT con las que el motor calcula su previsión.';
                Image = ImportExcel;

                trigger OnAction()
                var
                    SalidasPrevision: Codeunit "PLN Salidas Prevision";
                begin
                    SalidasPrevision.ImportarSalidasDTDesdeFichero();
                end;
            }
        }
        area(Promoted)
        {
            group(Category_Process)
            {
                Caption = 'Proceso';

                actionref(RecalcularTodo_Promoted; RecalcularTodo) { }
                actionref(AplicarAjustes_Promoted; AplicarAjustes) { }
                actionref(ImportarDT_Promoted; ImportarDT) { }
            }
        }
    }
}
