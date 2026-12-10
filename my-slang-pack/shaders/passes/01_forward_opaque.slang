import bridge.aperture_acl;
import bridge.spaces;

extern static const bool emissive = false;
struct Varyings {
    float4 clip : SV_Position;
    float2 uv;
    float2 light;
    float4 tint;
}

[shader("vertex")]
Varyings vertexMain(Vertex v) {
    Varyings o = {clipPosition(v), v.uv(), v.light(), vertexTint(v)};
    return o;
}

[shader("fragment")]
float4 fragmentMain(Varyings i) : SV_Target0 {
    float4 c = material(i.uv, i.light, i.tint);
    if (emissive) c.rgb *= 8.0;
    return c;
}
