export class PingPongBuffer {
    read: BuiltTexture;
    write: BuiltTexture;

    constructor(pipeline: PipelineConfig) {
        const allocate = (name: string) => pipeline.createTexture(name)
            .width(screenWidth).height(screenHeight).format(Format.RGBA16F)
            .clear(true).clearColor(0, 0, 0, 0).build();
        this.read = allocate("canvasA");
        this.write = allocate("canvasB");
    }

    swap(): void {
        [this.read, this.write] = [this.write, this.read];
    }
}
