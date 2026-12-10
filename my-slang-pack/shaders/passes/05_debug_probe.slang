import bridge.aperture_acl;
import bridge.spaces;
import core.common.probe;

[shader("fragment")]
float4 main(float2 pixel : SV_Position) : SV_Target0 {
    int2 p = int2(pixel);
    float2 uv = pixel / screenSize();
    float4 output = canvasB[p];
    float3 hdr = canvasA[p].rgb;
    float solid = length(reconstructVS(uv, solidDepthTex[p]));
    float3 posPWS = toPWS(reconstructVS(uv, mainDepthTex[p]));
    float3 health = output.a == 2 ? asfloat(0x7fc00000u) : output.a;
    float3 color = probe(labSettings.debugMode, output.rgb, hdr, health, solid,
                         max(0.0, solid - length(posPWS)), posPWS);
    if (labSettings.debugMode == 3 && mainDepthTex[p] >= 1.0) color = 0;
    return float4(color, 1);
}
