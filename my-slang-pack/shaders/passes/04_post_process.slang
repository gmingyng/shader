import bridge.aperture_acl;
import core.color.post_filter;
import core.color.tonemap;
import core.common.color_space;

[shader("fragment")]
float4 main(float2 pixel : SV_Position) : SV_Target0 {
    float2 uv = pixel / screenSize();
    bool right = selected(uv);
    float3 hdr = canvasA[int2(pixel)].rgb;
    float3 bloom = 0;
    for (int i = 0; i < 4; ++i) {
        float2 offset = float2((i & 1) != 0 ? 2 : -2, (i & 2) != 0 ? 2 : -2);
        bloom += max(canvasA[samplePixel(uv + offset / screenSize(), right)].rgb - 1.0, 0.0) * 0.25;
    }
    PostContext c = {hdr, bloom, uv, labSettings.exposureEV};
    float3 filtered = filterHdr(c, right && labSettings.customPost != 0);
    float3 display = linearToSrgb(mapHdr(filtered, right ? labSettings.toneMode : 0));
    // Keep a signed health flag through tone mapping, which can conceal bad values.
    float flag = any(isnan(filtered)) || any(isinf(filtered)) ? 2 : (any(filtered < 0) ? -1 : 0);
    return float4(display, flag);
}
