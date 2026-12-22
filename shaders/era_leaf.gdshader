// Foliage: cut-out alpha, wind, light through the leaf.
shader_type spatial;
render_mode cull_disabled, alpha_to_coverage, diffuse_burley, specular_schlick_ggx;

#define CUTOUT
#define LEAF
#include "era_mesh.gdshaderinc"
