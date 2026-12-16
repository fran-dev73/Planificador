namespace ProyectoVictor.MPS;

page 52001 "PVR Formatos"
{
    Caption = 'Formatos';
    PageType = List;
    SourceTable = "PVR Formato";
    ApplicationArea = All;
    UsageCategory = Administration;

    layout
    {
        area(Content)
        {
            repeater(Formats)
            {
                field("Code"; Rec."Code") { }
                field(Description; Rec.Description) { }
                field("Safety Weeks High"; Rec."Safety Weeks High") { }
                field("Coverage Weeks High"; Rec."Coverage Weeks High") { }
                field("Safety Weeks Low"; Rec."Safety Weeks Low") { }
                field("Coverage Weeks Low"; Rec."Coverage Weeks Low") { }
                field("Annual Productions"; Rec."Annual Productions") { }
                field("Make-to-Order Limit"; Rec."Make-to-Order Limit") { }
                field("Line No."; Rec."Line No.") { }
                field("Bottles per Hour"; Rec."Bottles per Hour") { }
            }
        }
    }
}
