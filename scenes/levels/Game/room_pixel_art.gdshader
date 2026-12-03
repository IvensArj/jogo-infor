shader_type canvas_item;
render_mode unshaded;

uniform int grid_width : hint_range(160, 836, 1) = 256;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 source_size = 1.0 / TEXTURE_PIXEL_SIZE;
	float step_size = max(1.0, source_size.x / float(grid_width));
	vec2 grid = round(source_size / step_size);
	vec2 cell_center = (floor(UV * grid) + 0.5) / grid;
	float sample_lod = max(0.0, log2(step_size) - 1.25);
	COLOR = textureLod(TEXTURE, cell_center, sample_lod) * tint;
}
