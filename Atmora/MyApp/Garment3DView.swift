import SwiftUI
import SceneKit
import RealityKit
import ARKit
import AVFoundation
import PhotosUI

struct Garment3DView: View {
    let item: WardrobeGarment
    let store: WardrobeStore
    @State private var showAR = false
    var body: some View {
        SheetPage(title: "Garment studio") {
            Eyebrow(text: item.modelFilename == nil ? "Interactive photo model" : "Captured 3D model")
            Text(item.name).pageTitle()
            if let url = store.modelURL(for: item) {
                ScannedModelPreview(url: url).frame(height: 400).background(AtmoraStyle.lavender, in: RoundedRectangle(cornerRadius: 26)).clipShape(RoundedRectangle(cornerRadius: 26))
            } else if let image = store.images[item.id] {
                PhotoModelPreview(image: image).frame(height: 400).clipShape(RoundedRectangle(cornerRadius: 26))
            }
            Text("Drag to rotate · Pinch to zoom").font(.caption).foregroundStyle(AtmoraStyle.muted)
            if item.modelFilename == nil {
                Text("This photo is placed on a curved surface for interactive viewing. A guided scan captures the full shape and back of the garment.").font(.caption).foregroundStyle(AtmoraStyle.muted).atmoraCard()
            }
            Button { showAR = true } label: { Label("View in your space", systemImage: "arkit") }.buttonStyle(PillButtonStyle())
            Text("AR places the piece in your room for viewing. It does not measure fit or simulate fabric.").font(.caption).foregroundStyle(AtmoraStyle.muted)
        }.fullScreenCover(isPresented: $showAR) { GarmentARView(item: item, store: store) }
    }
}

struct ScannedModelPreview: View {
    let url: URL
    @State private var error = false
    var body: some View {
        RealityView { content in
            do {
                let model = try await Entity(contentsOf: url)
                let bounds = model.visualBounds(relativeTo: nil)
                let extent = max(bounds.extents.x, max(bounds.extents.y, bounds.extents.z))
                if extent > 0 { model.scale *= 0.7 / extent }
                model.position -= model.visualBounds(relativeTo: nil).center
                content.add(model)
            } catch { self.error = true }
        }.realityViewCameraControls(.orbit)
            .overlay { if error { ContentUnavailableView("Model unavailable", systemImage: "cube", description: Text("The saved model could not be opened.")) } }
    }
}

struct PhotoModelPreview: UIViewRepresentable {
    let image: UIImage
    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = UIColor(red: 0.14, green: 0.16, blue: 0.26, alpha: 1)
        view.allowsCameraControl = true; view.autoenablesDefaultLighting = true
        view.defaultCameraController.interactionMode = .orbitTurntable
        let scene = SCNScene()
        let columns = 30; let rows = 30
        let aspect = Float(image.size.width / max(1, image.size.height))
        let width = min(1.7, max(0.5, aspect * 1.4)); let height: Float = 1.4
        var vertices: [SCNVector3] = []; var uv: [CGPoint] = []; var indices: [UInt32] = []
        for row in 0...rows {
            for column in 0...columns {
                let u = Float(column) / Float(columns); let v = Float(row) / Float(rows)
                let z = 0.08 * cos((u - 0.5) * .pi) + 0.014 * sin(u * .pi * 8) * sin(v * .pi)
                vertices.append(SCNVector3((u - 0.5) * width, (0.5 - v) * height, z))
                uv.append(CGPoint(x: Double(u), y: Double(v)))
                if row < rows && column < columns {
                    let a = UInt32(row * (columns + 1) + column); let b = a + 1; let c = a + UInt32(columns + 1); let d = c + 1
                    indices += [a, c, b, b, c, d]
                }
            }
        }
        let geometry = SCNGeometry(sources: [SCNGeometrySource(vertices: vertices), SCNGeometrySource(textureCoordinates: uv)], elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
        let material = SCNMaterial(); material.diffuse.contents = image; material.isDoubleSided = true; material.lightingModel = .constant
        material.transparencyMode = .dualLayer; geometry.materials = [material]
        scene.rootNode.addChildNode(SCNNode(geometry: geometry))
        let camera = SCNNode(); camera.camera = SCNCamera(); camera.position = SCNVector3(0, 0, 2.4); scene.rootNode.addChildNode(camera)
        view.scene = scene; view.pointOfView = camera
        return view
    }
    func updateUIView(_ uiView: SCNView, context: Context) {}
}

