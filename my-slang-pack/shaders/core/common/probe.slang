import core.common.color_space;

public float3 probe(int mode, float3 display, float3 hdr, float3 filtered,
                    float solidMetres, float waterMetres, float3 posPWS) {
    if (mode == 1) {
        float y = luminance(hdr);
        return y > 1.0 ? lerp(float3(1, 0.17, 0.025), float3(1, 1, 0.15), saturate(log2(y) / 5.0))
                       : min(y, 1.0) * 0.22;
    }
    if (mode == 2) return float3(1.0 - exp(-solidMetres / 65.0),
                                 1.0 - exp(-waterMetres / 4.0), 0);
    if (mode == 3) return frac(posPWS);
    if (mode == 4) {
        if (any(isnan(hdr)) || any(isinf(hdr)) || any(isnan(filtered)) || any(isinf(filtered))
            || any(isnan(display)) || any(isinf(display))) return float3(1, 0, 1);
        if (any(hdr < 0) || any(filtered < 0) || any(display < 0)) return float3(0, 1, 1);
    }
    return display;
}
