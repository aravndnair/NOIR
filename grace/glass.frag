#version 300 es
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
out vec4 fragColor;

void main() {
    vec2 p = v_texcoord * 2.0 - 1.0;
    // Pin the perimeter so controls remain accessible. Bow horizontal
    // lines a little more than verticals on widescreen displays.
    vec2 q = p + vec2(0.012, 0.022) * p * (1.0 - p*p) * p.yx * p.yx;
    vec4 pixel = texture(tex, 0.5 + 0.5 * q);
    vec2 corner = max(abs(p) - vec2(0.987, 0.977), 0.0) / vec2(0.013, 0.023);
    float rim = smoothstep(0.88, 1.0, length(corner));
    float shade = 1.0 - 0.065 * smoothstep(0.64, 2.0, dot(p,p));
    fragColor = vec4(pixel.rgb * shade * (1.0 - rim), pixel.a);
}
