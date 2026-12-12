#version 440
// Reaper OS login slash, pixel edition: a scythe cut crosses the cover, then the
// cover burns away from the cut in chunky pixels, revealing the desktop. Every
// calculation runs on the art's own pixel grid, and the fire uses the art's
// palette in hard bands with ordered dithering, so the burn looks hand drawn.
// Compile with:
//   qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o slash.frag.qsb slash.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;   // 0..1 over the whole transition
    float aspect;     // width / height
    vec2 slashA;      // cut start, 0..1 of the screen
    vec2 slashB;      // cut end
    vec2 grid;        // art pixels across and down the screen
};
layout(binding = 1) uniform sampler2D cover;
layout(binding = 2) uniform sampler2D noise;

const float CUT_END = 0.16;   // the blade has crossed by here
const float EDGE = 0.03;      // width of the burning front
const float SCORCH = 0.07;    // how far the scorch runs ahead of the front

// Palette, from art/pixkit.py (the moodboard's).
const vec3 EM5 = vec3(0.969, 0.902, 0.800);   // cr2
const vec3 EM4 = vec3(0.965, 0.706, 0.416);   // ru4
const vec3 EM3 = vec3(0.910, 0.502, 0.247);   // ru3
const vec3 EM2 = vec3(0.780, 0.345, 0.180);   // ru2
const vec3 EM1 = vec3(0.561, 0.235, 0.161);   // ru1
const vec3 EM0 = vec3(0.353, 0.165, 0.125);   // ru0
const vec3 ASH = vec3(0.043, 0.039, 0.051);   // ink0
const vec3 CHAR = vec3(0.114, 0.098, 0.114);  // ck0

float tex(vec2 q) {
    return texture(noise, fract(q)).r;
}

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// 4x4 ordered dither threshold for an integer cell, no arrays needed.
float bayer2(vec2 a) {
    a = floor(a);
    return fract(a.x / 2.0 + a.y * a.y * 0.75);
}
float bayer4(vec2 a) {
    return bayer2(0.5 * a) * 0.25 + bayer2(a);
}

void main() {
    // Snap to the art's pixel grid: one decision per art pixel.
    vec2 cell = floor(qt_TexCoord0 * grid);
    vec2 uv = (cell + 0.5) / grid;
    float px = 1.0 / grid.y;                 // one art pixel, in screen heights
    float dith = bayer4(cell);

    vec2 p = vec2(uv.x * aspect, uv.y);
    vec2 a = vec2(slashA.x * aspect, slashA.y);
    vec2 b = vec2(slashB.x * aspect, slashB.y);
    vec2 ab = b - a;
    float along = dot(p - a, ab) / dot(ab, ab);
    float h = clamp(along, 0.0, 1.0);
    float d = length(p - a - ab * h);

    float w0 = tex(p * 0.8);
    float n = tex(p * 1.3 + vec2(w0 * 0.6, -w0 * 0.4)) * 0.65 + tex(p * 5.0 + w0) * 0.35;

    float cut = clamp(progress / CUT_END, 0.0, 1.0);
    cut = 1.0 - (1.0 - cut) * (1.0 - cut);
    float burn = clamp((progress - CUT_END) / (1.0 - CUT_END), 0.0, 1.0);
    float radius = pow(burn, 1.7) * 1.6;
    float front = d + (n - 0.5) * 0.32 * min(1.0, burn / 0.06) - radius;
    float drawn = step(along, cut) * step(0.0, along);
    float open = burn > 0.0 ? front : (drawn > 0.5 ? d - 0.6 * px : 1.0);

    vec4 c = texture(cover, uv);
    vec3 col = c.rgb;

    // Scorch ahead of the front, in two dithered steps toward black.
    float sc = 1.0 - clamp((open - EDGE) / SCORCH, 0.0, 1.0);
    if (open > EDGE) {
        if (sc > 0.66 || (sc > 0.4 && dith < 0.5))
            col = ASH;
        else if (sc > 0.15 && dith < (sc - 0.15) * 2.0)
            col = CHAR;
    }

    // The burning front: hard palette bands, dithered where they meet.
    float flick = tex(p * 7.0 + vec2(0.0, floor(progress * 24.0) * 0.37));
    float t = clamp(open / EDGE + (flick - 0.5) * 0.35 + (dith - 0.5) * 0.25, 0.0, 1.0);
    if (open <= EDGE) {
        col = t < 0.12 ? EM5 : t < 0.28 ? EM4 : t < 0.48 ? EM3 : t < 0.68 ? EM2 : t < 0.86 ? EM1 : EM0;
    }

    // Sparks: single art pixels thrown off the front.
    float s = hash(cell + floor(progress * 24.0) * 13.0);
    float nearFront = step(abs(open - EDGE * 0.5), 0.05);
    if (s > 0.985 && nearFront > 0.5 && open > 0.0)
        col = s > 0.995 ? EM5 : EM3;

    // The blade's trail while it crosses: a white-hot line of art pixels with a
    // dithered ember glow, brightest at the blade's head.
    float trail = drawn * (1.0 - step(0.001, burn));
    float head = exp(-pow((along - cut) * 20.0, 2.0)) * (1.0 - step(1.0, cut));
    if (trail > 0.5) {
        float gl = 1.0 - d / ((0.8 + 2.0 * head) * px);
        if (gl * (0.6 + 0.4 * head) > dith) col = gl > 0.6 ? EM3 : EM2;
        if (d < 0.6 * px) col = EM5;
        else if (d < 1.1 * px) col = EM4;
    }

    // One flash the moment the cut lands, in two dithered frames of light.
    float flash = exp(-pow((progress - CUT_END) / 0.01, 2.0)) * exp(-d / 0.08);
    if (flash > 0.25 && dith < flash * 0.6) col = EM5;

    // Burnt through: the desktop shows. The cover is opaque, so this is premultiplied.
    float keep = step(0.0, open);
    fragColor = vec4(col * keep, c.a * keep) * qt_Opacity;
}
