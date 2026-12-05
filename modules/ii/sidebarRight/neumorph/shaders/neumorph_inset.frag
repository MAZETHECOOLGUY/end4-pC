#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 uSize;
    float uRadius;
    float uDepth;
    float uBlur;
    vec4 uDarkColor;
    vec4 uLightColor;
};

float sdRoundedBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + vec2(r);
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void main() {
    vec2 halfSize = max(uSize * 0.5, vec2(1.0));
    float r = clamp(uRadius, 0.0, min(halfSize.x, halfSize.y));
    vec2 p = (qt_TexCoord0 - 0.5) * uSize;

    // Exact anti-aliased rounded-rect clip mask
    float dOuter = sdRoundedBox(p, halfSize, r);
    float clipMask = 1.0 - smoothstep(-0.75, 0.75, dOuter);
    if (clipMask <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    float blur = max(uBlur, 1.0);
    float depth = max(uDepth, 1.0);

    // Soft top-left dark inner cast shadow (zero bleed on bottom-right edge)
    float darkOff = depth + blur * 0.45;
    float dDarkSoft = sdRoundedBox(p - vec2(darkOff, darkOff), halfSize, r);
    float darkSoft = smoothstep(-blur * 0.92, blur * 0.48, dDarkSoft);

    // Tight carved crease right along the top-left rim
    float creaseOff = depth * 0.42 + 1.5;
    float dCrease = sdRoundedBox(p - vec2(creaseOff, creaseOff), halfSize, r);
    float darkCrease = smoothstep(-blur * 0.30, blur * 0.18, dCrease);

    float darkA = clamp(darkSoft * 0.84 + darkCrease * 0.42, 0.0, 1.0) * uDarkColor.a;

    // Soft bottom-right light catch on opposite cavity slope (zero bleed on top-left edge)
    float lightOff = depth * 0.72 + blur * 0.36;
    float dLight = sdRoundedBox(p + vec2(lightOff, lightOff), halfSize, r);
    float lightA = smoothstep(-blur * 0.72, blur * 0.42, dLight) * uLightColor.a;

    // Premultiplied alpha composite: dark cast shadow over light catch
    vec3 col = uLightColor.rgb * lightA;
    float a = lightA;
    col = uDarkColor.rgb * darkA + col * (1.0 - darkA);
    a = darkA + a * (1.0 - darkA);

    fragColor = vec4(col, a) * (clipMask * qt_Opacity);
}
