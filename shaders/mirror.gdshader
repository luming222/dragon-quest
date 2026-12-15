shader_type spatial;
render_mode cull_disabled;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
varying vec2 p;
float ripples(vec2 q) {
	float sway = sin(q.y*1.05+q.x*.41+TIME*.83);
	return sin(dot(q,vec2(1.4,2.7))+sway+TIME)*.41
		+sin(q.x*4.3+q.y*3.06+TIME*1.19+sin(q.y*2.1))*.21
		+sin(q.y*10.2-q.x*2.12+sway*3.-TIME*.8)*.087;
}
void vertex() {
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	VERTEX.y += ripples(p)*.066;
}
void fragment() {
	float raw = texture(depth,SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,raw,1.);
	float bank = max(0.,VERTEX.z-view.z/max(view.w,.00001));
	float h = ripples(p);
	vec2 slope = vec2(h-ripples(p+vec2(.034,0.)),h-ripples(p+vec2(0.,.034)));
	vec3 n = normalize(vec3(slope.x*1.5,1.,slope.y*1.5));
	NORMAL = normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
	float fresnel = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	float reed = 1.-smoothstep(.2,4.5,bank);
	vec3 jade = mix(vec3(.009,.104,.116),vec3(.105,.298,.223),reed);
	float glints = smoothstep(.52,.66,h)*smoothstep(.72,1.,sin(.45*p.x-.23*p.y+TIME*.4));
	float foam = 1.-smoothstep(.02,.21+max(0.,h)*.3,bank);
	ALBEDO = jade*(.78+.22*h);
	EMISSION = mix(jade*.22,vec3(.54,.67,.68),fresnel*.86)+vec3(.87,.79,.53)*(glints*.28+foam*.44);
	SPECULAR = .46;
	ROUGHNESS = .16;
}
