#version 300 es
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
out vec4 fragColor;

void main() {
    vec2 p = v_texcoord * 2.0 - 1.0;
    vec2 q = p * (1.0 + vec2(0.025, 0.032) * p.yx * p.yx);
    vec2 uv = 0.5 + 0.5 * q;
    vec2 edge = smoothstep(vec2(1.0), vec2(1.0) - fwidth(q), abs(q));
    float inside = edge.x * edge.y;
    fragColor = vec4(texture(tex, clamp(uv, 0.0, 1.0)).rgb * inside, 1.0);
}
