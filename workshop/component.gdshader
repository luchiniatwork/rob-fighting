shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D tooling : filter_linear_mipmap, repeat_enable;
uniform float damage : hint_range(0, 1) = 0.0;
uniform bool reflect_rig = false;
uniform vec3 rival_position;
uniform vec3 rival_color;

// Box-projected area lights. Intersect the reflected view ray with the
// overhead banks and perimeter strips in arena coordinates. Highlights
// travel across turning armour without a mirrored scene or screen copy.
vec3 rig(vec3 p, vec3 r, float rough) {
	float reach = (6.5 - p.y) / max(r.y, 0.08);
	vec2 roof = p.xz + reach * r.xz;
	vec2 gap = abs(mod(roof + 2.0, 4.0) - 2.0);
	float bank = (1.0 - smoothstep(0.18, 0.28 + rough, gap.y))
		* (1.0 - smoothstep(1.35, 1.95, gap.x)) * smoothstep(0.2, 0.55, r.y);
	vec2 wall = (vec2(10.0, 7.0) - sign(r.xz) * p.xz) / max(abs(r.xz), vec2(0.001));
	float strip = 1.0 - smoothstep(0.03, 0.15 + rough, abs(p.y + min(wall.x, wall.y) * r.y - 0.58));
	// A blurred team-colour proxy for the rival, not a second geometry pass.
	vec3 to_bot = (rival_position - p) * vec3(1.0, 2.0, 1.0);
	vec3 ray = normalize(r * vec3(1.0, 2.0, 1.0));
	float depth = max(dot(to_bot, ray), 0.0);
	float miss = length(to_bot - depth * ray);
	float bot = (1.0 - smoothstep(0.6, 0.9 + rough, miss)) * (1.0 - smoothstep(2.0, 5.0, depth));
	return vec3(0.94, 0.97, 1.0) * bank + vec3(0.5, 0.84, 1.0) * strip + rival_color * bot;
}

void fragment() {
	vec4 map = texture(tooling, UV);
	float lamp = step(0.95, COLOR.a);
	float metal = COLOR.a * (1.0 - lamp);
	float hard = smoothstep(0.0, 0.17, metal);
	float wear = smoothstep(0.70 - damage * 0.43, 0.9 - damage * 0.40, map.a) * hard;
	vec3 base = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	vec3 alloy = OUTPUT_IS_SRGB ? vec3(0.61, 0.66, 0.69) : vec3(0.34, 0.4, 0.45);
	ALBEDO = mix(base * (1.0 - 0.62 * damage), alloy, wear * (0.24 + damage * 0.63));
	METALLIC = mix(metal, 0.7, wear);
	ROUGHNESS = mix(0.91, clamp(0.36 + map.b * 0.55 - metal * 0.26 + damage * 0.18, 0.24, 0.87), hard);
	NORMAL_MAP = vec3(map.rg, 1.0);
	NORMAL_MAP_DEPTH = hard * (0.54 + damage);
	EMISSION = base * lamp * (1.0 - damage);
	if (reflect_rig && metal > 0.1) {
		vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		EMISSION += rig(world, ray, ROUGHNESS) * METALLIC * (1.0 - ROUGHNESS) * 0.48;
	}
}
