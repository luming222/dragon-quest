shader_type spatial;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D paving : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;
varying float steep;

void vertex() {
	world = VERTEX;
	steep = 1.-NORMAL.y;
}

void fragment() {
	vec2 p = world.xz;
	vec3 grass = texture(soil,p*.23).rgb;
	float grain = texture(soil,p*.057).r;
	float moss = smoothstep(.08,.39,grain);
	vec3 loam = grass*mix(vec3(.61,.98,.66),vec3(1.39,1.29,.76),moss);
	loam *= mix(vec3(1.),vec3(.52,1.05,1.13),smoothstep(5.,50.,-p.x));
	vec3 grit = texture(rock,(p+vec2(.34,.68)*world.y)*.21).rgb;
	loam = mix(loam,grit*vec3(.64,.81,.81),smoothstep(.08,.18,steep));
	loam = mix(grit*vec3(.8,.71,.49),loam,smoothstep(.6,1.31,world.y));
	float path = 1.-smoothstep(1.4,3.62,COLOR.r*9.+(grass.g-.2)*3.6);
	vec3 stone = texture(paving,p/4.25).rgb*vec3(.84,.92,.88)*(.63+grain);
	float court = max(abs(p.x)-13.,abs(p.y-206.)-9.);
	path = max(path,1.-smoothstep(0.,2.,court));
	ALBEDO = mix(loam,stone,path);
	ROUGHNESS = mix(.36,.94,smoothstep(.51,1.43,world.y));
	SPECULAR = .24;
}
