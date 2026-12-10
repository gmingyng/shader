export function setupOptions(): BuiltPage {
    const stops = Array.from({ length: 101 }, (_, i) => i / 100);
    return new Page("MAIN")
        .add(asFloat("splitX", ...stops).needsReload(false).build(0.5))
        .add(asInt("debugMode", 0, 1, 2, 3, 4).needsReload(false).build(0))
        .add(asFloat("exposureEV", -4, -3, -2, -1, 0, 1, 2, 3, 4, 5, 6).needsReload(false).build(0))
        .add(asBool("customPost", true, false))
        .add(asInt("toneMode", 0, 1, 2).needsReload(false).build(1))
        .add(asBool("customSky", true, false))
        .add(asBool("customFog", true, false))
        .add(asBool("customWater", true, false))
        .build();
}
