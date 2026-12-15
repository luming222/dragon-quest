shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D panorama : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 world_position;

void vertex() {
	if (VERTEX.y > 0.) VERTEX.y *= 6.;
	world_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	// Use one continuous angular projection across all four background panels.
	vec3 ray = normalize(world_position - CAMERA_POSITION_WORLD);
	float azimuth = atan(ray.x,-ray.z) / (PI*.5);
	float height = ray.y / max(length(ray.xz),.01);
	float u = .5 + .46*sin(azimuth*PI*.5);
	float v = .304 - height*.82;
	vec3 ink = texture(panorama,vec2(.11+.86*u,v)).rgb;
	// Leave a single vermilion sun on the north horizon.
	float red = smoothstep(.04,.22,ink.r-ink.g);
	ink = mix(ink,vec3(.91,.855,.78),red*smoothstep(.36,.51,abs(azimuth)));
	ALBEDO = mix(vec3(.94,.89,.81),ink,smoothstep(.0,.14,v));
}
