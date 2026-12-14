shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://minigames/dark_ruins/game/cast_portrait.gdshaderinc"
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform sampler2D portrait : source_color, filter_nearest, repeat_disable;
uniform vec2 origin;
uniform vec2 carry;
uniform vec4 neck;
uniform float collar;
uniform float stop_y;
uniform bool portrait_nod;
uniform float amount;
uniform float opacity;
uniform int profile_mode = -1;
uniform bool use_billboard = true;
// The original idle neck pivots on row 73, before the shirt and cape.
// Clip in cel space so a raised arm still passes in front of the face.
vec4 registered_profile(vec2 p, vec4 src) {
    vec2 t=p-neck.xy;
    if (abs(t.x)>30.0 || t.y < -47.0 || t.y>5.0) return src;
    if (profile_mode==102 && t.x*.84+t.y>7.0) return src;
    if (profile_mode==103) {
        // Grip over crown, then the forearm crossing in front of the jaw.
        float wrist=min(24.0,15.0+(t.y+36.0)*1.45);
        if (t.y < -36.0 || t.x>wrist || t.x*.54+t.y>2.5) return src;
    }
    vec2 d=mat2(vec2(neck.z,-neck.w),vec2(neck.w,neck.z))*t;
    vec4 face=texture(portrait,(vec2(115.5,585.)+d)/vec2(textureSize(portrait,0)));
    // Clear the lower edge of the old jaw as well, without borrowing
    // the upright collar over the moving shoulder.
    float reach=profile_mode==13 ? 3.0 : 4.5;
    float edge=reach*smoothstep(5.,9.,t.x)-5.0*(1.0-smoothstep(-14.,-6.,t.x));
    if (d.y>0. && d.x>6.0) face.a=0.;
    return mix(face,src,smoothstep(edge-1.0,edge+1.0,t.y));
}
void vertex() {
    if (use_billboard) MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
    vec2 span = vec2(textureSize(sheet,0));
    vec2 p = UV * span - origin;
    // Move the collar with the head, relaxing through the torso. Rows
    // at and below the grip/hem stay fixed, including the boots.
    // Thrust recovery carries the entire rigid upper body and blade
    // through a 416px cel. Never clip that movement to the gait grid.
    if (carry!=vec2(0.0)) {
        float w=clamp((stop_y-p.y)/max(stop_y-collar-carry.y,1.0),0.0,1.0);
        p=clamp(p-w*carry,vec2(0.5),vec2(profile_mode==13 ? 415.5 : 255.5));
    }
    vec4 paint = texture(sheet,(origin+p)/span);
    // These transitions compress a small cloth region between pivots.
    // Integrate its footprint inside the cel, rather than dropping every
    // fourth row of the sleeve. The head, blade and boots retain the
    // original nearest-sampled pixels. Do not change viewport filtering.
    if ((profile_mode==16 || profile_mode==14 || profile_mode==13) && carry!=vec2(0.) && p.y>collar && p.y<stop_y) {
        vec2 a=origin+floor(p-.5)+vec2(.5);
        vec2 f=fract(p-.5);
        vec4 c00=texture(sheet,a/span);
        vec4 c10=texture(sheet,(a+vec2(1.,0.))/span);
        vec4 c01=texture(sheet,(a+vec2(0.,1.))/span);
        vec4 c11=texture(sheet,(a+vec2(1.))/span);
        c00.rgb*=c00.a;
        c10.rgb*=c10.a;
        c01.rgb*=c01.a;
        c11.rgb*=c11.a;
        vec4 ink=mix(mix(c00,c10,f.x),mix(c01,c11,f.x),f.y);
        ink.rgb/=max(ink.a,.001);
        paint=ink;
    }
    if (profile_mode>=0) paint = registered_profile(p,paint);
    else if (neck.y > 0.0) paint = portrait_join(portrait,paint,p,neck,portrait_nod);
    float luma = dot(paint.rgb,vec3(0.2126,0.7152,0.0722));
    float ink = OUTPUT_IS_SRGB ? 0.29*(1.0-smoothstep(0.215,0.395,luma)) : 0.49*(1.0-smoothstep(0.038,0.129,luma));
    ALBEDO = paint.rgb*(1.0-amount*smoothstep(0.0,15.0,p.y-collar)*ink);
    ALPHA = paint.a * opacity;
}
