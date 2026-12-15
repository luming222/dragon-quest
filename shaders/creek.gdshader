shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float flow = 0.;
uniform float phase = 0.;
uniform float clock = 0.;
uniform vec3 step_at = vec3(0.,0.,-10.);
uniform vec3 previous_step = vec3(0.,0.,-10.);
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
varying vec2 p;

float wake(vec3 foot) {
	float age = clock-foot.z;
	float r = length(p-foot.xy)-age*1.46;
	return (1.-smoothstep(.04,.137,abs(r)))*(1.-smoothstep(.08,.97,age));
}

float ripple(vec2 at) {
	float u = at.x-phase;
	return sin(u*3.2+sin(at.y*1.7+phase))*.37
		+sin(at.y*8.6+sin(u*2.3-at.y)+u*1.2)*.25
		+sin(u*8.2+sin(at.y*11.3)+at.y*4.)*.16
		+sin(at.y*15.1+sin(u*4.7)-phase)*.1;
}

void vertex() {
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	VERTEX.y += ripple(p)*(.028+.038*flow);
}

void fragment() {
	float h = ripple(p);
	vec2 slope = vec2(h-ripple(p+vec2(.015,0.)),h-ripple(p+vec2(.0,.015)));
	vec2 uv = vec2((p.x-phase)*.19,p.y*.54+.04*h);
	float rings = wake(step_at)+wake(previous_step);
	float raw = texture(depth,SCREEN_UV).r;
	vec4 scene = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,raw,1.);
	float thickness = max(0.,VERTEX.z-scene.z/max(scene.w,.00001));
	float shallow = 1.-smoothstep(.07,1.74,thickness);
	float grit = texture(grain,uv).g;
	slope += (texture(grain,uv*1.7).rg-.49)*.023;
	NORMAL = mat3(VIEW_MATRIX)*normalize(vec3(slope.x*2.25,1.,slope.y*2.25));
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float eddy = length((p-vec2(-58.1,12.))*vec2(.55,1.));
	float race = length((p-vec2(-63.9,13.))*vec2(.4,.88));
	float froth = flow*(1.-smoothstep(.15,1.6,min(eddy,race)));
	float foam = smoothstep(.83,1.,grit+h*.19+froth*.52)+rings*.44;
	vec3 jade = mix(vec3(.008,.051,.058),vec3(.061,.19,.135),grit+.23*h);
	vec2 bent = SCREEN_UV+slope*.056*smoothstep(.01,.24,thickness);
	vec3 bed = texture(screen,bent).rgb*vec3(.6,.88,.76);
	ALBEDO = mix(jade*.44,vec3(.55,.81,.79),foam);
	EMISSION = mix(bed*(.55*shallow+.09),vec3(.22,.37,.42),rim*.58)+foam*vec3(.18,.28,.24);
	ROUGHNESS = .21+foam*.38;
	SPECULAR = .48;
}
