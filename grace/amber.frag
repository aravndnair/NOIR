#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
};
layout(binding=1) uniform sampler2D source;

// Six phosphor intensities. Keep the brightest band warm white.
vec3 phosphor(float i) {
    if (i < .5) return vec3(.012,.006,.002);
    if (i < 1.5) return vec3(.19,.055,.009);
    if (i < 2.5) return vec3(.48,.15,.014);
    if (i < 3.5) return vec3(.87,.37,.032);
    if (i < 4.5) return vec3(1.,.69,.16);
    return vec3(1.,.95,.69);
}
float bayer2(vec2 v) {
    vec2 b = mod(floor(v),2.);
    return 2.*abs(b.x-b.y)+b.y;
}
float lightAt(vec2 uv) {
    return dot(texture(source,uv).rgb,vec3(.32,.58,.10));
}
void main() {
    vec2 cell = floor(qt_TexCoord0*resolution*.5);
    vec2 uv = (cell*2.+1.)/resolution;
    float ratio = resolution.x/resolution.y * 9./16.;
    uv = (uv-.5)*min(vec2(ratio,1./ratio),vec2(1.))+.5;
    // Leave room for the left clock and right system readout.
    uv = (uv-vec2(.54,.49))/.60+.5;
    // Bend the image near the glass edges, keeping phosphor cells pixel-aligned.
    vec2 lens = 2. * (uv - .5);
    uv += .022 * lens * dot(lens, lens);
    vec2 edge = abs(uv-.5);
    float fade = (1.-smoothstep(.30,.5,edge.x))*(1.-smoothstep(.37,.5,edge.y));
    if (fade <= 0.) { fragColor = vec4(.012,.006,.002,1.)*qt_Opacity; return; }
    float threshold = (16.*bayer2(cell)+4.*bayer2(cell*.5)+bayer2(cell*.25)+.5)/64.;
    float intensity = smoothstep(.075,.88,lightAt(uv));
    vec3 color = phosphor(floor(5.*intensity+threshold));
    // Sample the luminous rune at two radii.
    float haze = 0.;
    for(int i=0;i<8;i++) {
        float a = float(i)*.78539816;
        vec2 d = vec2(cos(a),sin(a))*vec2(.003,.005333);
        haze += max(lightAt(uv+d)-.45,0.)+.45*max(lightAt(uv+d*3.)-.5,0.);
    }
    color += vec3(1.,.39,.04)*haze*.092;
    // Only the wallpaper texture receives CRT processing.
    vec2 pixel = floor(qt_TexCoord0 * resolution);
    float scan = mix(.92, 1., mod(pixel.y, 2.));
    float grain = fract(52.982 * fract(dot(pixel, vec2(.06711,.00584)))) - .5;
    vec2 p = qt_TexCoord0 - .5;
    color = color * scan * (1. - .38 * dot(p,p)) + grain * .035;
    fragColor = vec4(mix(vec3(.012,.006,.002),color,fade),1.)*qt_Opacity;
}
