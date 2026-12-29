#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform ShaderUniforms {
    mat4 qt_Matrix;
    float qt_Opacity;
    float phase;
    vec2 panelSize;
    float darkMode;
    float cornerRadius;
} u;

float gaussian(float value, float center, float width) {
    float x = (value - center) / max(width, 0.0001);
    return exp(-x * x);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = uv * max(u.panelSize, vec2(1.0));
    float topRim = exp(-p.y * 0.29);
    float leftRim = exp(-p.x * 0.24);
    float rightRim = exp(-(u.panelSize.x - p.x) * 0.22);
    float bottomRim = exp(-(u.panelSize.y - p.y) * 0.18);
    float glint = gaussian(uv.x, 0.25 + 0.11 * sin(u.phase), 0.18) * gaussian(p.y, 3.2, 10.0);
    float broadSheen = gaussian(uv.x - uv.y * 0.22, 0.28 + 0.045 * sin(u.phase * 0.7), 0.11);
    float bokeh = gaussian(uv.x, 0.75, 0.23) * gaussian(uv.y, 0.12, 0.23);
    float alpha = 0.13 * topRim + 0.08 * leftRim + 0.09 * rightRim +
                  0.05 * bottomRim + 0.24 * glint + 0.055 * broadSheen + 0.035 * bokeh;
    alpha *= mix(1.0, 0.67, u.darkMode);
    vec3 tint = mix(vec3(0.98, 1.00, 1.00), vec3(0.77, 0.93, 1.00), u.darkMode);
    vec2 halfSize = u.panelSize * 0.5;
    float r = min(u.cornerRadius, min(halfSize.x, halfSize.y));
    vec2 d = abs(p - halfSize) - halfSize + vec2(r);
    float dist = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - r;
    float mask = 1.0 - smoothstep(-1.0, 0.5, dist);
    float a = clamp(alpha, 0.0, 0.55) * u.qt_Opacity * mask;
    fragColor = vec4(tint * a, a);
}
