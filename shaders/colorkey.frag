#version 440
// Pixels in the terminal's background color (keyColor) become transparent;
// a rectangle under the terminal gives the opacity.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 keyColor;
    float tolerance;
};
layout(binding = 1) uniform sampler2D source;
void main() {
    vec4 c = texture(source, qt_TexCoord0);
    float keep = step(tolerance, distance(c.rgb, keyColor.rgb));
    fragColor = c * keep * qt_Opacity;
}
