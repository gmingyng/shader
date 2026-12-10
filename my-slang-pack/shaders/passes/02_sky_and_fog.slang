import bridge.aperture_acl;
import bridge.spaces;
import core.atmosphere.sky_model;
import core.atmosphere.aerial_fog;

[shader("fragment")]
float4 main(float2 pixel : SV_Position) : SV_Target0 {
    int2 p = int2(pixel);
    float2 uv = pixel / screenSize();
    float z = solidDepthTex[p];
    float3 posPWS = toPWS(reconstructVS(uv, z));
    bool right = selected(uv);
    SkyContext sky = skyContext(posPWS);
    bool customSky = right && labSettings.customSky != 0;
    if (z >= 1.0) return float4(skyHdr(sky, customSky), 1);
    float3 air = airLightHdr(sky, customSky);
    FogContext fog = {canvasA[p].rgb, air, posPWS, density()};
    return float4(fogHdr(fog, right && labSettings.customFog != 0), 1);
}
