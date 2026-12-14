// Neck of the standing painting is (115.5, 76), in 256px cel 8.
// Replace the complete former jaw, not just the eyes and hair. For the
// few cels with a raised arm the caller keeps the original art instead.
vec4 portrait_join(sampler2D hero_sheet, vec4 src, vec2 q, vec4 neck, bool deep_nod) {
    vec2 t = q - neck.xy;
    if (t.y > 6.0 || abs(t.x) > 34.0 || t.y < -63.0) return src;
    vec2 uv = mat2(vec2(neck.z,-neck.w),vec2(neck.w,neck.z))*t;
    vec4 face = texture(hero_sheet,(vec2(115.5,588.0)+uv)/vec2(textureSize(hero_sheet,0)));
    float jaw_edge = mix(0.0,3.0,smoothstep(7.0,10.0,t.x));
    // During the deepest nod the old chin reaches 3px below the neck.
    if (deep_nod) jaw_edge += 3.0*smoothstep(9.0,11.0,t.x);
    float m = smoothstep(jaw_edge-2.0,jaw_edge+1.0,t.y);
    return mix(face,src,m);
}
