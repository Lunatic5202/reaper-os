#version 440
// Things appear and disappear in ordered dither, an art pixel at a time: the
// same 4x4 Bayer pattern the art itself is dithered with, so a fade looks
// drawn instead of see-through. Day and night trade places this way, sweeping
// in from the side the sun and moon stand on; panels dither in top first.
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
    vec2 axis;        // how far the edge sweeps: x from the right, y from the top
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
    // (0, 0) fades everything at once; (0.5, 0) sweeps right to left.
    float lag = axis.x * (1.0 - qt_TexCoord0.x) + axis.y * qt_TexCoord0.y;
    float sweep = clamp(progress * (1.0 + axis.x + axis.y) - lag, 0.0, 1.0);
    float show = sweep > bayer4(art) ? 1.0 : 0.0;
    fragColor = texture(source, qt_TexCoord0) * show * qt_Opacity;
}
