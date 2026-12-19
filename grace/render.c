// Offline equivalent of the GRACE wallpaper shader. RGB8 input and output.
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

enum { W = 1920, H = 1080 };
static float light[H][W];
static const float amber[][3] = {
    {.012,.006,.002}, {.19,.055,.009}, {.48,.15,.014},
    {.87,.37,.032}, {1,.69,.16}, {1,.95,.69}
};
static const float glow[] = {1,.39,.04};

static float clamp(float x, float limit) {
    return fminf(limit, fmaxf(0, x));
}
static float smooth(float a, float b, float v) {
    float t = clamp((v-a)/(b-a), 1);
    return t*t*(3-2*t);
}
static float sample(float u, float v) {
    float x = clamp(u*W-.5f, W-1), y = clamp(v*H-.5f, H-1);
    int i = (int)x, j = (int)y;
    int right = i < W-1 ? i+1 : i, below = j < H-1 ? j+1 : j;
    float dx = x-i, dy = y-j;
    return (1-dy)*((1-dx)*light[j][i]+dx*light[j][right])
         + dy*((1-dx)*light[below][i]+dx*light[below][right]);
}
static int bayer(int x, int y) {
    return 2*((x^y)&1)+(y&1);
}
static float fract(float x) { return x-floorf(x); }

int main(int argc, char **argv) {
    int w = argc == 2 ? atoi(argv[1]) : 0;
    int portrait = w == 224;
    if (!portrait && w != 1920 && w != 2560) return 1;
    int h = portrait ? 336 : w*9/16;
    unsigned char row[2560*3];
    for (int y=0; y<H; ++y) {
        if (fread(row, 3, W, stdin) != W) return 1;
        for (int x=0; x<W; ++x)
            light[y][x] = (.32*row[3*x]+.58*row[3*x+1]+.10*row[3*x+2])/255.;
    }
    for (int y=0; y<h; ++y) {
        for (int x=0; x<w; ++x) {
            int i=x/2, j=y/2;
            float a=((2*i+1.f)/w-.54f)/.60f, b=((2*j+1.f)/h-.49f)/.60f;
            if (portrait) {
                a=(2*i+1.f)/w-.5f;
                b=(2*j+1.f)/h-.5f;
            }
            float lens=1+.176f*(a*a+b*b);
            float u=.5f+a*lens, v=.5f+b*lens;
            float fade=(1-smooth(.30,.5,fabsf(u-.5f)))*(1-smooth(.37,.5,fabsf(v-.5f)));
            if (portrait)
                fade=(1-smooth(.42,.52,fabsf(u-.5f)))*(1-smooth(.43,.53,fabsf(v-.5f)));
            if (fade <= 0) {
                row[3*x]=3; row[3*x+1]=2; row[3*x+2]=1;
                continue;
            }
            float threshold=(16*bayer(i,j)+4*bayer(i/2,j/2)+bayer(i/4,j/4)+.5f)/64;
            int level=(int)(5*smooth(.075,.88,sample(u,v))+threshold);
            float haze=0;
            for (int n=0; n<8; ++n) {
                float dx=.003f*cosf(n*.78539816f), dy=.005333f*sinf(n*.78539816f);
                haze+=fmaxf(sample(u+dx,v+dy)-.45f,0)
                    +.45f*fmaxf(sample(u+3*dx,v+3*dy)-.5f,0);
            }
            float px=(x+.5f)/w-.5f, py=(y+.5f)/h-.5f;
            // Bend the phosphor rows toward the centre at the sides of the tube.
            float phase=(y+.5f-h*.5f)*(1+.09f*px*px);
            float scan=(.91f+.09f*cosf(phase*2.0943951f))*(1-.38f*(px*px+py*py));
            float grain=fract(52.982f*fract(x*.06711f+y*.00584f))-.5f;
            for (int c=0; c<3; ++c) {
                float value=(amber[level][c]+glow[c]*haze*.092f)*scan+grain*.035f;
                row[3*x+c]=lroundf(255*clamp(amber[0][c]*(1-fade)+value*fade,1));
            }
        }
        if (fwrite(row, 3, w, stdout) != (size_t)w) return 1;
    }
    return fflush(stdout) != 0;
}
