import SwiftUI
import AVFoundation

struct Scanner: UIViewRepresentable {
    let torch: Bool
    let onCode: (String) -> Void
    let onDenied: () -> Void

    func makeUIView(context: Context) -> ScannerView {
        let view = ScannerView()
        view.onDenied = onDenied
        view.requestCamera()
        return view
    }

    func updateUIView(_ view: ScannerView, context: Context) {
        view.onCode = onCode
        view.setTorch(torch)
    }
}

final class ScannerView: UIView, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    var onDenied: (() -> Void)?
    private let session = AVCaptureSession()
    private let output = AVCaptureMetadataOutput()
    private let queue = DispatchQueue(label: "camera")
    private let preview = AVCaptureVideoPreviewLayer()
    private let frameLayer = CAShapeLayer()

    private var camera: AVCaptureDevice?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        preview.session = session
        preview.videoGravity = .resizeAspectFill
        layer.addSublayer(preview)
        frameLayer.strokeColor = UIColor.systemYellow.cgColor
        frameLayer.lineCap = .round
        frameLayer.fillColor = nil
        frameLayer.lineWidth = 4
        layer.addSublayer(frameLayer)
    }

    func requestCamera() {
        AVCaptureDevice.requestAccess(for: .video) { ok in
            if ok {
                self.queue.async { self.setup() }
            } else {
                DispatchQueue.main.async { self.onDenied?() }
            }
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input), session.canAddOutput(output) else { return }
        session.beginConfiguration()
        session.sessionPreset = .hd1920x1080
        session.addInput(input)
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.ean8, .ean13, .upce, .code128, .code39, .code93,
                                      .itf14, .interleaved2of5, .codabar]
        session.commitConfiguration()
        session.startRunning()
        // Szybsze łapanie ostrości z bliska i lekki zoom dla małych kodów
        if (try? device.lockForConfiguration()) != nil {
            if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
            if device.isAutoFocusRangeRestrictionSupported { device.autoFocusRangeRestriction = .near }
            device.videoZoomFactor = min(1.8, device.activeFormat.videoMaxZoomFactor)
            device.unlockForConfiguration()
        }
        DispatchQueue.main.async { self.camera = device }
        DispatchQueue.main.async { self.setNeedsLayout() }
    }

    func setTorch(_ on: Bool) {
        let mode: AVCaptureDevice.TorchMode = on ? .on : .off
        guard let device = camera, device.hasTorch, device.torchMode != mode,
              (try? device.lockForConfiguration()) != nil else { return }
        device.torchMode = mode
        device.unlockForConfiguration()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        preview.frame = bounds
        let w = bounds.width * 0.8
        let r = CGRect(x: (bounds.width - w) / 2, y: (bounds.height - w * 0.7) / 2,
                       width: w, height: w * 0.7)
        // zaokrąglone narożniki, jak w skanerze w Aparacie
        let p = UIBezierPath()
        let radius: CGFloat = 24, arm: CGFloat = 16
        for (x, sx) in [(r.minX, CGFloat(1)), (r.maxX, CGFloat(-1))] {
            for (y, sy) in [(r.minY, CGFloat(1)), (r.maxY, CGFloat(-1))] {
                p.move(to: CGPoint(x: x + sx * (radius + arm), y: y))
                p.addLine(to: CGPoint(x: x + sx * radius, y: y))
                p.addQuadCurve(to: CGPoint(x: x, y: y + sy * radius), controlPoint: CGPoint(x: x, y: y))
                p.addLine(to: CGPoint(x: x, y: y + sy * (radius + arm)))
            }
        }
        frameLayer.path = p.cgPath
        if session.isRunning {
            output.rectOfInterest = preview.metadataOutputRectConverted(fromLayerRect: r.insetBy(dx: -bounds.width * 0.1, dy: -r.height * 0.25))
        }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard let obj = objects.first as? AVMetadataMachineReadableCodeObject,
              var code = obj.stringValue else { return }
        // iPhone czyta UPC-A jako EAN-13 z zerem na początku
        if obj.type == .ean13 && code.hasPrefix("0") { code.removeFirst() }
        onCode?(code)
    }
}
