#version 300 es
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
uniform float noirSweep; // 0 when paused, otherwise centre + 1
out vec4 fragColor;

void main() {
    vec2 p = v_texcoord * 2.0 - 1.0;
    vec2 q = p * (1.0 + vec2(0.025, 0.032) * p.yx * p.yx);
    vec2 uv = 0.5 + 0.5 * q;
    // A soft tracking band with a narrow bright leading line. The pixel
    // displacement is bounded so it fits the plugin's sampling margin.
    float d = v_texcoord.y + 1.0 - noirSweep;
    float band = 1.0 - smoothstep(0.0, 0.015, abs(d));
    float line = 1.0 - smoothstep(0.0, 0.0018, abs(d + 0.003));
    uv.x += (1.25 * band - 0.7 * line) / float(textureSize(tex, 0).x);
    vec2 edge = 1.0 - smoothstep(vec2(1.0) - fwidth(q), vec2(1.0), abs(q));
    float inside = edge.x * edge.y;
    fragColor = vec4(texture(tex, clamp(uv, 0.0, 1.0)).rgb * inside * (1.0 - 0.13 * band + 0.19 * line), 1.0);
}
