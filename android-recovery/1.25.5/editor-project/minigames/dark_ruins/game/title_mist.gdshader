shader_type canvas_item;
render_mode unshaded, blend_disabled;

// A locked camera. The painting has exactly one lookup at its original coordinates.
// All motion is drawn on separate depth planes, never by moving the artwork's UVs.
uniform vec2 crop = vec2(1.0);
const vec2 ART = vec2(1672.0, 941.0);
const float PI2 = 6.28318531;

float band(float a, float b, float edge, float x) {
    return smoothstep(a-edge, a+edge, x) * (1.0-smoothstep(b-edge, b+edge, x));
}

// Soft cut-outs for the near masonry, red traveller and sword. The deeper
// layers get masked here; a close maple can still pass in front of the lens.
float occlusion(vec2 p) {
    float pillar = band(302.0,600.0,8.0,p.y)*band(910.0,968.0,6.0,p.x+.312*(p.y-452.0));
    pillar = max(pillar, band(307.0,354.0,7.0,p.y)*band(928.0,1018.0,5.0,p.x));
    pillar = max(pillar, band(432.0,618.0,5.0,p.y)*band(1026.0,1082.0,4.0,p.x));
    float head = 1.0-smoothstep(25.0,34.0,length(p-vec2(1234.,513.)));
    float coat = band(531.0,709.0,8.0,p.y)*band(1207.0-.324*(p.y-531.),1273.+.078*(p.y-531.),6.,p.x);
    float boots = band(692.,804.,6.,p.y)*band(1197.,1272.,7.,p.x);
    float steel = band(649.,794.,7.,p.y)*band(1262.,1288.,6.,p.x-.35*(p.y-655.));
    return max(pillar,max(max(head,coat),max(boots,steel)));
}

float hash2d(vec2 q) {
    vec3 a = fract(q.xyx*vec3(.1031,.1030,.0973));
    a += dot(a, a.yzx+33.33);
    return fract((a.x+a.y)*a.z);
}

float clouds(vec2 p) {
    vec2 a=floor(p);
    vec2 f=fract(p);
    f=f*f*(3.0-2.0*f);
    return mix(mix(hash2d(a),hash2d(a+vec2(1.,0.)),f.x),
               mix(hash2d(a+vec2(0.,1.)),hash2d(a+1.),f.x),f.y);
}

float bank(vec2 p, float speed, float t, float size) {
    // Translation, not a sine-wave deformation. Two broken-edged cloud scales.
    vec2 x = vec2(p.x+speed*t,p.y)/vec2(size,size*.235);
    float n=.65*clouds(x)+.35*clouds(x*2.72+17.);
    return smoothstep(.24,.84,n);
}

// Five-pointed scarlet maples, two-sided copper light and a paler midrib.
// Work in a travelling grid so even a wide screen tests at most one leaf per
// layer per fragment. Tile variation makes the gusts irregular, not a curtain.
vec3 maples(vec3 col, vec2 p, float t, float depth, float cover) {
    vec2 span = mix(vec2(188.,165.),vec2(424.,412.),depth);
    vec2 wind = mix(vec2(45.,-30.),vec2(165.,-99.),depth);
    vec2 track = (p + t*wind + depth*237.0) / span;
    vec2 seed = floor(track);
    float n = hash2d(seed+3.8*depth);
    if(n < .17) return col;
    float b = fract(n*31.34);
    float phase = t*(1.36 + n*1.38) + b*PI2;
    vec2 delta = (fract(track)-.5)*span;
    delta -= span*(vec2(.22,.23)*vec2(n-.5,b-.5)+
                    vec2(.135*sin(phase),.120*cos(phase*1.46)));
    float size = mix(6.0,26.0,depth)*(.66+.70*b);
    if(dot(delta,delta)>size*size*2.55) return col;
    float roll=phase*.79+1.44*cos(phase*.71);
    vec2 rot = vec2(cos(roll),sin(roll));
    vec2 v = vec2(dot(delta,rot),dot(delta,vec2(-rot.y,rot.x)))/size;
    float turn=sin(phase*1.69);
    v.x /= .24+.76*abs(turn);
    v.y *= .99+.21*cos(phase*.81);
    v.y += .25-.13*v.x*v.x;
    float x=abs(v.x);
    float side=.66*x+.75*v.y;
    float edge=.75*x-.66*v.y;
    float tip = max(x*.99+.15*abs(v.y-.29)-.196, x+.292*v.y-.345);
    float wing = max(abs(edge)+.23*abs(side-.29)-.225, abs(edge)+.332*side-.319);
    float spur = max(abs(v.y+.12*x)+.18*abs(x-.23)-.139,abs(v.y+.12*x)+.30*x-.226);
    float d = min(max(tip,-v.y-.04),min(max(wing,-side-.09),spur));
    d=min(d,max(x-.022,abs(v.y+.236)-.238));
    float aa = (1.15+depth*depth*1.3)/size;
    float leaf = 1.-smoothstep(-aa,aa,d);
    float vein = 1.-smoothstep(.005,.045+aa*.35,min(x,abs(edge)));
    vec3 scarlet = mix(vec3(.39,.103,.058),vec3(.79,.254,.078),b);
    scarlet += vec3(.16,.085,.019)*smoothstep(.75,.9,n);
    scarlet *= .69+.27*smoothstep(-.10,.08,v.x)+.18*turn;
    scarlet += vec3(.22,.17,.070)*(vein*.33+smoothstep(-.08,0.,d)*.5);
    return mix(col,scarlet,leaf*cover*(.76+.20*depth));
}

