// pipeline/resources.ts
var PingPongBuffer = class {
  constructor(pipeline) {
    const allocate = (name) => pipeline.createTexture(name).width(screenWidth).height(screenHeight).format(Format.RGBA16F).clear(true).clearColor(0, 0, 0, 0).build();
    this.read = allocate("canvasA");
    this.write = allocate("canvasB");
  }
  swap() {
    [this.read, this.write] = [this.write, this.read];
  }
};

// pack.ts
var settings;
function configureRenderer(renderer) {
  renderer.mergedHandDepth = true;
  renderer.ambientOcclusionLevel = 1;
  renderer.render.sun = renderer.render.moon = renderer.render.stars = false;
  renderer.render.horizon = renderer.render.clouds = renderer.render.vignette = false;
}
function configurePipeline(pipeline) {
  const hdr = new PingPongBuffer(pipeline);
  settings = pipeline.createStreamingBuffer("labSettings", 32);
  pipeline.addTag(0, pipeline.createTag(new NamespacedId("lab:water"), new NamespacedId("minecraft:water")));
  for (const [name, usage] of [
    ["base", Usage.BASIC],
    ["terrain", Usage.TERRAIN_SOLID],
    ["cutout", Usage.TERRAIN_CUTOUT],
    ["entity", Usage.ENTITY_SOLID],
    ["entityCutout", Usage.ENTITY_CUTOUT],
    ["hand", Usage.HAND],
    ["particles", Usage.PARTICLES],
    ["emissive", Usage.EMISSIVE]
  ]) {
    pipeline.createObjectShader(name, usage).location("passes/01_forward_opaque").exportBool("emissive", name === "emissive").target(0, hdr.read).compile();
  }
  const beforeWater = pipeline.forStage(Stage.PRE_TRANSLUCENT);
  beforeWater.createComposite("skyFog").location("passes/02_sky_and_fog", "main").target(0, hdr.write).compile();
  hdr.swap();
  beforeWater.copy(hdr.read, hdr.write, screenWidth, screenHeight);
  beforeWater.end();
  for (const [name, usage] of [
    ["coast", Usage.TERRAIN_TRANSLUCENT],
    ["glassEntity", Usage.ENTITY_TRANSLUCENT],
    ["glassBlock", Usage.BLOCK_ENTITY_TRANSLUCENT],
    ["glassHand", Usage.TRANSLUCENT_HAND],
    ["softParticles", Usage.PARTICLES_TRANSLUCENT],
    ["weather", Usage.WEATHER]
  ]) {
    pipeline.createObjectShader(name, usage).location("passes/03_forward_water").exportBool("checkWaterTag", name === "coast").blendFunc(0, Func.SRC_ALPHA, Func.ONE_MINUS_SRC_ALPHA, Func.ONE, Func.ONE_MINUS_SRC_ALPHA).target(0, hdr.write).compile();
  }
  hdr.swap();
  const post = pipeline.forStage(Stage.POST_RENDER);
  post.createComposite("grade").location("passes/04_post_process", "main").target(0, hdr.write).compile();
  post.end();
  pipeline.createCombinationPass("passes/05_debug_probe").compile();
}
function beginFrame(_state) {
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
export {
  beginFrame,
  configurePipeline,
  configureRenderer
};
