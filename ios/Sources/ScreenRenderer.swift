import Metal
import QuartzCore
import UIKit

/// Shows the emulator's frames with Metal and applies the chosen filter.
final class ScreenView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    private var metal: CAMetalLayer { layer as! CAMetalLayer }
    private let device = MTLCreateSystemDefaultDevice()
    private var commands: MTLCommandQueue?
    private var pipeline: MTLRenderPipelineState?
    private var texture: MTLTexture?
    var filter = 0 { didSet { dirty = true } }
    private var dirty = true
    private var shown: UInt64 = 0
    private(set) var frameSize = CGSize.zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .black
        guard let device = device else { return }
        metal.device = device
        metal.pixelFormat = .bgra8Unorm
        metal.framebufferOnly = true
        metal.presentsWithTransaction = false
        commands = device.makeCommandQueue()
        do {
            let library = try device.makeLibrary(source: Self.shader, options: nil)
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: "vertexMain")
            d.fragmentFunction = library.makeFunction(name: "fragmentMain")
            d.colorAttachments[0].pixelFormat = .bgra8Unorm
            pipeline = try device.makeRenderPipelineState(descriptor: d)
        } catch { print("[Metal] \(error)") }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let s = window?.screen.nativeScale ?? UIScreen.main.nativeScale
        contentScaleFactor = s
        let size = CGSize(width: max(1, (bounds.width * s).rounded()), height: max(1, (bounds.height * s).rounded()))
        if metal.drawableSize != size { metal.drawableSize = size }
        dirty = true
    }

    /// Returns true when the picture has changed its size
    func update() -> Bool {
        let n = jl_frame_number()
        guard n != shown || dirty, n > 0, let device = device else { return false }
        var resized = false
        if n != shown || texture == nil {
            var px: UnsafePointer<UInt32>?, w: Int32 = 0, h: Int32 = 0
            shown = jl_frame_lock(&px, &w, &h)
            if let px = px, w > 0, h > 0 {
                if texture == nil || texture!.width != Int(w) || texture!.height != Int(h) {
                    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: Int(w), height: Int(h), mipmapped: false)
                    d.usage = .shaderRead
                    texture = device.makeTexture(descriptor: d)
                    let size = CGSize(width: Int(w), height: Int(h))
                    resized = size != frameSize
                    frameSize = size
                }
                texture?.replace(region: MTLRegionMake2D(0, 0, Int(w), Int(h)), mipmapLevel: 0, withBytes: px, bytesPerRow: Int(w) * 4)
            }
            jl_frame_unlock()
        }
        draw()
        return resized
    }

    private func draw() {
        guard let texture = texture, let pipeline = pipeline, bounds.width > 1, let drawable = metal.nextDrawable(), let buffer = commands?.makeCommandBuffer() else { return }
        dirty = false
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let e = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        var u = SIMD4<Float>(Float(texture.width), Float(texture.height), Float(metal.drawableSize.width), Float(metal.drawableSize.height))
        var mode = Int32(filter)
        e.setRenderPipelineState(pipeline)
        e.setFragmentTexture(texture, index: 0)
        e.setFragmentBytes(&u, length: MemoryLayout.size(ofValue: u), index: 0)
        e.setFragmentBytes(&mode, length: 4, index: 1)
        e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        e.endEncoding()
        buffer.present(drawable)
        buffer.commit()
    }

    /// The last frame without scaling and filters
    static func snapshot() -> UIImage? {
        var px: UnsafePointer<UInt32>?, w: Int32 = 0, h: Int32 = 0
        let n = jl_frame_lock(&px, &w, &h)
        defer { jl_frame_unlock() }
        guard n > 0, let px = px, w > 0, h > 0 else { return nil }
        return image(px, Int(w), Int(h), .noneSkipFirst)
    }
    static func image(_ px: UnsafePointer<UInt32>, _ w: Int, _ h: Int, _ alpha: CGImageAlphaInfo) -> UIImage? {
        guard let p = CGDataProvider(data: Data(bytes: px, count: w * h * 4) as CFData),
              let i = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGBitmapInfo(rawValue: alpha.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: p, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { return nil }
        return UIImage(cgImage: i)
    }

    /// Compiled at run time, so the build does not depend on the separate Metal toolchain.
    private static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct V { float4 position [[position]]; float2 uv; };
    vertex V vertexMain(uint id [[vertex_id]]) {
        float2 p = float2(id & 1, id >> 1);
        V v; v.position = float4(p.x * 2 - 1, 1 - p.y * 2, 0, 1); v.uv = p; return v;
    }
    constexpr sampler nearestS(filter::nearest, address::clamp_to_edge);
    constexpr sampler linearS(filter::linear, address::clamp_to_edge);
    // Pixels keep their shape; only their borders are blended, over one screen pixel
    static float4 sharp(texture2d<float> t, float2 uv, float2 src, float2 dst) {
        float2 p = uv * src, scale = max(dst / src, 1.0);
        float2 centre = floor(p) + 0.5, d = p - centre, half_ = 0.5 - 0.5 / scale;
        float2 q = centre + clamp(d - clamp(d, -half_, half_), -0.5, 0.5) * scale;
        return t.sample(linearS, q / src);
    }
    static float4 at(texture2d<float> t, int2 p) { return t.read(uint2(clamp(p, int2(0), int2(t.get_width() - 1, t.get_height() - 1)))); }
    static bool same(float4 a, float4 b) { return all(abs(a.rgb - b.rgb) < 0.01); }
    static float4 scale2x(texture2d<float> t, float2 uv, float2 src) {
        float2 p = uv * src; int2 i = int2(p); float2 f = fract(p);
        float4 e = at(t, i), b = at(t, i + int2(0, -1)), d = at(t, i + int2(-1, 0)), r = at(t, i + int2(1, 0)), h = at(t, i + int2(0, 1));
        if (same(b, h) || same(d, r)) return e;
        float4 v = f.y < 0.5 ? b : h, s = f.x < 0.5 ? d : r;
        return same(v, s) ? s : e;
    }
    fragment float4 fragmentMain(V in [[stage_in]], texture2d<float> t [[texture(0)]], constant float4 &size [[buffer(0)]], constant int &mode [[buffer(1)]]) {
        float2 src = size.xy, dst = size.zw;
        float4 c;
        if (mode == 1) c = t.sample(linearS, in.uv);
        else if (mode == 2) c = sharp(t, in.uv, src, dst);
        else if (mode == 3) {
            c = sharp(t, in.uv, src, dst);
            float2 f = abs(fract(in.uv * src) - 0.5) * 2;
            float grid = 1 - 0.22 * max(smoothstep(0.7, 1.0, f.x), smoothstep(0.7, 1.0, f.y));
            c.rgb = c.rgb * grid * 1.05;
        } else if (mode == 4) {
            c = t.sample(linearS, in.uv);
            float line = sin(in.uv.y * src.y * 6.2831853) * 0.5 + 0.5;
            float3 mask = float3(1); int column = int(in.position.x) % 3; mask[column] = 1.12; mask[(column + 1) % 3] = 0.94;
            float2 e = in.uv * 2 - 1;
            c.rgb = c.rgb * mix(0.72, 1.12, line) * mask * (1 - 0.16 * dot(e * e, e * e));
        } else if (mode == 5) c = scale2x(t, in.uv, src);
        else c = t.sample(nearestS, in.uv);
        return float4(c.rgb, 1);
    }
    """
}
