shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D image : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float strength = 0.84;

void vertex() {
	POSITION = vec4(VERTEX.xy,1.,1.);
}

float paper(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

void fragment() {
	vec2 p = SCREEN_UV;
	vec2 step_uv = 1.0/VIEWPORT_SIZE;
	vec3 rgb = texture(image,p).rgb;
	float value = dot(rgb,vec3(.24,.66,.10));
	vec3 cool_ink = vec3(.009,.027,.035);
	vec3 warm_paper = vec3(1.08,1.04,.94);
	vec3 wash = mix(cool_ink,warm_paper,smoothstep(.025,1.35,value));
	float chroma = max(rgb.r,max(rgb.g,rgb.b))-min(rgb.r,min(rgb.g,rgb.b));
	float retain = smoothstep(.08,.75,chroma);
	vec3 painted = mix(wash,rgb,.52+retain*.26);
	float d = texture(depth,p).r;
	vec4 space = INV_PROJECTION_MATRIX*vec4(p*2.-1.,d,1.);
	float distance_to_eye = -space.z/max(space.w,.00001);
	float layer = smoothstep(4.,27.,distance_to_eye);
	float mist = smoothstep(21.,66.,distance_to_eye);
	// Ink pools in shaded relief. Keep the close skin pass and vermilion accents clear.
	float ochre = smoothstep(.024,.12,rgb.g-rgb.b)*(1.-smoothstep(.018,.16,rgb.r-rgb.g));
	vec3 mineral = mix(vec3(.008,.027,.037),vec3(.98,1.02,.97),value);
	painted = mix(painted,mineral,(.28+.25*ochre)*layer*(1.-retain*.75));
	painted = mix(painted,vec3(.83,.87,.81),.34*mist);
	float edge = 0.;
	for (int i=0;i<4;i++) {
		vec2 offset = vec2(i==0 ? 1. : i==1 ? -1. : 0.,i==2 ? 1. : i==3 ? -1. : 0.);
		float next = texture(depth,p+offset*step_uv).r;
		edge = max(edge,(d-next)/max(d,.000001));
	}
	float grain = paper(floor(FRAGCOORD.xy));
	float line = smoothstep(.027,.19,edge)*(.51+.33*grain);
	painted = mix(painted,cool_ink,line);
	painted *= .976+.048*grain;
	ALBEDO = mix(rgb,painted,strength*mix(.24,1.,smoothstep(3.,10.,distance_to_eye)));
}
