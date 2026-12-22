// Two-sided models with cut-out alpha: hair, lashes.
shader_type spatial;
render_mode cull_disabled, alpha_to_coverage, diffuse_burley, specular_schlick_ggx;

#define CUTOUT
#include "era_mesh.gdshaderinc"
