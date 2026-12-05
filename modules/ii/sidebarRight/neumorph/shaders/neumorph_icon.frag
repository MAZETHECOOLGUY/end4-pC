#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 uTintColor;
    float uTintStrength;
    float uLightMode;
    float uBrightness;
};

layout(binding = 1) uniform sampler2D uSource;

void main() {
    vec4 tex = texture(uSource, qt_TexCoord0);
    if (tex.a <= 0.002) {
        fragColor = vec4(0.0);
        return;
    }

    // Un-premultiply for clean tonal adjustment
    vec3 c = tex.rgb / max(tex.a, 0.0001);
    float lum = dot(c, vec3(0.299, 0.587, 0.114));

    // In light mode, remap dark graphite clay highlights/midtones to soft light clay
    // while keeping contact shadows dark and natural
    vec3 darkTone = c;
    // Detect contact shadow (very dark low-lum pixels) vs raised clay body (lum > 0.14)
    float bodyMask = smoothstep(0.08, 0.22, lum);
    vec3 lightBody = mix(vec3(0.76), vec3(0.99), clamp((lum - 0.16) / 0.36, 0.0, 1.0));
    vec3 lightTone = mix(c * 0.55, lightBody, bodyMask);

    vec3 baseCol = mix(darkTone, lightTone, uLightMode);

    // Apply wallpaper/accent tint selectively to the clay body (not the drop shadow)
    vec3 tinted = mix(baseCol, uTintColor.rgb * (0.55 + 0.85 * clamp(lum * 2.1, 0.0, 1.0)), uTintStrength * bodyMask);
    tinted = clamp(tinted + vec3(uBrightness * bodyMask), 0.0, 1.0);

    // Soften drop shadow slightly in light mode so it matches reference clay aesthetic
    float outAlpha = tex.a * mix(1.0, mix(0.32, 1.0, bodyMask), uLightMode);

    fragColor = vec4(tinted * outAlpha, outAlpha) * qt_Opacity;
}
