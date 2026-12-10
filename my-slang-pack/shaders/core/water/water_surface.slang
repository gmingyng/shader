import core.atmosphere.sky_model;
import core.common.math_utils;

public struct WaterContext {
    public float3 posPWS;
    public float3 normalWS;
    public float3 viewDirWS; // From surface to eye.
    public float waterDepth; // Path length through water in metres.
    public float3 refractedHdr;
    public SkyContext sky;
}

public interface IWaterModel {
    float3 normal(WaterContext c);
    float3 radiance(WaterContext c, float3 normalWS, bool customSky);
}

float3 dielectric(WaterContext c, float3 normalWS, bool customSky) {
    float3 transmission = exp(-float3(0.44, 0.13, 0.072) * max(c.waterDepth, 0.0));
    float3 underwater = lerp(float3(0.015, 0.14, 0.17), c.refractedHdr, transmission);
    float fresnel = 0.0204 + 0.9796 * safePow(1.0 - saturate(dot(c.viewDirWS, normalWS)), 5.0);
    c.sky.viewDirWS = reflect(-c.viewDirWS, normalWS);
    return lerp(underwater, skyHdr(c.sky, customSky), fresnel);
}

public struct BaselineWater : IWaterModel {
    public float3 normal(WaterContext c) { return c.normalWS; }
    public float3 radiance(WaterContext c, float3 normalWS, bool customSky) {
        return dielectric(c, normalWS, customSky);
    }
}

public struct CustomWater : IWaterModel {
    public float3 normal(WaterContext c) {
        // Starter wave slopes; replace these with your wave gradient.
        float2 p = c.posPWS.xz;
        float t = c.sky.timeSec;
        float2 slope = float2(0.08 * cos(1.6 * p.x + p.y + t),
                              0.065 * sin(2.1 * p.y - 0.7 * p.x + t));
        return unitOr(c.normalWS + float3(slope.x, 0, slope.y), c.normalWS);
    }
    public float3 radiance(WaterContext c, float3 normalWS, bool customSky) {
        return dielectric(c, normalWS, customSky);
    }
}

public float3 waterNormal(WaterContext c, bool custom) {
    return custom ? CustomWater().normal(c) : BaselineWater().normal(c);
}

public float3 waterHdr(WaterContext c, float3 normalWS, bool custom, bool customSky) {
    return custom ? CustomWater().radiance(c, normalWS, customSky)
                  : BaselineWater().radiance(c, normalWS, customSky);
}
