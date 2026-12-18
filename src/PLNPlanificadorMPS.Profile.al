namespace AntonioNadal.Planificador;

/// <summary>
/// Perfil del planificador: abre el área de trabajo Planificador RC.
/// </summary>
profile "PLN PLANIFICADOR MPS"
{
    Caption = 'Planificador MPS';
    ProfileDescription = 'Planificación maestra (MPS) y secuenciación de las líneas de envasado.';
    RoleCenter = "PLN Planificador RC";
    Enabled = true;
    Promoted = true;
}
