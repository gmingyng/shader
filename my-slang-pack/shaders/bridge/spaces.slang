import bridge.aperture_acl;
import core.atmosphere.sky_model;
import core.common.math_utils;

public float4 clipPosition(Vertex v) {
    return mul(v.projectionMatrix(), mul(v.viewMatrix(), v.pos()));
}

public float3 reconstructVS(float2 uv, float deviceDepth) {
    float3 uvNDC = float3(uv, deviceDepth) * 2.0 - 1.0;
    float4 p = mul(ap.camera.projectionInv, float4(uvNDC, 1.0));
    return p.xyz / max(p.w, 1e-7);
}

public float3 toPWS(float3 posVS) {
    return mul((float3x3)ap.camera.viewInv, posVS);
}

public float3 surfaceNormalWS(Vertex v) {
    if (let n = v.normal()) return unitOr(toPWS(mul(v.normalMatrix(), n)), float3(0, 1, 0));
    return float3(0, 1, 0);
}

public float2 projectPWS(float3 posPWS) {
    float3 posVS = mul((float3x3)ap.camera.view, posPWS);
    float4 p = mul(ap.camera.projection, float4(posVS, 1));
    return p.xy / max(p.w, 1e-7) * 0.5 + 0.5;
}

public SkyContext skyContext(float3 dirWS) {
    SkyContext c = {unitOr(dirWS, float3(0, 1, 0)), normalize(toPWS(sunVS())),
                    normalize(toPWS(moonVS())), elapsed(), 0.036, 0.039};
    return c;
}
