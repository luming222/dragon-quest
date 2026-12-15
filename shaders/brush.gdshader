shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform vec4 dye : source_color;
uniform float strength = 1.;
uniform float phase = 0.;
uniform int style = 0;
float hash(vec2 p) {
	vec3 q = fract(p.xyx*vec3(.1031,.103,.0973));
	q += dot(q, q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void fragment() {
	vec2 p = UV;
	float t = p.x-phase*.23;
	float streaks = cloud(vec2(t*18.,p.y*38.));
	float grain = cloud(vec2(t*75.,p.y*16.));
	float grain2 = cloud(vec2(t*16.,p.y*3.));
	float edge = (.92-grain2*.21)+.06*streaks;
	float body = smoothstep(.03,.29,p.y+grain2*.16)*(1.-smoothstep(edge-.04,edge,p.y));
	float peak = exp(-abs(p.y-edge+.114)*22.);
	vec3 ink = vec3(.007,.027,.045);
	vec3 hue = mix(ink,dye.rgb*1.46,smoothstep(.12,.82,p.y+grain*.18));
	float opacity = body*(.35+.65*streaks);
	if (style==1) {
		float white = smoothstep(.72,.91,p.y+.12*grain+.19*streaks);
		hue = mix(vec3(.005,.103,.197),vec3(.0,.84,.86),p.y*grain2+.3);
		hue = mix(hue,vec3(2.1,2.5,2.7),white);
		opacity = body*(.42+.56*white);
	} else if (style==2) {
		float flame = smoothstep(.12,.89,p.y+grain2*.54-.12);
		hue = mix(vec3(.7,.003,.001),vec3(2.74,.18,.013),flame);
		opacity = body*smoothstep(.29,.65,streaks*.53+grain2*.47+p.y*.25);
	} else if (style==3) {
		hue = mix(ink,dye.rgb,smoothstep(.47,.98,p.y));
		opacity = body*smoothstep(.19,.53,grain2*.4+streaks*.6);
	}
	ALBEDO = hue+peak*(style==2 ? vec3(2.8,.65,.087) : dye.rgb*1.7);
	ALPHA = min(1.,opacity+peak)*strength*smoothstep(0.,.09,p.x)*(1.-smoothstep(.86,1.,p.x));
}
