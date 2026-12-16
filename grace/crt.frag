#version 300 es
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
out vec4 fragColor;
void main() {
    vec2 uv = v_texcoord;
    vec2 stepUV = 2.0 / vec2(textureSize(tex, 0));
    vec3 src = texture(tex, uv).rgb;
    vec3 halo = texture(tex, uv + vec2(stepUV.x,0)).rgb
              + texture(tex, uv - vec2(stepUV.x,0)).rgb
              + texture(tex, uv + vec2(0,stepUV.y)).rgb
              + texture(tex, uv - vec2(0,stepUV.y)).rgb;
    float luma = dot(src,vec3(.299,.587,.114));
    float glow = dot(halo,vec3(.299,.587,.114))*.045;
    vec3 gold = vec3(1.24,.79,.32);
    vec3 color = mix(src,luma*gold,.55) + glow*gold;
    float scan = .96 + .04*sin(gl_FragCoord.y*3.14159265);
    float grain = fract(52.982*fract(dot(gl_FragCoord.xy,vec2(.06711,.00584))))-.5;
    vec2 p = uv-.5;
    fragColor = vec4(color*scan*(1.0-.38*dot(p,p)) + grain*.035,1.);
}
