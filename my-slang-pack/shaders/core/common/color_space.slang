float decodeChannel(float c) {
    return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4);
}

float encodeChannel(float c) {
    return c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1.0 / 2.4) - 0.055;
}

public float3 srgbToLinear(float3 c) {
    return float3(decodeChannel(c.r), decodeChannel(c.g), decodeChannel(c.b));
}

public float3 linearToSrgb(float3 c) {
    return float3(encodeChannel(c.r), encodeChannel(c.g), encodeChannel(c.b));
}

public float luminance(float3 hdr) { return dot(hdr, float3(0.2126, 0.7152, 0.0722)); }
