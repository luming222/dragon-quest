shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 local;

void vertex() {
	local = VERTEX + vec3(0.,1.738,0.);
}

void fragment() {
	// Match the painted pupils, nose tip and lip line to the sculpt, not the hairline.
	float y = local.y;
	float v = y > 1.933 ? .34-(y-1.933)*3.37 :
		(y > 1.87 ? .34+(1.933-y)*4.23 :
		(y > 1.821 ? .606+(1.87-y)*3.51 : .778+(1.821-y)*3.88));
	vec2 uv = vec2(.5 + local.x*4.31,v);
	// Close the lids briefly without stretching the cheek or the brows.
	float blink = 1.-smoothstep(.013,.092,abs(mod(TIME+1.29,4.31)-2.155));
	float eye = 1.-smoothstep(.105,.156,abs(abs(uv.x-.5)-.214));
	float lid = uv.y-.342+.116*(abs(uv.x-.5)-.214);
	float orbital = (1.-smoothstep(.035,.079,abs(lid)))*eye;
	uv.y += sign(lid)*min(.051,abs(lid)*13.)*blink*orbital;
	vec3 skin = texture(face,uv).rgb;
	skin *= 1.-blink*orbital*(1.-smoothstep(.002,.009,abs(lid)))*.78;
	float mask = smoothstep(.061,.116,local.z);
	skin = mix(vec3(.7,.342,.208),skin,mask);
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float shade = .77+.23*smoothstep(1.78,1.874,y)-.36*smoothstep(1.974,2.046,y);
	shade *= 1.-.25*smoothstep(.091,.144,abs(local.x));
	float eyes = orbital*mask*(1.-blink);
	ALBEDO = skin * shade * vec3(.91,.94,1.);
	ROUGHNESS = mix(.54,.21,eyes);
	SPECULAR = .22+.21*eyes;
	EMISSION = skin*shade*.095+vec3(.064,.035,.021)*rim;
	SSS_STRENGTH = .12*(1.-eyes);
}
