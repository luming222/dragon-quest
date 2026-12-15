shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D silk : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float flash = 0.;
uniform float motion = 0.;
uniform float resonance = 0.;
instance uniform bool relic = false;
instance uniform float tail = 0.;
instance uniform bool locks = false;
varying vec3 original;

void vertex() {
	original = VERTEX;
	if (tail>0.) {
		float fall = tail==1. ? max(0.,-VERTEX.y) : length(VERTEX);
		float tug = smoothstep(.02,1.05,fall);
		VERTEX.x += tug*(.043+.078*motion)*sin(5.*fall-3.6*TIME+VERTEX.x*6.);
		VERTEX.z -= tug*(.013+.07*motion)*cos(4.6*fall-5.*TIME);
		VERTEX.y += tug*.047*sin(8.*VERTEX.x+fall*5.-3.*TIME);
	}
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 c = COLOR.rgb;
	float rim = pow(max(0.,1.-abs(dot(normalize(NORMAL),normalize(VIEW)))),3.);
	vec3 cloth = texture(silk,UV).rgb;
	float gold = smoothstep(.26,.43,c.r)*(1.-smoothstep(.11,.21,c.b));
	// Filter fine threads before they turn into moving speckles at gameplay distance.
	float strand_phase = UV.x*615.+sin(93.*UV.x)+UV.y*1.2;
	float fiber = .5+.5*cos(strand_phase)*(1.-smoothstep(1.,3.14,fwidth(strand_phase)));
	vec2 thread = vec2(original.y*1300.,(original.x+original.z)*1200.);
	float weave = sin(thread.x)*cos(thread.y)*(1.-smoothstep(1.,3.14,length(fwidth(thread))));
	float streak = UV.x*223.+sin(UV.y*9.);
	float highlight = cos(streak)*(1.-smoothstep(1.,3.14,fwidth(streak)));
	float edge = .013;
	float rough = .74;
	float gleam = .22;
	if (locks && c.r<.08) {
		float strand = .62+.51*fiber+.24*highlight;
		c *= strand;
		gleam = .17+.22*fiber;
		rough = .39+.14*strand;
		edge = .022;
	} else if (locks && c.r>.5 && c.g>.22 && c.b>.14) {
		float neck = smoothstep(-.035,.065,original.y);
		c *= mix(.46,.79,neck);
		c *= 1.-.32*smoothstep(.009,.048,original.y)*(1.-smoothstep(.058,.097,original.y));
		gold = 0.;
	} else if (c.r>.42 && c.r<.54 && c.g>.16 && c.b<.075) {
		c *= .54+.25*texture(silk,UV).r+.063*weave;
		rough = .74;
		gold = 0.;
	} else if (!locks && c.b>.19 && c.g>.18) {
		gold = .66;
		rough = .31;
		gleam = .51;
		edge = .079;
	} else if (c.g>c.r*2. && c.b>c.g && !locks && (UV.x>0. || UV.y>0.)) {
		float stitch = smoothstep(.048,.26,cloth.r);
		c = mix(c*.36,cloth*.78,.63);
		c *= 1.+.055*weave;
		gold = stitch*.52;
		rough = .62-.14*stitch;
	} else if (c.r>.11 && c.g<.025) {
		c *= .84+.05*weave+.47*texture(silk,UV*3.).g;
		rough = .77;
		gold = 0.;
	}
	ALBEDO = c;
	ROUGHNESS = mix(rough,.38,gold);
	METALLIC = gold*.76;
	SPECULAR = gleam;
	EMISSION = c*(.048+gold*.115)+rim*vec3(.69,.86,1.)*edge+vec3(1.,.6,.25)*flash*(.19+.46*rim);
	if (relic) {
		float jade = smoothstep(.08,.26,c.g-c.r);
		float light = smoothstep(0.,1.,resonance);
		ALBEDO = mix(mix(c,vec3(dot(c,vec3(.28,.54,.18))),.35)*.81,c,light);
		EMISSION += vec3(.11,.82,.78)*(jade*.36+gold*.09*rim)*resonance;
	}
}
