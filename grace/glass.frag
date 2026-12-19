#version 300 es
// GRACE v1.4 experimental amber phosphor preset
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
uniform float noirSweep; // 0 when paused, otherwise centre + 1
out vec4 fragColor;

float signalAt(vec2 uv) {
    return dot(texture(tex, clamp(uv, 0.0, 1.0)).rgb, vec3(0.269, 0.623, 0.108));
}

// Four bilinear taps spread light beyond the bright core of each glyph.
float halo(vec2 uv, vec2 stepUV, vec2 crossStep) {
    vec4 taps = vec4(signalAt(uv + stepUV), signalAt(uv - stepUV),
                     signalAt(uv + crossStep), signalAt(uv - crossStep));
    return dot(max(taps - 0.24, 0.0), vec4(0.25));
}

void main() {
    vec2 p = v_texcoord * 2.0 - 1.0;
    vec2 q = p * (1.0 + vec2(0.025, 0.032) * p.yx * p.yx);
    vec2 uv = 0.5 + 0.5 * q;
    vec2 pixel = 1.0 / vec2(textureSize(tex, 0));
    vec2 edge = 1.0 - smoothstep(vec2(1.0) - fwidth(q), vec2(1.0), abs(q));

    float d = v_texcoord.y + 1.0 - noirSweep;
    float band = 1.0 - smoothstep(0.0, 0.018, abs(d));
    float crest = 1.0 - smoothstep(0.0, 0.007, abs(d + 0.004));
    uv.x += (0.64 * band - 0.32 * crest) * pixel.x;

    // Fixed screen-space Bayer pattern keeps film grain from crawling.
    const int bayer[16] = int[16](0,8,2,10, 12,4,14,6, 3,11,1,9, 15,7,13,5);
    ivec2 cell = ivec2(gl_FragCoord.xy) & 3;
    float threshold = (float(bayer[cell.x + 4 * cell.y]) + 0.5) / 16.0;
    float y = signalAt(uv);
    // Compress dark UI panels while retaining a continuous shadow component.
    float drive = y * mix(0.31, 1.0, smoothstep(0.0, 0.39, y));
    float quantized = floor(drive * 8.0 + threshold) * 0.125;
    float level = mix(drive, quantized, 0.96 * smoothstep(0.015, 0.14, drive));

    // Offset taps pick up fine stems. The outer diagonals stay within
    // the v1.3 damage margin. Suppress bloom inside broad bright fields.
    float inner = halo(uv, vec2(1.5 * pixel.x, 0.5 * pixel.y), vec2(-0.5 * pixel.x, 1.5 * pixel.y));
    float outer = halo(uv, pixel * 3.5, pixel * vec2(3.5, -3.5));
    float spill = (1.0 - y) * (1.0 - 0.55 * y);

    // The beam follows the curved raster. The mask and grain are fixed
    // to the glass, independent of content, time and sweep position.
    vec2 grid = gl_FragCoord.xy;
    float grain = fract(52.982 * fract(dot(grid, vec2(0.06711, 0.00584)))) - 0.5;
    grid.x += 1.5 * mod(floor(grid.y / 3.0), 2.0);
    vec2 dotPos = fract(grid / 3.0) - 0.5;
    float dotLight = 1.0 - smoothstep(0.015, 0.34, dot(dotPos, dotPos));
    float mask = 0.73 + 0.43 * dotLight + 0.105 * grain;
    // 3.5 physical pixels per scanline at the centre. A brighter beam
    // widens, keeping the troughs luminous across bright character strokes.
    float raster = 0.5 + 0.5 * cos(1.7951958 * q.y * 0.5 / pixel.y);
    float rows = 1.0 - (0.44 - 0.17 * drive) * raster;
    float hot = smoothstep(0.48, 1.0, drive);
    vec3 beam = mix(vec3(1.0, 0.49, 0.070), vec3(1.0, 0.735, 0.215), hot);
    vec3 glass = vec3(0.027) + grain * 0.005;
    vec3 light = glass * (1.0 - level) + beam * level * (1.30 - 0.10 * level) * rows * mask;
    light += spill * (vec3(1.0, 0.55, 0.095) * (1.20 * inner)
                    + vec3(1.0, 0.395, 0.055) * (0.71 * outer * (0.72 + 0.60 * inner)));
    float radius2 = dot(p, p);
    light *= 1.0 - 0.017 * radius2 * radius2;
    light *= 1.0 - 0.028 * band;
    light += vec3(1.0, 0.61, 0.16) * (0.038 * band + 0.050 * crest) * (0.18 + y);
    fragColor = vec4(min(light, vec3(1.0)) * edge.x * edge.y, 1.0);
}