struct GarmentARView: View {
    let item: WardrobeGarment
    let store: WardrobeStore
    @State private var granted = false
    @State private var message: String?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ZStack(alignment: .topTrailing) {
            if granted && ARWorldTrackingConfiguration.isSupported {
                GarmentARScene(item: item, store: store).ignoresSafeArea()
                VStack { Spacer(); Text("Find a flat surface · Drag, rotate, and pinch the piece").font(.subheadline).padding().background(.regularMaterial, in: Capsule()).padding() }
            } else {
                GlassBackdrop()
                ContentUnavailableView("View in your space", systemImage: "arkit", description: Text(message ?? "AR viewing needs a supported iPhone or iPad with camera access."))
            }
            RoundButton(symbol: "xmark", label: "Close AR") { dismiss() }.padding(20)
        }.task {
            guard ARWorldTrackingConfiguration.isSupported else { return }
            granted = await AVCaptureDevice.requestAccess(for: .video)
            if !granted { message = "Camera access is off. You can enable it for Atmora in iOS Settings." }
        }
    }
}

private struct GarmentARScene: UIViewRepresentable {
    let item: WardrobeGarment
    let store: WardrobeStore
    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero)
        Task { @MainActor in
            let entity: ModelEntity
            if let url = store.modelURL(for: item), let loaded = try? await Entity(contentsOf: url) {
                entity = ModelEntity(); entity.addChild(loaded)
                let bounds = loaded.visualBounds(relativeTo: nil); let size = max(bounds.extents.x, max(bounds.extents.y, bounds.extents.z))
                if size > 0 { loaded.scale *= 0.6 / size }; loaded.position -= loaded.visualBounds(relativeTo: entity).center
            } else if let image = store.images[item.id], let cg = image.cgImage, let texture = try? await TextureResource(image: cg, options: .init(semantic: .color)) {
                var material = UnlitMaterial(); material.color = .init(texture: .init(texture)); material.faceCulling = .none; material.blending = .transparent(opacity: 1.0)
                entity = ModelEntity(mesh: .generatePlane(width: 0.5 * Float(image.size.width / max(1, image.size.height)), height: 0.5), materials: [material])
            } else { return }
            entity.position.y = 0.4
            entity.generateCollisionShapes(recursive: true)
            let anchor = AnchorEntity(.plane(.horizontal, classification: .any, minimumBounds: SIMD2<Float>(0.2, 0.2)))
            anchor.addChild(entity); view.scene.addAnchor(anchor); view.installGestures([.translation, .rotation, .scale], for: entity)
        }
        return view
    }
    func updateUIView(_ uiView: ARView, context: Context) {}
    static func dismantleUIView(_ uiView: ARView, coordinator: ()) { uiView.session.pause() }
}

struct GarmentScanView: View {
    let store: WardrobeStore
    var body: some View {
        #if targetEnvironment(simulator)
        SheetPage(title: "Guided 3D scan") {
            Text("Capture every side.").pageTitle()
            ContentUnavailableView("Use a supported iPhone", systemImage: "viewfinder", description: Text("Object Capture uses the device’s cameras and depth sensors. Choose a photo for an interactive preview in the simulator."))
        }
        #else
        DeviceGarmentScanView(store: store)
        #endif
    }
}

