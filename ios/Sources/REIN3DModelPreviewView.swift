import SwiftUI
import SceneKit

struct REIN3DModelPreviewView: View {
    let folderURL: URL

    @Environment(\.dismiss) private var dismiss
    @State private var scene = SCNScene()
    @State private var modelCount = 0
    @State private var warning = "Loading converted model geometry…"
    @State private var loadFailed = false

    private let background = Color(red: 0.018, green: 0.012, blue: 0.038)
    private let accent = Color(red: 0.68, green: 0.36, blue: 1.00)

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                ZStack {
                    background
                    SceneView(
                        scene: scene,
                        options: [.allowsCameraControl, .autoenablesDefaultLighting]
                    )
                    .background(background)
                    if loadFailed {
                        VStack(spacing: 8) {
                            Image(systemName: "cube.transparent")
                                .font(.system(size: 38))
                                .foregroundColor(accent)
                            Text("No renderable converted mesh")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                            Text(warning)
                                .font(.system(size: 11))
                                .foregroundColor(.gray)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                VStack(alignment: .leading, spacing: 6) {
                    Text("CONVERTED UNITY GEOMETRY")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(accent)
                    Text(modelCount > 0 ? "\(modelCount) real mesh export(s) · drag to rotate · pinch to zoom" : warning)
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                    Text("OBJ geometry with UnityPy-exported MTL/material texture files where supported. Animation playback is not included in this static preview.")
                        .font(.system(size: 9))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Color.black.opacity(0.45))
            }
            .background(background.ignoresSafeArea())
            .navigationTitle("3D MODEL PREVIEW")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") { dismiss() }
                        .foregroundColor(accent)
                }
            }
            .onAppear(perform: loadModels)
        }
        .preferredColorScheme(.dark)
    }

    private func loadModels() {
        DispatchQueue.global(qos: .userInitiated).async {
            let manifestURL = folderURL.appendingPathComponent("preview_manifest.json")
            guard let data = try? Data(contentsOf: manifestURL),
                  let manifest = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let paths = manifest["modelFiles"] as? [String] else {
                DispatchQueue.main.async {
                    warning = "The preview manifest is missing or invalid."
                    loadFailed = true
                }
                return
            }

            let combined = SCNScene()
            var loaded = 0
            var errors: [String] = []
            for path in paths {
                let fileURL = URL(fileURLWithPath: path)
                guard fileURL.path.hasPrefix(folderURL.standardizedFileURL.path + "/"),
                      FileManager.default.fileExists(atPath: fileURL.path) else {
                    errors.append("A model file is missing or outside the preview folder.")
                    continue
                }
                do {
                    let modelScene = try SCNScene(url: fileURL, options: nil)
                    let children = modelScene.rootNode.childNodes
                    guard !children.isEmpty else {
                        errors.append("\(fileURL.lastPathComponent): no scene nodes")
                        continue
                    }
                    for child in children {
                        combined.rootNode.addChildNode(child.clone())
                    }
                    loaded += 1
                } catch {
                    errors.append("\(fileURL.lastPathComponent): \(error.localizedDescription)")
                }
            }

            guard loaded > 0 else {
                DispatchQueue.main.async {
                    warning = errors.prefix(3).joined(separator: "\n")
                    loadFailed = true
                }
                return
            }

            let (minimum, maximum) = combined.rootNode.boundingBox
            let center = SCNVector3(
                (minimum.x + maximum.x) * 0.5,
                (minimum.y + maximum.y) * 0.5,
                (minimum.z + maximum.z) * 0.5
            )
            let extent = max(0.1, max(maximum.x - minimum.x, max(maximum.y - minimum.y, maximum.z - minimum.z)))
            let pivot = SCNNode()
            pivot.addChildNode(combined.rootNode.childNodes.first ?? SCNNode())
            // Keep all model parts in one centered presentation group.
            for child in combined.rootNode.childNodes.dropFirst() {
                pivot.addChildNode(child)
            }
            pivot.position = SCNVector3(-center.x, -center.y, -center.z)
            combined.rootNode.addChildNode(pivot)

            let camera = SCNCamera()
            camera.fieldOfView = 42
            let cameraNode = SCNNode()
            cameraNode.camera = camera
            cameraNode.position = SCNVector3(extent * 1.7, extent * 1.1, extent * 2.3)
            cameraNode.look(at: SCNVector3Zero)
            combined.rootNode.addChildNode(cameraNode)

            DispatchQueue.main.async {
                scene = combined
                modelCount = loaded
                warning = errors.isEmpty ? "Loaded converted model geometry." : "\(errors.count) model part(s) could not be loaded."
                loadFailed = false
            }
        }
    }
}
