import core.common.math_utils;

public struct SkyContext {
    public float3 viewDirWS; // From eye toward the sky.
    public float3 sunDirWS;
    public float3 moonDirWS;
    public float timeSec;
    public float sunRadius; // Angular radii in radians.
    public float moonRadius;
}

public interface ISkyModel { float3 radiance(SkyContext c); }

public struct BaselineSky : ISkyModel {
    public float3 radiance(SkyContext c) {
        float day = smoothstep(-0.16, 0.12, c.sunDirWS.y);
        float dusk = exp(-9.0 * abs(c.sunDirWS.y));
        float sunAngle = safeAcos(dot(c.viewDirWS, c.sunDirWS));
        float moonAngle = safeAcos(dot(c.viewDirWS, c.moonDirWS));
        float separation = safeAcos(dot(c.sunDirWS, c.moonDirWS));
        float alignment = 1.0 - smoothstep(abs(c.moonRadius - c.sunRadius),
                                            c.sunRadius + c.moonRadius, separation);
        float sun = 1.0 - smoothstep(c.sunRadius * 0.92, c.sunRadius, sunAngle);
        float moon = 1.0 - smoothstep(c.moonRadius * 0.94, c.moonRadius, moonAngle);
        float3 horizon = lerp(float3(0.46, 0.66, 0.80), float3(1.6, 0.45, 0.12), dusk);
        float3 zenith = lerp(float3(0.085, 0.33, 0.72), float3(0.18, 0.15, 0.34), dusk);
        float3 sky = lerp(horizon, zenith, sqrt(saturate(c.viewDirWS.y)));
        float3 night = float3(0.004, 0.009, 0.025);
        float3 cell = floor(c.viewDirWS * 490.0);
        float star = frac(sin(dot(cell, float3(17.13, 53.71, 31.47))) * 4321.1);
        night += (1.0 - day) * smoothstep(0.9984, 1.0, star) * saturate(c.viewDirWS.y * 8.0);
        sky = lerp(night, sky, day * (1.0 - 0.96 * alignment));
        sky += float3(1.0, 0.73, 0.44) * exp(-sunAngle * 12.0) * 0.65 * day;
        sky = lerp(sky, lerp(float3(0.85, 0.89, 1.0), night, alignment), moon);
        sky += float3(24.0, 20.0, 16.5) * sun * (1.0 - moon) * day;
        sky += alignment * exp(-abs(sunAngle - c.moonRadius) * 150.0) * float3(2.1, 1.7, 1.3);
        return sky;
    }
}

public struct CustomSky : ISkyModel {
    public float3 radiance(SkyContext c) {
        // Insert scattering and orbital occlusion here.
        return BaselineSky().radiance(c);
    }
}

public float3 skyHdr(SkyContext c, bool custom) {
    return custom ? CustomSky().radiance(c) : BaselineSky().radiance(c);
}

// Side-lit horizon radiance excludes the direct solar disc from the fog source.
public float3 airLightHdr(SkyContext c, bool custom) {
    c.viewDirWS = normalize(float3(-c.sunDirWS.z, 0.11, c.sunDirWS.x));
    return skyHdr(c, custom);
}
