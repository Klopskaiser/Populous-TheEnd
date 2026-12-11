shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// Work effects that cover what is behind them: smoke, dust, leaves.
#include "res://shaders/building_work_fx.gdshaderinc"
