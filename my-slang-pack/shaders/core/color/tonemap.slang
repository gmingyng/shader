public interface ITonemapper { float3 map(float3 hdr); }

public struct LinearClamp : ITonemapper {
    public float3 map(float3 hdr) { return saturate(hdr); }
}

public struct BaselineReinhard : ITonemapper {
    public float3 map(float3 hdr) {
        float3 x = max(hdr, 0.0);
        return x / (1.0 + x);
    }
}

public struct CustomFilmic : ITonemapper {
    public float3 map(float3 hdr) {
        // Example shoulder; replace this method for the filmic slice.
        float3 x = max(0.0, hdr);
        return saturate(x * (1.0 + x / 16.0) / (1.0 + x));
    }
}

public float3 mapHdr(float3 hdr, int mode) {
    if (mode == 2) return LinearClamp().map(hdr);
    return mode == 1 ? CustomFilmic().map(hdr) : BaselineReinhard().map(hdr);
}
