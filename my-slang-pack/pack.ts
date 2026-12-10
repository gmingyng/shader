import { PingPongBuffer } from "./pipeline/resources";

let settings: BuiltStreamingBuffer;

export function configureRenderer(renderer: RendererConfig): void {
    renderer.mergedHandDepth = true;
    renderer.ambientOcclusionLevel = 1;
    renderer.render.sun = renderer.render.moon = renderer.render.stars = false;
    renderer.render.horizon = renderer.render.clouds = renderer.render.vignette = false;
    // Shadow maps: enable renderer.shadow here, then register shadow object usages before stage 1.
}

export function configurePipeline(pipeline: PipelineConfig): void {
    const hdr = new PingPongBuffer(pipeline);
    settings = pipeline.createStreamingBuffer("labSettings", 32);
    pipeline.addTag(0, pipeline.createTag(new NamespacedId("lab:water"), new NamespacedId("minecraft:water")));

    // 1. Opaque geometry writes native depth and linear radiance. BASIC covers fallback usages.
    for (const [name, usage] of [
        ["base", Usage.BASIC], ["terrain", Usage.TERRAIN_SOLID], ["cutout", Usage.TERRAIN_CUTOUT],
        ["entity", Usage.ENTITY_SOLID], ["entityCutout", Usage.ENTITY_CUTOUT],
        ["hand", Usage.HAND], ["particles", Usage.PARTICLES], ["emissive", Usage.EMISSIVE],
    ] as const) {
        pipeline.createObjectShader(name, usage).location("passes/01_forward_opaque")
            .exportBool("emissive", name === "emissive").target(0, hdr.read).compile();
    }

    // 2. Finish the opaque background before any water fragments sample it.
    const beforeWater = pipeline.forStage(Stage.PRE_TRANSLUCENT);
    beforeWater.createComposite("skyFog").location("passes/02_sky_and_fog", "main")
        .target(0, hdr.write).compile();
    hdr.swap();
    beforeWater.copy(hdr.read, hdr.write, screenWidth, screenHeight);
    beforeWater.end();

    // 3. The sky/fog image stays frozen in B while translucent geometry blends into A.
    // SSR: attach a normal target at stage 1, then trace the frozen scene here.
    for (const [name, usage] of [
        ["coast", Usage.TERRAIN_TRANSLUCENT], ["glassEntity", Usage.ENTITY_TRANSLUCENT],
        ["glassBlock", Usage.BLOCK_ENTITY_TRANSLUCENT], ["glassHand", Usage.TRANSLUCENT_HAND],
        ["softParticles", Usage.PARTICLES_TRANSLUCENT], ["weather", Usage.WEATHER],
    ] as const) {
        pipeline.createObjectShader(name, usage).location("passes/03_forward_water")
            .exportBool("checkWaterTag", name === "coast")
            .blendFunc(0, Func.SRC_ALPHA, Func.ONE_MINUS_SRC_ALPHA, Func.ONE, Func.ONE_MINUS_SRC_ALPHA)
            .target(0, hdr.write).compile();
    }
    hdr.swap();

    // 4. A retains pre-tonemap HDR for diagnostics. B holds encoded RGB + filter health.
    const post = pipeline.forStage(Stage.POST_RENDER);
    post.createComposite("grade").location("passes/04_post_process", "main")
        .target(0, hdr.write).compile();
    post.end();
    // 5. Aperture supplies the fullscreen triangle for composites and the final combination.
    pipeline.createCombinationPass("passes/05_debug_probe").compile();
}

export function beginFrame(_state: WorldState): void {
    settings.setFloat(0, getFloatSetting("splitX"));
    settings.setInt(4, getIntSetting("debugMode"));
    settings.setInt(8, Number(getBoolSetting("customPost")));
    settings.setInt(12, getIntSetting("toneMode"));
    settings.setInt(16, Number(getBoolSetting("customSky")));
    settings.setInt(20, Number(getBoolSetting("customFog")));
    settings.setInt(24, Number(getBoolSetting("customWater")));
    settings.setFloat(28, getFloatSetting("exposureEV"));
    settings.uploadData();
}
