public float safePow(float x, float exponent) {
    return pow(max(x, exponent < 0.0 ? 1e-8 : 0.0), exponent);
}

public float safeAcos(float cosine) { return acos(clamp(cosine, -1.0, 1.0)); }

public float3 unitOr(float3 v, float3 fallback) {
    float squared = dot(v, v);
    return squared > 1e-12 ? v * rsqrt(squared) : fallback;
}