// A flock lifts out of the luminous gaps in the arcades. Each bird has
// independent wing beats and short glides; the stone hides them as they pass.
float rook(vec2 p, float clock, float delay, float lift, float stretch) {
    float s=clock-delay;
    if(s<0. || s>1.) return 0.;
    vec2 center=vec2(1550.-790.*s,329.-295.*s+lift-34.*sin(s*3.46+delay));
    vec2 q = (p-center)/(stretch*(.42+1.23*s));
    if(max(abs(q.x),abs(q.y))>22.) return 0.;
    float beat=sin(39.*s+delay*92.)*smoothstep(-.6,.06,cos(s*11.+delay*6.));
    float u=abs(q.x)/17.;
    float wing= u*(-4.+11.*beat) - sin(3.14*u)*3.5-.2*q.x;
    float feathers=(2.9-2.4*u)*(1.-smoothstep(.72,1.,u));
    float d=min(length(q*vec2(.51,1.))-2.2,max(abs(q.y-wing)-feathers,abs(q.x)-17.));
    return (1.-smoothstep(-.68,.85,d))*band(.04,.91,.05,s);
}

// Expanding pairs of reflected arcs from intermittent drips. A ring loses
// intensity and breaks apart as it spreads; it never bends the underlying pool.
float drop(vec2 p, vec2 origin, float phase, float radius) {
    vec2 d = (p-origin)*vec2(1.,4.8);
    if(abs(d.x)>radius+2. || abs(d.y)>radius+2.) return 0.;
    float age=fract(phase);
    float r=radius*(1.-(1.-age)*(1.-age));
    float e=length(d)-r;
    float crest=1.-smoothstep(.7,3.85,min(abs(e),abs(e+9.5)+1.25));
    return crest*(1.-age)*smoothstep(-.15,.51,abs(d.y)/max(1.,r));
}

void fragment() {
    vec2 uv = (UV - vec2(.50,.46))*crop+vec2(.50,.46);
    vec3 paint = texture(TEXTURE,uv).rgb;
    vec2 p=uv*ART;
    float t = TIME;
    vec3 c = paint * (1.-.13*(1.-smoothstep(.22,.58,UV.x)));
    float zone=smoothstep(595.,867.,p.x);
    if(zone>0.) {
        float hold=1.-occlusion(p);
        if(p.y<395. && p.x>706.) {
            float flight=(mod(t+1.9,9.8))*.172;
            float birds = max(rook(p,flight,.00,-31.,1.),rook(p,flight,.093,12.,.89));
            birds=max(birds,max(rook(p,flight,.158,-15.,.72),rook(p,flight,.232,27.,.78)));
            birds=max(birds,rook(p,flight,.383,-36.,.66));
            c=mix(c,vec3(.108,.130,.158),birds*smoothstep(.24,.46,paint.g)*hold*.94);
        }
        if(p.y<727.) {
            float high=band(225.,484.,108.,p.y)*smoothstep(.165,.39,paint.g);
            float low=band(480.,618.,93.,p.y+.078*(p.x-1210.));
            float far_fog=bank(p+vec2(38.,64.),31.,t,241.)*high;
            float near_fog=bank(p-vec2(101.,54.),83.,t,305.)*low;
            c=mix(c,vec3(.75,.81,.84),zone*hold*(.215*far_fog+.251*near_fog));
        }
        if(p.y>659.) {
            float r=drop(p,vec2(1110.,715.),t*.51+.6,52.);
            r+=drop(p,vec2(1050.,808.),t*.42+.0,46.);
            r+=drop(p,vec2(810.,867.),t*.47+.4,90.);
            r+=drop(p,vec2(1175.,911.),t*.56+.28,61.);
            r+=drop(p,vec2(698.,902.),t*.64+.8,43.);
            c+=vec3(.62,.74,.83)*r;
            float skim=band(718.,853.,56.,p.y)*band(736.,1159.,76.,p.x);
            c=mix(c,vec3(.59,.68,.75),skim*.17*bank(p,112.,t,246.));
        }
        float behind=zone*hold*band(48.,691.,57.,p.y)*smoothstep(.066,.223,paint.g);
        if(behind>.002) c=maples(c,p,t,0.,behind);
        c=maples(c,p,t,.48,zone*hold);
        c=maples(c,p,t,1.,zone);
    }
    COLOR=vec4(c,1.);
}
