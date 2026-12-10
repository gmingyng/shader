public struct PostContext {
    public float3 hdr;
    public float3 bloomHdr; // Average of bright neighbours, linear radiance.
    public float2 uv;
    public float exposureEV;
}

public interface IPostFilter { float3 apply(PostContext c); }

public struct BaselinePost : IPostFilter {
    public float3 apply(PostContext c) { return c.hdr * exp2(c.exposureEV); }
}

public struct CustomPost : IPostFilter {
    public float3 apply(PostContext c) {
        // Replace this example vignette and highlight gather in the post slice.
        float2 p = c.uv * 2.0 - 1.0;
        return (c.hdr + 0.09 * c.bloomHdr) * exp2(c.exposureEV) * (1.0 - 0.12 * dot(p, p));
    }
}

public float3 filterHdr(PostContext c, bool custom) {
    return custom ? CustomPost().apply(c) : BaselinePost().apply(c);
}
