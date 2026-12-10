__exported import aperture;
import core.common.color_space;

public struct LabSettings {
    public float splitX;
    public int debugMode;
    public int customPost;
    public int toneMode;
    public int customSky;
    public int customFog;
    public int customWater;
    public float exposureEV;
}
public ConstantBuffer<LabSettings> labSettings;
public Sampler2D<float> solidDepthTex;
public Sampler2D<float> mainDepthTex;
public Sampler2D canvasA;
public Sampler2D canvasB;

public float2 screenSize() { return float2(ap.game.screenSize); }
public float elapsed() { return ap.time.elapsed; }
public float3 sunVS() { return ap.celestial.sunPosition; }
public float3 moonVS() { return ap.celestial.moonPosition; }
public float density() { return 1.2 / max(float(ap.world.renderDistance), 16.0); }
public bool selected(float2 uv) { return uv.x >= labSettings.splitX; }

public int2 samplePixel(float2 uv, bool right) {
    int2 size = int2(screenSize());
    int boundary = int(ceil(labSettings.splitX * size.x - 0.5));
    int lo = right ? min(boundary, size.x - 1) : 0;
    int hi = right ? size.x - 1 : max(0, boundary - 1);
    return clamp(int2(uv * size), int2(lo, 0), int2(hi, size.y - 1));
}

public float4 vertexTint(Vertex v) {
    float4 color = v.color();
    if (let overlay = v.overlayColor()) color.rgb = lerp(color.rgb, overlay.rgb, overlay.a);
    return color;
}

public bool isWater(Vertex v) {
    if (let id = v.blockId()) return (ap.blocks[id].tags & 1u) != 0u;
    return false;
}

public float4 material(float2 uv, float2 light, float4 tint) {
    float4 rgba = albedoTex.Sample(uv) * tint;
    iris_discardIfNeeded(rgba);
    return float4(srgbToLinear(rgba.rgb * lightmap.Sample(light).rgb), rgba.a);
}
