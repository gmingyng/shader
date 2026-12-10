public struct FogContext {
    public float3 surfaceHdr;
    public float3 airHdr;
    public float3 posPWS;
    public float density; // Inverse metres.
}

public interface IFogModel { float3 apply(FogContext c); }

public struct BaselineFog : IFogModel {
    public float3 apply(FogContext c) {
        float transmittance = exp(-max(0.0, c.density) * length(c.posPWS));
        return lerp(c.airHdr, c.surfaceHdr, transmittance);
    }
}

public struct CustomFog : IFogModel {
    public float3 apply(FogContext c) {
        // Insert altitude-dependent aerial perspective here.
        return BaselineFog().apply(c);
    }
}

public float3 fogHdr(FogContext c, bool custom) {
    return custom ? CustomFog().apply(c) : BaselineFog().apply(c);
}
