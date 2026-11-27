#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// MARK: Noise

static float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float valueNoise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + float2(1, 0));
    float c = hash21(i + float2(0, 1));
    float d = hash21(i + float2(1, 1));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

static float fbm(float2 p) {
    float v = 0.0;
    float a = 0.5;
    float2x2 rot = float2x2(0.8, -0.6, 0.6, 0.8);
    for (int i = 0; i < 4; i++) {
        v += a * valueNoise(p);
        p = rot * p * 2.03 + 11.7;
        a *= 0.5;
    }
    return v;
}

// MARK: Orb

/// Draws a glowing, liquid sphere.
///
/// - flow: accumulated animation phase (advances faster while thinking)
/// - energy: 0...1, how bright and lively the inside is
/// - wobble: how much the edge breathes and ripples
/// - swirl: rotation of the inner currents
/// - flash: 0...1 transient white bloom (done)
/// - alert: 0...1 mix toward the alert color (error)
/// - radius: sphere radius as a fraction of the half-size, leaving room for the glow
[[ stitchable ]] half4 aiOrb(float2 position, half4 color, float2 size,
                             float time, float flow, float energy, float wobble, float swirl,
                             float flash, float alert, float radius,
                             half4 c1, half4 c2, half4 c3, half4 alertColor) {
    float halfSize = min(size.x, size.y) * 0.5;
    float2 uv = (position - size * 0.5) / halfSize;
    float r = length(uv);
    float angle = atan2(uv.y, uv.x);

    // Edge that breathes and ripples
    float ripple = sin(angle * 3.0 + time * 1.9) * 0.6
                 + sin(angle * 5.0 - time * 2.7) * 0.3
                 + sin(angle * 2.0 + time * 1.3) * 0.4;
    float edge = radius * (1.0 + wobble * 0.035 * ripple);
    float d = r / edge;

    float3 a = float3(c1.rgb), b = float3(c2.rgb), c = float3(c3.rgb);
    float3 warn = float3(alertColor.rgb);
    a = mix(a, warn, alert);
    b = mix(b, warn * 0.8, alert);
    c = mix(c, warn * 1.15, alert * 0.7);

    // Soft halo outside the sphere
    float outside = max(d - 1.0, 0.0);
    float halo = exp(-outside * outside * 28.0) * (0.18 + 0.42 * energy + 0.5 * flash);
    float3 haloColor = mix(mix(a, c, 0.5), float3(1.0), flash * 0.5);

    if (d > 1.0) {
        float h = halo * smoothstep(1.6, 1.0, d);
        return half4(half3(haloColor * h), half(h));
    }

    // Inner currents: large, slow, domain-warped blobs of color on a rotating plane
    float s = sin(swirl), co = cos(swirl);
    float2 p = float2x2(co, -s, s, co) * (uv / edge) * 0.8;
    // Bulge toward the center so the currents feel like they wrap a sphere
    float z = sqrt(max(0.0, 1.0 - d * d));
    p *= 1.0 / (0.6 + 0.4 * z);

    float2 q = float2(fbm(p + float2(0.0, flow * 0.3)), fbm(p + float2(5.2, 1.3) - flow * 0.26));
    float2 w = float2(fbm(p + 1.6 * q + float2(1.7, 9.2) + flow * 0.16), fbm(p + 1.6 * q + float2(8.3, 2.8) - flow * 0.1));
    float n = fbm(p + 1.8 * w);

    float3 col = mix(a, b, smoothstep(0.36, 0.6, n));
    col = mix(col, c, smoothstep(0.42, 0.68, w.x) * 0.8);
    // Soft bright ribbons where the currents fold
    float ribbon = smoothstep(0.58, 0.74, n) * smoothstep(0.86, 0.66, n) * (0.4 + 0.6 * energy);
    col += ribbon * mix(c, float3(1.0), 0.6) * 0.35;

    // Light from within: a luminous core that brightens with energy
    float core = exp(-d * d * 2.6);
    col += core * mix(b, c, 0.5) * (0.12 + 0.3 * energy);

    // Gentle sphere shading, kept bright so it reads as light, not a planet
    float3 normal = normalize(float3(uv / edge, z));
    float3 light = normalize(float3(-0.45, -0.65, 0.65)); // SwiftUI's y points down
    float diffuse = clamp(dot(normal, light), 0.0, 1.0);
    col *= 0.78 + 0.18 * energy + 0.22 * diffuse;

    // Glass: a broad soft sheen plus a small crisp highlight
    float3 reflected = reflect(-light, normal);
    float sheen = pow(clamp(reflected.z, 0.0, 1.0), 6.0);
    float glint = pow(clamp(reflected.z, 0.0, 1.0), 70.0);
    col += sheen * 0.12 + glint * 0.32;

    // Fresnel rim glowing in the palette, and a thin bright edge
    float fresnel = pow(1.0 - z, 3.0);
    col = mix(col, mix(b, c, 0.55) * 1.35, fresnel * 0.6);
    col += smoothstep(0.9, 1.0, d) * 0.1 * (0.5 + energy);

    // Done: a quick white bloom from the center
    col = mix(col, float3(1.0), flash * (0.55 - 0.35 * d));

    col = clamp(col, 0.0, 1.0);

    // Antialiased edge, blended into the halo
    float aa = 1.5 / (halfSize * edge);
    float alpha = 1.0 - smoothstep(1.0 - aa, 1.0, d);
    float3 outColor = col * alpha + haloColor * halo * (1.0 - alpha);
    float outAlpha = alpha + halo * (1.0 - alpha);
    return half4(half3(outColor), half(outAlpha));
}
