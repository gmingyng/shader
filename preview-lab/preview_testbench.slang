import core.color.post_filter;
import core.color.tonemap;
import core.atmosphere.sky_model;
import core.atmosphere.aerial_fog;
import core.water.water_surface;
import core.common.color_space;
import core.common.probe;

uniform uint2 frameSize;
uniform int scene;       // 0 color, 1 sky, 2 water, 3 probes
uniform int phase;       // Noon, sunset, conjunction, midnight
uniform int diagnostic;
uniform float splitX;
uniform float timeSec;
uniform float exposureEV;
uniform float moonOffset;
uniform int toneMode;
uniform int customMask;  // Post, sky, fog, water
RWStructuredBuffer<float4> radiance;    // Linear HDR + bottom ray distance
RWStructuredBuffer<float4> geometry;    // Eye-relative xyz + liquid path length
RWStructuredBuffer<uint> pixels;

float groundHeight(int2 cell) {
    float2 p = float2(cell) + 0.5;
    // Eroded headlands and terraced tidal shelf, in one-metre square columns.
    float mainHill = 8.5 - 0.39 * length((p - float2(-12, 10)) * float2(1.05, 0.84));
    float spit = 3.0 - 0.32 * length((p - float2(-1, 8)) * float2(0.90, 1.3));
    float islet = 3.6 - 0.43 * length((p - float2(16, 33)) * float2(1.05, 1.4));
    float coast = max(max(mainHill, spit), islet);
    coast += 0.47 * sin(p.x * 0.43) + 0.37 * sin(p.y * 0.55);
    float ridges = -20;
    if (p.y > 42) {
        float ridge1 = 9.0 + 4.0 * sin(p.x * 0.13) + 2.6 * cos(p.x * 0.39)
                       - abs(p.y - 65.0) * 0.67;
        float ridge2 = 15.0 + 6.0 * sin(p.x * 0.085 + 2.0) + 2.9 * cos(p.x * 0.27)
                       - abs(p.y - 93.0) * 0.64;
        ridges = max(ridge1, ridge2);
    }
    return floor(max(-12.0, max(coast, ridges)));
}

struct Hit {
    float t;
    float3 normalWS;
    float3 albedo;
    float emission;
}

float grain(float2 p) {
    return frac(sin(dot(p, float2(12.9898, 78.233))) * 4375.5453);
}

Hit terrain(float3 origin, float3 dirWS) {
    Hit hit = {180.0, float3(0, 1, 0), 0, 0};
    int2 cell = int2(floor(origin.xz));
    float2 signXZ = float2(dirWS.x >= 0 ? 1 : -1, dirWS.z >= 0 ? 1 : -1);
    float2 stride = 1.0 / max(abs(dirWS.xz), 1e-6);
    float2 next = (signXZ * (float2(cell) - origin.xz) + max(signXZ, 0)) * stride;
    float enter = 0;
    float3 face = float3(0, 1, 0);
    for (int step = 0; step < 240 && enter < hit.t; ++step) {
        float h = groundHeight(cell);
        float top = dirWS.y < -1e-6 ? (h - origin.y) / dirWS.y : 1e8;
        bool side = origin.y + enter * dirWS.y <= h;
        if (side || (top >= enter && top <= min(next.x, next.y))) {
            hit.t = side ? enter : top;
            hit.normalWS = side ? face : float3(0, 1, 0);
            float3 p = origin + dirWS * hit.t;
            float salt = grain(float2(cell));
            float3 sand = float3(0.72, 0.55, 0.30);
            float3 stone = lerp(float3(0.28, 0.15, 0.10), float3(0.49, 0.26, 0.15), salt);
            float3 turf = lerp(float3(0.15, 0.29, 0.105), float3(0.29, 0.40, 0.13), salt);
            if (cell.y > 42) {
                stone = float3(0.20, 0.24, 0.27);
                turf = h > 15 ? float3(0.62, 0.68, 0.69) : float3(0.14, 0.22, 0.22);
            }
            hit.albedo = h < 2.0 ? sand : (side && p.y < h - 0.15 ? stone : turf);
            float texel = grain(floor(p.xz * 6 + p.y * float2(9, 15)));
            hit.albedo *= 0.86 + 0.16 * salt + 0.10 * texel;
            break;
        }
        if (next.x < next.y) {
            enter = next.x; next.x += stride.x; cell.x += int(signXZ.x);
            face = float3(-signXZ.x, 0, 0);
        } else {
            enter = next.y; next.y += stride.y; cell.y += int(signXZ.y);
            face = float3(0, 0, -signXZ.y);
        }
        if (origin.y + enter * dirWS.y > 26.0 && dirWS.y > 0) break;
    }
    return hit;
}

