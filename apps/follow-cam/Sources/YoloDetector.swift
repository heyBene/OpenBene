import CoreML
import Foundation
import Vision

/// Offline YOLO11n detector, same weights the navigation app ships, with the
/// class filter made a parameter so dog and cat follow use the same model.
/// One serialised instance; callers hand it one frame at a time.
final class YoloDetector {
    static let modelName = "yolo11n"

    private var model: VNCoreMLModel?

    /// Returns every recognised object whose top label matches `target`.
    func detect(
        _ image: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        target: TargetClass
    ) throws -> [VNRecognizedObjectObservation] {
        let request = VNCoreMLRequest(model: try loadedModel())
        request.imageCropAndScaleOption = .scaleFit
        let handler = VNImageRequestHandler(cvPixelBuffer: image, orientation: orientation, options: [:])
        try handler.perform([request])
        guard let objects = request.results as? [VNRecognizedObjectObservation] else {
            throw NSError(domain: "FollowCam", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "模型输出不是带类别的检测框。",
            ])
        }
        return objects.filter { $0.labels.first?.identifier == target.rawValue }
    }

    private func loadedModel() throws -> VNCoreMLModel {
        if let model { return model }
        guard let url = Bundle.main.url(forResource: Self.modelName, withExtension: "mlmodelc") else {
            throw NSError(domain: "FollowCam", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "缺少离线模型 \(Self.modelName).mlmodelc。",
            ])
        }
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .all
        let compiled = try MLModel(contentsOf: url, configuration: configuration)
        let wrapper = try VNCoreMLModel(for: compiled)
        wrapper.featureProvider = try MLDictionaryFeatureProvider(dictionary: [
            "confidenceThreshold": 0.25,
            "iouThreshold": 0.45,
        ])
        model = wrapper
        return wrapper
    }
}
