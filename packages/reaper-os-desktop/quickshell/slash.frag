#version 440
// Reaper OS login slash: a scythe cut crosses the cover, then the cover burns
// away from the cut, revealing the desktop underneath. Compile with:
//   qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o slash.frag.qsb slash.frag
// art/slash.py renders the same maths in numpy for previews; keep them in step.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;   // 0..1 over the whole transition
    float aspect;     // width / height
    vec2 slashA;      // cut start, 0..1 of the screen
    vec2 slashB;      // cut end
};
layout(binding = 1) uniform sampler2D cover;
layout(binding = 2) uniform sampler2D noise;

const float CUT_END = 0.16;   // the blade has crossed by here
const float EDGE = 0.022;     // width of the glowing burn front
const float CHAR = 0.09;      // how far the scorch runs ahead of the front

// The noise image is seamless; wrap by hand so it never depends on sampler state.
float tex(vec2 q) {
    return texture(noise, fract(q)).r;
}

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec2 a = vec2(slashA.x * aspect, slashA.y);
    vec2 b = vec2(slashB.x * aspect, slashB.y);
    vec2 ab = b - a;
    float along = dot(p - a, ab) / dot(ab, ab);
    float h = clamp(along, 0.0, 1.0);
    float d = length(p - a - ab * h);

    // Ragged, warped noise for the burn front.
    float w0 = tex(p * 0.8);
    float n = tex(p * 1.3 + vec2(w0 * 0.6, -w0 * 0.4)) * 0.65 + tex(p * 5.0 + w0) * 0.35;

    // How far the blade has travelled, and how far the burn has eaten.
    float cut = clamp(progress / CUT_END, 0.0, 1.0);
    cut = 1.0 - (1.0 - cut) * (1.0 - cut);
    float burn = clamp((progress - CUT_END) / (1.0 - CUT_END), 0.0, 1.0);
    float radius = pow(burn, 1.7) * 1.6;
    float front = d + (n - 0.5) * 0.32 * smoothstep(0.0, 0.06, burn) - radius;
    // Before the burn starts, the cut itself is a hairline opening.
    float drawn = step(along, cut) * step(0.0, along);
    float open = burn > 0.0 ? front : (drawn > 0.5 ? d - 0.0015 : 1.0);

    vec4 c = texture(cover, uv);
    vec3 col = c.rgb;
    float alpha = c.a;

    // Scorch ahead of the front.
    float scorch = 1.0 - smoothstep(EDGE, EDGE + CHAR, open);
    col *= 1.0 - 0.85 * scorch;

    // The burning front: white-gold core, ember, deep red, then char.
    vec3 coreC = vec3(1.0, 0.92, 0.78);
    vec3 ember = vec3(1.0, 0.48, 0.18);
    vec3 deep = vec3(0.76, 0.20, 0.06);
    float t = clamp(open / EDGE, 0.0, 1.0);
    vec3 fire = t < 0.33 ? mix(coreC, ember, t / 0.33)
              : t < 0.66 ? mix(ember, deep, (t - 0.33) / 0.33)
              : mix(deep, vec3(0.04, 0.02, 0.02), (t - 0.66) / 0.34);
    float inEdge = 1.0 - smoothstep(EDGE - 0.002, EDGE, open);
    float flicker = 0.8 + 0.4 * tex(p * 7.0 + vec2(0.0, progress * 3.0));
    col = mix(col, fire * flicker * 1.6, inEdge);

    // Sparks thrown off the front.
    vec2 cell = floor(p * 140.0);
    float s = hash(cell + floor(progress * 40.0));
    float nearFront = 1.0 - smoothstep(0.0, 0.05, abs(open - 0.01));
    col += vec3(1.0, 0.7, 0.35) * step(0.985, s) * nearFront * 2.0;

    // The blade's trail while it crosses: a hot hairline with a glow.
    float trail = drawn * (1.0 - burn);
    float head = exp(-pow((along - cut) * 9.0, 2.0)) * (1.0 - step(1.0, cut));
    col += vec3(1.0, 0.92, 0.8) * trail * exp(-d / 0.0011) * 2.5;
    col += vec3(1.0, 0.45, 0.15) * trail * exp(-d / 0.006) * (0.45 + 1.5 * head);

    // One white flash the moment the cut lands.
    float flash = exp(-pow((progress - CUT_END) / 0.01, 2.0));
    col += vec3(1.0, 0.9, 0.8) * flash * 0.5;

    // Burnt through: the desktop shows.
    // (The cover is opaque and premultiplied, so col is already premultiplied.)
    float keep = smoothstep(-0.0012, 0.0012, open);
    fragColor = vec4(min(col, vec3(1.0)) * keep, alpha * keep) * qt_Opacity;
}
