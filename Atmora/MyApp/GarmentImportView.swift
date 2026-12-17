import SwiftUI
import PhotosUI
import AVFoundation
import Vision
import CoreImage
import ImageIO

actor GarmentCutoutProcessor {
    enum Failure: LocalizedError {
        case invalidImage, noSubject
        var errorDescription: String? {
            switch self {
            case .invalidImage: "This photo could not be opened. Please choose another photo."
            case .noSubject: "No clear clothing item was found. Photograph one item against a plain, contrasting background."
            }
        }
    }

    func process(_ data: Data) throws -> Data {
        try Task.checkCancellation()
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1400
              ] as CFDictionary) else { throw Failure.invalidImage }
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        let request = VNGenerateForegroundInstanceMaskRequest()
        try handler.perform([request])
        guard let observation = request.results?.first, !observation.allInstances.isEmpty else {
            throw Failure.noSubject
        }
        let buffer = try observation.generateMaskedImage(ofInstances: observation.allInstances,
                                                        from: handler, croppedToInstancesExtent: true)
        try Task.checkCancellation()
        let cutout = CIImage(cvPixelBuffer: buffer)
        let context = CIContext()
        guard let png = context.pngRepresentation(of: cutout, format: .RGBA8,
                                                  colorSpace: CGColorSpaceCreateDeviceRGB()) else {
            throw Failure.invalidImage
        }
        return png
    }
}

struct GarmentImportView: View {
    let store: WardrobeStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var photo: PhotosPickerItem?
    @State private var cameraPresented = false
    @State private var input: Data?
    @State private var cutout: Data?
    @State private var processing = false
    @State private var name = ""
    @State private var category = GarmentCategory.top
    @State private var suitableWeather = ClothingWeather.mild
    @State private var error: String?
    @State private var scanning = false
    @State private var tilt: Double = 0
    private let processor = GarmentCutoutProcessor()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Eyebrow(text: cutout == nil ? "Wardrobe / A new piece" : "Wardrobe / Review item")
                    Text(cutout == nil ? "Add a piece" : "Make it yours").pageTitle().frame(maxWidth: .infinity, alignment: .leading)
                    Text("Photograph one garment, laid flat or hanging, against a plain background.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button { scanning = true } label: { Label("Guided 3D scan", systemImage: "viewfinder") }.buttonStyle(PillButtonStyle())
                    Text("Capture a full model with a supported iPhone, or import one photo for an interactive preview.").font(.caption).foregroundStyle(AtmoraStyle.muted)
                    HStack(spacing: 20) {
                        Button { Task { await openCamera() } } label: {
                            Label("Take photo", systemImage: "camera.fill")
                        }
                        PhotosPicker(selection: $photo, matching: .images) {
                            Label("Photos", systemImage: "photo")
                        }
                    }
                    .buttonStyle(PillButtonStyle(primary: false))
                    .disabled(processing)

                    ZStack {
                        RoundedRectangle(cornerRadius: 26).fill(AtmoraStyle.cardGradient)
                        IsobarLines()
                        if processing {
                            ProgressView("Removing background…")
                        } else if let cutout, let image = UIImage(data: cutout) {
                            PhotoModelPreview(image: image).clipShape(RoundedRectangle(cornerRadius: 26))
                        } else {
                            ContentUnavailableView("Add your clothing", systemImage: "tshirt",
                                                   description: Text("Take a photo or choose one from Photos."))
                        }
                    }
                    .frame(height: 290)
                    if cutout != nil {
                        Text("Background removed · Drag to rotate · Pinch to zoom")
                            .font(.caption).foregroundStyle(.secondary)
                        TextField("Clothing name", text: $name)
                            .textFieldStyle(.roundedBorder)
                        Picker("Position", selection: $category) {
                            ForEach(GarmentCategory.allCases) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }
                        .pickerStyle(.menu)
                        Text("Choose where this item belongs in your outfit.")
                            .font(.caption).foregroundStyle(.secondary)
                        Picker("Best for", selection: $suitableWeather) {
                            ForEach(ClothingWeather.allCases) { weather in
                                Text(weather.rawValue).tag(weather)
                            }
                        }
                        .pickerStyle(.menu)
                        Button("Save & wear") { save() }
                            .buttonStyle(PillButtonStyle())
                            .disabled(processing)
                    }
                    if let error {
                        Text(error).font(.callout).foregroundStyle(.orange)
                    }
                }
                .padding(22)
            }
            .background { GlassBackdrop() }
            .foregroundStyle(AtmoraStyle.ink)
            .tint(AtmoraStyle.purple)
            .navigationTitle(cutout == nil ? "Add item" : "Review item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .sheet(isPresented: $scanning) { GarmentScanView(store: store) }
            .onChange(of: store.garments.count) { old, new in if new > old { dismiss() } }
            .fullScreenCover(isPresented: $cameraPresented) {
                ClothingCamera { image in
                    cameraPresented = false
                    guard let image else { return }
                    input = image.jpegData(compressionQuality: 0.9)
                }
                .ignoresSafeArea()
            }
            .task(id: photo) {
                guard let photo else { return }
                do {
                    guard let data = try await photo.loadTransferable(type: Data.self) else {
                        throw GarmentCutoutProcessor.Failure.invalidImage
                    }
                    try Task.checkCancellation()
                    input = data
                } catch is CancellationError {} catch {
                    self.error = "The photo could not be loaded. Please try another."
                }
            }
            .task(id: input) {
                guard let input else { return }
                processing = true
                cutout = nil
                error = nil
                do {
                    let result = try await processor.process(input)
                    try Task.checkCancellation()
                    cutout = result
                } catch is CancellationError {} catch {
                    if let failure = error as? GarmentCutoutProcessor.Failure {
                        self.error = failure.localizedDescription
                    } else {
                        self.error = "Background removal is unavailable on this device right now. Try again on an iPhone with a clear photo of one garment."
                    }
                }
                processing = false
            }
        }
    }

    private func openCamera() async {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            error = "A camera is not available here. Choose a photo from Photos instead."
            return
        }
        let granted: Bool
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: granted = true
        case .notDetermined: granted = await AVCaptureDevice.requestAccess(for: .video)
        default: granted = false
        }
        guard granted else {
            error = "Camera access is off. Enable it in Settings for ATMORA, or choose a photo."
            return
        }
        error = nil
        cameraPresented = true
    }

    private func save() {
        guard let cutout else { return }
        do {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            try store.add(name: trimmed.isEmpty ? "My \(category.rawValue.lowercased())" : trimmed,
                          category: category, png: cutout, suitableWeather: suitableWeather)
            dismiss()
        } catch {
            self.error = "This item could not be saved. Please try again."
        }
    }
}

private struct ClothingCamera: UIViewControllerRepresentable {
    let completion: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(completion: completion) }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let completion: (UIImage?) -> Void
        init(completion: @escaping (UIImage?) -> Void) { self.completion = completion }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { completion(nil) }
        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            completion(info[.originalImage] as? UIImage)
        }
    }
}