void box(inout Hit h, float3 eye, float3 ray, float3 base, float3 size, float3 albedo, float emission) {
    float3 invRay = (float3(ray.x >= 0 ? 1 : -1, ray.y >= 0 ? 1 : -1, ray.z >= 0 ? 1 : -1))
                    / max(abs(ray), 1e-6);
    float3 a = (base - eye) * invRay;
    float3 b = (base + size - eye) * invRay;
    float3 nearT = min(a, b);
    float3 farT = max(a, b);
    float t = max(nearT.x, max(nearT.y, nearT.z));
    if (t < 0.001 || t >= h.t || t > min(farT.x, min(farT.y, farT.z))) return;
    h.t = t;
    h.normalWS = nearT.x >= max(nearT.y, nearT.z) ? float3(-sign(ray.x), 0, 0) :
                 (nearT.y >= nearT.z ? float3(0, -sign(ray.y), 0) : float3(0, 0, -sign(ray.z)));
    h.albedo = albedo;
    h.emission = emission;
}

Hit coast(float3 eye, float3 ray) {
    Hit h = terrain(eye, ray);
    float3 chalk = float3(0.84, 0.76, 0.57);
    float3 vermilion = float3(0.58, 0.095, 0.055);
    float3 base = float3(-6, groundHeight(int2(-6, 7)) - 1, 7);
    box(h, eye, ray, base, float3(2, 5, 2), chalk, 0);
    box(h, eye, ray, base + float3(-0.04, 3, -0.04), float3(2.08, 1, 2.08), vermilion, 0);
    box(h, eye, ray, base + float3(-0.2, 5, -0.2), float3(2.4, 0.34, 2.4), vermilion, 0);
    box(h, eye, ray, base + float3(0.26, 5.34, 0.26), float3(1.48, 1, 1.48), float3(1, 0.59, 0.18), 14);
    box(h, eye, ray, base + float3(-0.1, 6.34, -0.1), float3(2.2, 0.4, 2.2), vermilion, 0);
    float3 lamp = float3(1, groundHeight(int2(1, 5)), 5);
    box(h, eye, ray, lamp, float3(1, 1, 1), float3(1, 0.42, 0.11), 10);
    for (int i = 0; i < 8; ++i) {
        int2 site = int2(-17 + (i * 5) % 12, 5 + (i * 7) % 15);
        float3 trunk = float3(site.x, groundHeight(site), site.y);
        box(h, eye, ray, trunk, float3(0.65, 2.5, 0.65), float3(0.22, 0.14, 0.075), 0);
        box(h, eye, ray, trunk + float3(-0.9, 2, -0.9), float3(2.5, 1.6, 2.5), float3(0.08, 0.24, 0.12), 0);
        box(h, eye, ray, trunk + float3(-0.4, 3.6, -0.4), float3(1.5, 0.8, 1.5), float3(0.14, 0.32, 0.15), 0);
    }
    return h;
}

float3 litSurface(Hit h, SkyContext sky, float3 posPWS, bool customSky, bool customFog) {
    float day = smoothstep(-0.1, 0.14, sky.sunDirWS.y);
    float gap = length(sky.sunDirWS - sky.moonDirWS);
    day *= lerp(0.065, 1.0, smoothstep(0.0, sky.sunRadius + sky.moonRadius, gap));
    float direct = max(dot(h.normalWS, sky.sunDirWS), 0.0);
    float3 lit = h.albedo * (0.045 + day * (0.32 + direct * 1.65) + h.emission);
    FogContext f = {lit, airLightHdr(sky, customSky), posPWS, 0.0065};
    return fogHdr(f, customFog);
}

