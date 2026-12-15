shader_type spatial;
render_mode cull_disabled;
varying vec3 dye;
void vertex() {
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float wind = sin(p.x*.66+p.z*.77+TIME*2.14)+.44*sin(p.z*2.1+TIME*3.6);
	VERTEX.xz += vec2(.29,.21)*wind*VERTEX.y*VERTEX.y;
	float shore = 1.-smoothstep(39.,44.,length((p.xz-vec2(0.,140.))*vec2(1.,.8)));
	float tone = smoothstep(-.8,1.1,sin(p.x*1.33)+cos(p.z*.52));
	vec3 base = mix(vec3(.046,.148,.075),vec3(.31,.34,.092),tone);
	dye = mix(base,vec3(.64,.46,.17),shore)*(.44+VERTEX.y*1.61);
	dye += smoothstep(.37,.53,VERTEX.y)*vec3(.35,.29,.12);
}
void fragment() {
	ALBEDO = dye;
	ROUGHNESS = .91;
	EMISSION = dye*.14;
}
