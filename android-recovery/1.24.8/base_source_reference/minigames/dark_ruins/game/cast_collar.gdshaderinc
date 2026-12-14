// .xy: target neck joint in local cel pixels; .z: source neck column;
// .w: profile roll (radians). Zero selects the original, unaltered artwork.
uniform vec4 cast_joint = vec4(0.0);

// Sample the common idle profile *instead* of the old face, not on top of it.
// The rest of the cel is untouched beyond the collar, including held props.
// The first cel in this atlas is the idle drawing for all three actions.
vec2 cast_sample(vec2 texel, float neck) {
	if (cast_joint.x <= 0.0 || texel.y >= neck + 18.0) return texel;
	vec2 origin = floor(texel / 256.0) * 256.0;
	vec2 local = texel - origin;
	float y = neck - origin.y;
	vec2 joint = cast_joint.xy;
	vec2 d = local - joint;
	// Stop at the original cell margin. Do not overwrite a raised arm.
	if (abs(d.x) >= 43.0) return texel;
	if (d.y < 0.0) {
		float s = sin(cast_joint.w);
		float c = cos(cast_joint.w);
		return vec2(116.0,73.0) + vec2(c*d.x + s*d.y, -s*d.x + c*d.y);
	}
	// Register the top of the shirt with the same moving pivot. The wrist
	// on the chest is only twelve pixels below the neck, so stop before it.
	vec2 shift = joint - vec2(cast_joint.z, y);
	float column = origin.x / 256.0;
	bool rewinding = origin.y == 1024.0;
	bool recoil = rewinding && column >= 15.0 && column <= 20.0;
	// Do not retain the horizontal strip of the old jaw over the shirt.
	if (rewinding && !recoil && d.x > 8.0 && d.y < 3.0) return vec2(0.5);
	float reach = recoil ? 18.0 : 9.0;
	float follow = (1.0 - smoothstep(11.0,33.0,abs(d.x))) * (1.0 - smoothstep(0.0,reach-shift.y,d.y));
	vec2 src = texel - shift*follow;
	return src;
}