#if !targetEnvironment(simulator)
private struct DeviceGarmentScanView: View {
    let store: WardrobeStore
    @State private var capture = ObjectCaptureSession()
    @State private var reconstruction: PhotogrammetrySession?
    @State private var folder = URL.temporaryDirectory.appendingPathComponent("garment-scan-" + UUID().uuidString)
    @State private var name = "My scanned garment"
    @State private var category = GarmentCategory.top
    @State private var weather = ClothingWeather.mild
    @State private var progress = 0.0
    @State private var model: URL?
    @State private var message: String?
    @State private var rebuilding = false
    @State private var photos: [PhotosPickerItem] = []
    @State private var inputFolder: URL?
    @Environment(\.dismiss) private var dismiss
    private var images: URL { folder.appendingPathComponent("Images") }
    var body: some View {
        SheetPage(title: "Guided 3D scan") {
            Text("Capture every side.").pageTitle()
            Text("Keep the garment still on a mannequin or hanger. Move slowly around it in even light.").font(.subheadline).foregroundStyle(AtmoraStyle.muted)
            if PhotogrammetrySession.isSupported {
                if let model { ScannedModelPreview(url: model).frame(height: 340) }
                else if ObjectCaptureSession.isSupported { ObjectCaptureView(session: capture).frame(height: 370).clipShape(RoundedRectangle(cornerRadius: 24)) }
                else { Text("Build a full model from overlapping photos of the same stationary garment.").font(.subheadline).atmoraCard() }
                if rebuilding { ProgressView(value: progress).padding(); Text("Building your garment model…").font(.caption) }
                if model != nil {
                    TextField("Garment name", text: $name).textFieldStyle(.roundedBorder)
                    Picker("Category", selection: $category) { ForEach(GarmentCategory.allCases) { Text($0.rawValue).tag($0) } }
                    Picker("Weather tag", selection: $weather) { ForEach(ClothingWeather.allCases) { Text($0.rawValue).tag($0) } }
                    Button("Save to wardrobe") { save() }.buttonStyle(PillButtonStyle()).disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } else if !rebuilding && ObjectCaptureSession.isSupported {
                    Button(buttonTitle) {
                        switch capture.state { case .ready: _ = capture.startDetecting(); case .detecting: capture.startCapturing(); case .capturing: capture.finish(); default: break }
                    }.buttonStyle(PillButtonStyle())
                }
            } else { Text("Guided camera scanning is unavailable on this device. You can still import a photo for an interactive preview.").font(.subheadline).atmoraCard() }
            if PhotogrammetrySession.isSupported && model == nil {
                PhotosPicker(selection: $photos, maxSelectionCount: 120, matching: .images, preferredItemEncoding: .current) {
                    Label("Build 3D from multiple photos", systemImage: "photo.stack")
                }.buttonStyle(PillButtonStyle(primary: false)).disabled(rebuilding)
                Text("Choose at least 20 overlapping views of the same stationary garment, covering every side. The original photo import remains available for single images.").font(.caption).foregroundStyle(AtmoraStyle.muted)
            }
            if let message { Text(message).font(.caption).foregroundStyle(AtmoraStyle.muted) }
        }
        .task {
            guard ObjectCaptureSession.isSupported, PhotogrammetrySession.isSupported else { return }
            guard await AVCaptureDevice.requestAccess(for: .video) else { message = "Enable camera access for Atmora in iOS Settings."; return }
            do { try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true); capture.start(imagesDirectory: images) }
            catch { message = "A scan folder could not be created." }
        }
        .task(id: photos) {
            guard !photos.isEmpty else { return }
            guard photos.count >= 20 else { message = "Choose at least 20 overlapping photos to reconstruct a full model."; return }
            rebuilding = true; capture.cancel(); message = nil
            let gallery = folder.appendingPathComponent("Gallery", isDirectory: true)
            inputFolder = gallery
            do {
                try FileManager.default.createDirectory(at: gallery, withIntermediateDirectories: true)
                for (index, photo) in photos.enumerated() {
                    try Task.checkCancellation()
                    guard let data = try await photo.loadTransferable(type: Data.self) else { throw CocoaError(.fileReadCorruptFile) }
                    let ext = photo.supportedContentTypes.first?.preferredFilenameExtension ?? "heic"
                    try data.write(to: gallery.appendingPathComponent("view-\(index).\(ext)"))
                }
                await reconstruct(input: gallery)
            } catch { rebuilding = false; message = "These photos could not be loaded. Please try another set." }
        }
        .onChange(of: capture.state) { _, state in
            if case .completed = state { Task { await reconstruct() } }
            if case .failed = state, inputFolder == nil { message = "The scan could not finish. Close this screen and start again in better light." }
        }
        .onDisappear { capture.cancel(); reconstruction?.cancel(); try? FileManager.default.removeItem(at: folder) }
    }
    private var buttonTitle: String { switch capture.state { case .ready: "Find the garment"; case .detecting: "Start capture"; case .capturing: "Finish capture"; default: "Preparing camera…" } }
    private func reconstruct(input: URL? = nil) async {
        rebuilding = true; defer { rebuilding = false }
        do {
            let session = try PhotogrammetrySession(input: input ?? images)
            reconstruction = session
            let output = folder.appendingPathComponent("Garment.usdz")
            try session.process(requests: [.modelFile(url: output, detail: .reduced)])
            for try await update in session.outputs {
                switch update {
                case .requestProgress(_, let value): progress = value
                case .processingComplete: model = output
                case .requestError(_, let error): throw error
                case .processingCancelled: return
                default: break
                }
            }
        } catch { message = "The model could not be reconstructed. Try more overlapping views while keeping the garment still." }
    }
    private func save() {
        guard let model else { return }
        let photo = (try? FileManager.default.contentsOfDirectory(at: inputFolder ?? images, includingPropertiesForKeys: nil))?.first { ["jpg", "jpeg", "heic", "png"].contains($0.pathExtension.lowercased()) }
        let preview = photo.flatMap { UIImage(contentsOfFile: $0.path)?.pngData() }
        do { try store.addModel(name: name, category: category, source: model, preview: preview, weather: weather); dismiss() }
        catch { message = "The 3D garment could not be saved. Please try again." }
    }
}
#endif
