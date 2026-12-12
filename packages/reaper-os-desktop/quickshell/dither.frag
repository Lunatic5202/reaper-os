#version 440
// Day and night trade places in ordered dither, an art pixel at a time,
// sweeping in from the side the sun and moon stand on: the same 4x4 Bayer
// pattern the art itself is dithered with, so the change looks drawn.
// Compile with:
//   qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o dither.frag.qsb dither.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;   // 0: none of this layer shows, 1: all of it
    float cell;       // screen pixels per art pixel
    vec2 size;        // the layer's size in screen pixels
    vec2 origin;      // where the art's pixel grid starts, in screen pixels
};
layout(binding = 1) uniform sampler2D source;

float bayer4(vec2 p) {
    int i = int(mod(p.x, 4.0)) + 4 * int(mod(p.y, 4.0));
    const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
                                  3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
    return (m[i] + 0.5) / 16.0;
}

void main() {
    vec2 px = qt_TexCoord0 * size;
    vec2 art = floor((px - origin) / cell);
    // Right side first, the left side last.
    float sweep = clamp(progress * 1.5 - (1.0 - qt_TexCoord0.x) * 0.5, 0.0, 1.0);
    float show = sweep > bayer4(art) ? 1.0 : 0.0;
    fragColor = texture(source, qt_TexCoord0) * show * qt_Opacity;
}
