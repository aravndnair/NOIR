#version 300 es
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
uniform float noirSweep; // 0 when paused, otherwise centre + 1
out vec4 fragColor;

float signalAt(vec2 uv) {
    return dot(texture(tex, clamp(uv, 0.0, 1.0)).rgb, vec3(0.269, 0.623, 0.108));
}

// Four bilinear taps spread light beyond the bright core of each glyph.
float halo(vec2 uv, vec2 stepUV) {
    vec2 crossStep = vec2(stepUV.x, -stepUV.y);
    vec4 taps = vec4(signalAt(uv + stepUV), signalAt(uv - stepUV),
                     signalAt(uv + crossStep), signalAt(uv - crossStep));
    return dot(max(taps - 0.28, 0.0), vec4(0.25));
}

void main() {
    vec2 p = v_texcoord * 2.0 - 1.0;
    vec2 q = p * (1.0 + vec2(0.025, 0.032) * p.yx * p.yx);
    vec2 uv = 0.5 + 0.5 * q;
    vec2 pixel = 1.0 / vec2(textureSize(tex, 0));
    vec2 edge = 1.0 - smoothstep(vec2(1.0) - fwidth(q), vec2(1.0), abs(q));

    float d = v_texcoord.y + 1.0 - noirSweep;
    float band = 1.0 - smoothstep(0.0, 0.015, abs(d));
    float line = 1.0 - smoothstep(0.0, 0.0025, abs(d + 0.003));
    uv.x += (1.25 * band - 0.7 * line) * pixel.x;

    // Fixed screen-space Bayer pattern keeps film grain from crawling.
    const int bayer[16] = int[16](0,8,2,10, 12,4,14,6, 3,11,1,9, 15,7,13,5);
    ivec2 cell = ivec2(gl_FragCoord.xy) & 3;
    float threshold = (float(bayer[cell.x + 4 * cell.y]) + 0.5) / 16.0;
    float y = signalAt(uv);
    // Compress dark UI panels while retaining a continuous shadow component.
    float drive = y * mix(0.35, 1.0, smoothstep(0.0, 0.38, y));
    float level = mix(drive, floor(drive * 10.0 + threshold) * 0.1,
                      0.94 * smoothstep(0.0, 0.11, drive));
    // Fixed phosphor texture, independent of the rolling band and frame time.
    float grain = fract(52.982 * fract(dot(gl_FragCoord.xy, vec2(0.06711, 0.00584)))) - 0.5;
    level = clamp(level + grain * 0.035 * min(1.0, drive * 6.0), 0.0, 1.0);
    float glow = 0.62 * halo(uv, pixel * 1.5) + 0.31 * halo(uv, pixel * 3.5);
    float rows = 0.925 + 0.075 * cos(2.0943951 * uv.y / pixel.y);
    // Neutral blacks, copper midtones and a soft amber beam. Keep the
    // brightest strokes warm even on pages with full-white backgrounds.
    vec3 amber = vec3(1.0, 0.658, 0.175);
    vec3 phosphor = mix(vec3(0.52), amber, smoothstep(0.02, 0.18, level));
    phosphor += vec3(0.0, 0.060, 0.116) * level * level;
    vec3 light = phosphor * (level * (1.12 - 0.12 * level)) * rows + amber * glow * (1.0 - level);
    light += vec3(1.0, 0.79, 0.40) * (0.09 * band + 0.15 * line) * (0.12 + y);
    fragColor = vec4(min(light, vec3(1.0)) * edge.x * edge.y, 1.0);
}
