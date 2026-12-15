shader_type spatial;
uniform sampler2D paving : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ground : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 p;
varying float height;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
	height = VERTEX.y;
}
void fragment() {
	if (abs(p.y+40.)<10.) discard;
	vec2 hall = p+vec2(0.,100.);
	bool sanctum = abs(hall.x)<10. && hall.y<10.;
	vec2 keep = p-vec2(51.,-68.);
	bool fort = max(abs(keep.x),abs(keep.y))<12.;
	vec3 dust = texture(ground,p*.23).rgb;
	float lon = min(abs(p.x),abs(abs(p.x)-51.));
	float lat = min(abs(p.y+9.),min(abs(p.y+68.),abs(p.y-32.)));
	float curve = sin(p.y*.24)*2.7*smoothstep(10.,18.,abs(p.y+40.));
	float lane = min(abs(p.x+curve),abs(abs(p.x+curve)-51.));
	float shore = abs(abs(p.y+40.)-12.5);
	float road = min(shore+.64,min(lane,abs(lat+sin(p.x*.193)*1.8)));
	float court = min(length(vec2(p.x,(p.y+7.)*.57)),length(vec2(lon,lat)));
	court = min(court,min(length(p-vec2(-22.,32.)),length(p-vec2(35.,32.))));
	float edge = min(road, court-4.)+(dust.r-.22)*3.1;
	float moss = smoothstep(1.32,3.84,edge);
	vec2 uv = p/4.25;
	vec3 stone = texture(paving,uv).rgb;
	float grain = texture(ground,p*.068).r;
	vec3 soil = dust * mix(vec3(.57,1.13,.72),vec3(1.4,1.18,.87),smoothstep(-48.,36.,p.x));
	soil *= .65+texture(ground,p*.018).g*1.8;
	vec3 pavement = stone * vec3(.76,.94,1.06) * (.66+grain*.82);
	float ring = abs((sanctum ? length(hall) : (fort ? length(keep) : court))-6.6);
	float border = 1.-smoothstep(.025,.046,abs(ring-.11));
	pavement = mix(pavement,vec3(.58,.365,.113),border*.8);
	ALBEDO = mix(pavement,soil,moss);
	NORMAL_MAP = texture(soil_normal,p*.28).xyz;
	NORMAL_MAP_DEPTH = mix(.14,.55,moss);
	ROUGHNESS = .91;
	SPECULAR = .24;
	if (height<-.002) {
		float wet = smoothstep(.0,.14,-height);
		ALBEDO = mix(ALBEDO,dust*vec3(.42,.56,.48),wet);
		ROUGHNESS = mix(.91,.31,wet);
	}
	if (fort) {
		ALBEDO = mix(pavement*vec3(.69,.52,.46),vec3(.56,.145,.046),border);
		ROUGHNESS = .62;
	}
	if (sanctum) {
		float r = length(hall);
		float a = atan(hall.y, hall.x);
		float marks = step(.12,cos(32.*a)) * (1.-smoothstep(.14,.15,abs(r-6.17)));
		vec2 sector = vec2(cos(a*8.),sin(a*8.));
		float seal = abs(r-5.53) + abs(sector.y)*.61;
		float sigil = step(.0,sector.x)*(1.-smoothstep(.021,.032,abs(seal-.27)));
		float brass = max(max(sigil,marks),border);
		ALBEDO = mix(pavement*vec3(.24,.44,.55),vec3(.67,.34,.09),brass);
		METALLIC = .14 + brass*.61;
		ROUGHNESS = .47;
		EMISSION = vec3(1.,.45,.063)*brass*(.54+.22*sin(TIME*2.));
	}
}
