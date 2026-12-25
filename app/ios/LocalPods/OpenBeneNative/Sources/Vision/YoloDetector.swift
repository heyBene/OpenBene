import CoreML
import Foundation
import Vision

/// Offline YOLO11n detector with Vision human-rectangle fallback if the CoreML
/// package is unavailable in the bundle.
final class YoloDetector {
    static let modelName = "yolo11n"
    private var model: VNCoreMLModel?
    private var missingLogged = false

    func detect(
        _ image: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        targetClass: String
    ) throws -> [(box: CGRect, confidence: Double, className: String)] {
        if let coreMlModel = try? loadedModel() {
            let request = VNCoreMLRequest(model: coreMlModel)
            request.imageCropAndScaleOption = .scaleFit
            let handler = VNImageRequestHandler(cvPixelBuffer: image, orientation: orientation, options: [:])
            try handler.perform([request])
            guard let objects = request.results as? [VNRecognizedObjectObservation] else { return [] }
            return objects.compactMap { obj in
                guard let label = obj.labels.first, label.identifier == targetClass else { return nil }
                return (obj.boundingBox, Double(label.confidence), label.identifier)
            }
        }

        // Graceful fallback for person-only when CoreML resource is absent.
        if targetClass != "person" {
            if !missingLogged { missingLogged = true }
            return []
        }
        let fallback = VNDetectHumanRectanglesRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: image, orientation: orientation, options: [:])
        try handler.perform([fallback])
        let results = fallback.results ?? []
        return results.map { ($0.boundingBox, Double($0.confidence), "person") }
    }

    private func loadedModel() throws -> VNCoreMLModel {
        if let model { return model }
        let bundle = Bundle(for: YoloDetector.self)
        let url = bundle.url(forResource: Self.modelName, withExtension: "mlmodelc")
            ?? Bundle.main.url(forResource: Self.modelName, withExtension: "mlmodelc")
        guard let url else {
            throw NSError(domain: "OpenBeneNative", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Missing \(Self.modelName).mlmodelc",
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
