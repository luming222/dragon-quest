shader_type spatial;
render_mode cull_disabled;
varying vec2 point;
float waves(vec2 p) {
	return sin(p.x*2.2+p.y*.4+TIME*1.8)*.26
		+sin(p.y*3.82+sin(.72*p.x+TIME)+TIME*1.36)*.34
		+sin(dot(p,vec2(.94,6.91))-TIME*2.+sin(p.x*1.6+TIME))*.18
		+sin(p.y*15.+p.x*1.31+sin(p.x*2.85)-TIME*1.3)*.09;
}
void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
	VERTEX.y += waves(point)*.12;
}
void fragment() {
	float h = waves(point);
	float x = h-waves(point+vec2(.015,0.));
	float y = h-waves(point+vec2(0.,.015));
	NORMAL = normalize((VIEW_MATRIX*vec4(normalize(vec3(x*6.,1.,y*6.)),0.)).xyz);
	float fresnel = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	vec3 deep = mix(vec3(.024,.18,.21),vec3(.044,.43,.39),.36+.25*h+.25*sin(point.x*.6+point.y*.24));
	ALBEDO = deep*.36;
	float glints = smoothstep(.57,.74,h)*(.55+.45*sin(point.x*1.14+point.y*.65));
	EMISSION = mix(deep*.12, vec3(.25,.55,.69),fresnel)+vec3(1.,.78,.42)*glints*.83;
	ROUGHNESS = .27;
	SPECULAR = .37;
}
