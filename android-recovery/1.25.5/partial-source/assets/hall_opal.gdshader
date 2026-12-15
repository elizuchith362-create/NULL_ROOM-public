shader_type spatial;
render_mode unshaded, fog_disabled;
varying float neck;
void vertex() {
	neck = smoothstep(-0.347,-0.170,VERTEX.y);
}
void fragment() {
	// Opaque opal glass: the shade falls off at the collar and at grazing angles.
	float scatter=smoothstep(0.,0.8,abs(dot(NORMAL,VIEW)));
	ALBEDO=mix(vec3(0.39,0.345,0.237),vec3(1.025,0.922,0.747),scatter)*(0.98-0.41*neck);
}
