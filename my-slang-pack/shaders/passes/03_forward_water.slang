import bridge.aperture_acl;
import bridge.spaces;
import core.atmosphere.sky_model;
import core.atmosphere.aerial_fog;
import core.water.water_surface;

extern static const bool checkWaterTag = true;
struct Varyings {
    float4 clip : SV_Position;
    float2 uv;
    float2 light;
    float4 tint;
    float3 normalWS;
    nointerpolation uint water;
}

[shader("vertex")]
Varyings vertexMain(Vertex v) {
    Varyings o = {clipPosition(v), v.uv(), v.light(), vertexTint(v),
                  surfaceNormalWS(v), uint(checkWaterTag && isWater(v))};
    return o;
}

[shader("fragment")]
float4 fragmentMain(Varyings i) : SV_Target0 {
    float2 uv = i.clip.xy / screenSize();
    bool right = selected(uv);
    bool customSky = right && labSettings.customSky != 0;
    // The depth attachment is live here. SV_Position.z is this fragment's main depth.
    float3 posPWS = toPWS(reconstructVS(uv, i.clip.z));
    SkyContext sky = skyContext(posPWS);
    if (i.water == 0) {
        float4 c = material(i.uv, i.light, i.tint);
        FogContext fog = {c.rgb, airLightHdr(sky, customSky), posPWS, density()};
        return float4(fogHdr(fog, right && labSettings.customFog != 0), c.a);
    }

    int2 p = int2(i.clip.xy);
    float3 bottomVS = reconstructVS(uv, solidDepthTex[p]);
    float thickness = max(0.0, length(bottomVS) - length(posPWS));
    float3 viewDirWS = -normalize(posPWS);
    float3 normalWS = normalize(i.normalWS);
    normalWS = faceforward(normalWS, -viewDirWS, normalWS);
    WaterContext w = {posPWS, normalWS, viewDirWS, thickness, canvasB[p].rgb, sky};
    bool custom = right && labSettings.customWater != 0;
    normalWS = waterNormal(w, custom);
    float3 transmitted = refract(-viewDirWS, normalWS, 1.0 / 1.333);
    float2 bentUV = projectPWS(posPWS + transmitted * min(thickness, 8.0));
    int2 q = samplePixel(bentUV, right);
    // Reject foreground silhouettes. The offset fetch uses the frozen, fogged background.
    if (solidDepthTex[q] > i.clip.z) w.refractedHdr = canvasB[q].rgb;
    return float4(waterHdr(w, normalWS, custom, customSky), 1);
}
