shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float weathering = 0.0;
uniform float flash = 0.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float breeze = 0.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	VERTEX.x += breeze * max(VERTEX.y, 0.) * sin(TIME * 1.4 + world.z + world.x * .4);
}

void fragment() {
	vec3 pigment = COLOR.rgb;
	if (weathering>.01) {
		float luminance = dot(pigment,vec3(.25,.65,.10));
		vec3 ink = vec3(.018,.06,.079)+luminance*vec3(.69,.92,.96);
		float accent = smoothstep(.15,.63,pigment.r-pigment.g);
		pigment = mix(pigment,ink,.4-.29*accent);
	}
	vec2 rock_uv = vec2(world.x + world.z * .67, world.y + world.z * .33) * .24;
	float grain = texture(stone,rock_uv).r;
	float gilt = smoothstep(.55,.75,pigment.r) * smoothstep(.19,.35,pigment.g) * (1.-smoothstep(.11,.22,pigment.b));
	float fire = smoothstep(.7,.81,pigment.r) * smoothstep(.49,.60,pigment.g) * (1.0-smoothstep(.19,.30,pigment.b));
	ALBEDO = pigment * tint * mix(1.,.46+grain*2.15,weathering);
	ROUGHNESS = mix(.83,.33,gilt);
	METALLIC = gilt * .45;
	SPECULAR = .28;
	float impact = .14+.52*pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),2.);
	EMISSION = pigment * fire * (1.95+.28*sin(3.*TIME + world.x)) + vec3(1.,.63,.27)*flash*impact;
	if (weathering==0.) {
		float rim = pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),3.);
		EMISSION += pigment*.09+rim*vec3(.038,.046,.053);
		if (pigment.r>.6 && pigment.b>.2 && pigment.g<.6) {
			ROUGHNESS = .94;
			SPECULAR = .06;
			ALBEDO *= .74;
		}
	}
	if (breeze > 0.) {
		ALBEDO = pigment.g>pigment.r ? pigment*.76 : mix(vec3(.018,.047,.055),pigment*vec3(.77,.76,.69),smoothstep(.017,.44,pigment.r));
		EMISSION = ALBEDO*.065;
	}
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
