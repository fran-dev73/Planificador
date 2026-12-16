namespace ProyectoVictor.MPS;

page 52000 "PVR Config. MPS"
{
    Caption = 'Configuración MPS';
    PageType = Card;
    SourceTable = "PVR Config. MPS";
    ApplicationArea = All;
    UsageCategory = Administration;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';

                field("Forecast Name"; Rec."Forecast Name") { }
                field("Component Forecast Name"; Rec."Component Forecast Name") { }
                field("Horizon Weeks"; Rec."Horizon Weeks") { }
                field("Stock Location Filter"; Rec."Stock Location Filter") { }
                field("Pallet Unit of Measure"; Rec."Pallet Unit of Measure") { }
            }
            group(DefaultPolicy)
            {
                Caption = 'Política por defecto';

                field("Def. Safety Weeks High"; Rec."Def. Safety Weeks High") { }
                field("Def. Coverage Weeks High"; Rec."Def. Coverage Weeks High") { }
                field("Def. Safety Weeks Low"; Rec."Def. Safety Weeks Low") { }
                field("Def. Coverage Weeks Low"; Rec."Def. Coverage Weeks Low") { }
            }
            group(Sequencing)
            {
                Caption = 'Secuenciación';

                field("Bulk Item Category"; Rec."Bulk Item Category") { }
                field("Seq. Window Weeks"; Rec."Seq. Window Weeks") { }
                field("Seq. Capacity Buffer %"; Rec."Seq. Capacity Buffer %") { }
                field("Seq. Allow Block Split"; Rec."Seq. Allow Block Split") { }
                field("Seq. Format Change Min."; Rec."Seq. Format Change Min.") { }
                field("Seq. Cleaning Min."; Rec."Seq. Cleaning Min.") { }
            }
            group(SequencingWeights)
            {
                Caption = 'Pesos del secuenciador';

                field("Seq. Weight Sales Shortage"; Rec."Seq. Weight Sales Shortage") { }
                field("Seq. Weight Week Deficit"; Rec."Seq. Weight Week Deficit") { }
                field("Seq. Weight Same Bulk"; Rec."Seq. Weight Same Bulk") { }
                field("Seq. Weight Line Balance"; Rec."Seq. Weight Line Balance") { }
                field("Seq. Weight Large Lot"; Rec."Seq. Weight Large Lot") { }
                field("Seq. Weight Week Shift"; Rec."Seq. Weight Week Shift") { }
                field("Seq. Weight Aggregate"; Rec."Seq. Weight Aggregate") { }
            }
            group(SequencingCapacity)
            {
                Caption = 'Jornada por día';

                field("Seq. Capacity Day 1 Min."; Rec."Seq. Capacity Day 1 Min.") { }
                field("Seq. Capacity Day 2 Min."; Rec."Seq. Capacity Day 2 Min.") { }
                field("Seq. Capacity Day 3 Min."; Rec."Seq. Capacity Day 3 Min.") { }
                field("Seq. Capacity Day 4 Min."; Rec."Seq. Capacity Day 4 Min.") { }
                field("Seq. Capacity Day 5 Min."; Rec."Seq. Capacity Day 5 Min.") { }
                field("Seq. Capacity Day 6 Min."; Rec."Seq. Capacity Day 6 Min.") { }
                field("Seq. Capacity Day 7 Min."; Rec."Seq. Capacity Day 7 Min.") { }
            }
        }
    }

    trigger OnOpenPage()
    begin
        Rec.GetSetup();
    end;
}