[shader("compute")]
[numthreads(8, 8, 1)]
void sceneMain(uint3 id : SV_DispatchThreadID) {
    if (any(id.xy >= frameSize)) return;
    uint index = id.y * frameSize.x + id.x;
    float2 uv = (float2(id.xy) + 0.5) / float2(frameSize);
    bool chosen = scene == 1 || uv.x >= splitX;
    bool customSky = scene != 0 && chosen && (customMask & 2) != 0;
    bool customFog = (scene == 1 || scene == 3) && chosen && (customMask & 4) != 0;
    bool customWater = (scene == 2 || scene == 3) && chosen && (customMask & 8) != 0;
    float3 eye = scene == 2 ? float3(13, 3.7, -8) : float3(10, 7.3, -20);
    float3 target = scene == 2 ? float3(2.8, 0.15, 12) : float3(-0.5, 3.9, 12);
    if (scene == 1) target.y = 10.8;
    float3 forward = normalize(target - eye);
    float3 right = normalize(cross(float3(0, 1, 0), forward));
    float3 up = cross(forward, right);
    float2 film = (uv * 2 - 1) * float2(float(frameSize.x) / frameSize.y, -1);
    float3 ray = normalize(forward + (film.x * right + film.y * up) * 0.60);
    float elevation = phase == 1 ? 0.075 : (phase == 3 ? -0.42 : (phase == 2 ? 0.38 : 0.52));
    if (scene != 1) elevation = 0.32;
    float3 bearing = normalize(float3(forward.x, 0, forward.z) + right * 0.47);
    float3 sun = normalize(bearing + float3(0, elevation, 0));
    float3 moon = phase == 2 ? normalize(sun + right * moonOffset) :
                  (phase == 3 ? normalize(bearing + float3(0, 0.50, 0)) : -sun);
    SkyContext sky = {ray, sun, moon, timeSec, 0.038, 0.043};
    Hit solid = coast(eye, ray);
    float solidDepth = solid.t;
    float mainDepth = solidDepth;
    float3 hdr = skyHdr(sky, customSky);
    if (solidDepth < 180.0) hdr = litSurface(solid, sky, ray * solidDepth, customSky, customFog);
    float waterT = ray.y < -1e-5 ? -eye.y / ray.y : 1e8;
    float thickness = 0;
    if (waterT < solidDepth) {
        mainDepth = waterT;
        thickness = solidDepth - waterT;
        WaterContext water = {ray * waterT, float3(0, 1, 0), -ray, thickness, hdr, sky};
        float3 normalWS = waterNormal(water, customWater);
        float3 bentRay = refract(ray, normalWS, 1.0 / 1.333);
        float3 start = eye + water.posPWS + bentRay * 0.002;
        Hit bottom = terrain(start, bentRay);
        if (bottom.t < 180.0)
            water.refractedHdr = litSurface(bottom, sky, start - eye + bottom.t * bentRay, customSky, customFog);
        hdr = waterHdr(water, normalWS, customWater, customSky);
    }
    // A repeated range on each side makes both transfer curves directly comparable.
    if (scene == 0 && uv.y > 0.867) {
        float card = chosen ? (uv.x - splitX) / max(1.0 - splitX, 1e-5) : uv.x / max(splitX, 1e-5);
        hdr = exp2(lerp(-4.0, 6.0, card));
        if (uv.y > 0.941) {
            float3 hue = 0.12 + 2.4 * saturate(abs(frac(card + float3(0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0);
            hdr = lerp(float3(luminance(hue)), hue, saturate((uv.y - 0.941) / 0.059));
        }
    }
    if (diagnostic == 4 && uv.y > 0.79 && uv.y < 0.94) {
        if (uv.x > 0.08 && uv.x < 0.23) hdr.r = asfloat(0x7fc00000u);
        if (uv.x > 0.26 && uv.x < 0.41) hdr.g = -0.5;
        if (uv.x > 0.44 && uv.x < 0.59) hdr.b = asfloat(0x7f800000u);
    }
    radiance[index] = float4(hdr, solidDepth);
    geometry[index] = float4(ray * mainDepth, thickness);
}

[shader("compute")]
[numthreads(8, 8, 1)]
void displayMain(uint3 id : SV_DispatchThreadID) {
    if (any(id.xy >= frameSize)) return;
    uint index = id.y * frameSize.x + id.x;
    float2 uv = (float2(id.xy) + 0.5) / float2(frameSize);
    bool chosen = (scene == 0 || scene == 3) && uv.x >= splitX;
    float4 sample = radiance[index];
    float4 point = geometry[index];
    float3 bloom = 0;
    int2 lo = 0, hi = int2(frameSize) - 1;
    int boundary = int(ceil(splitX * frameSize.x - 0.5));
    if (scene == 0 || scene == 3) {
        if (chosen) lo.x = min(hi.x, boundary);
        else hi.x = max(0, boundary - 1);
    }
    for (int i = 0; i < 4; ++i) {
        int2 offset = int2((i & 1) != 0 ? 2 : -2, (i & 2) != 0 ? 2 : -2);
        int2 q = clamp(int2(id.xy) + offset, lo, hi);
        bloom += max(radiance[q.y * frameSize.x + q.x].rgb - 1, 0) * 0.25;
    }
    PostContext c = {sample.rgb, bloom, uv, exposureEV};
    float3 filtered = filterHdr(c, chosen && (customMask & 1) != 0);
    float3 display = linearToSrgb(mapHdr(filtered, chosen ? toneMode : 0));
    display = probe(diagnostic, display, sample.rgb, filtered, sample.a, point.w, point.xyz);
    if (diagnostic == 3 && sample.a >= 180 && point.w == 0) display = 0;
    uint3 rgb = uint3(round(saturate(display) * 255.0));
    pixels[index] = rgb.r | (rgb.g << 8) | (rgb.b << 16) | 0xff000000u;
}
