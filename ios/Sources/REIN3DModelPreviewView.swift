import SwiftUI
import SceneKit

struct REIN3DModelPreviewView: View {
    let folderURL: URL

    @Environment(\.dismiss) private var dismiss
    @State private var scene = SCNScene()
    @State private var modelCount = 0
    @State private var textureCount = 0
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
                    Text("HERO MODEL PREVIEW")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(accent)
                    Text(modelCount > 0 ? "\(modelCount) hero mesh(es) · \(textureCount) texture(s) · drag to rotate · pinch to zoom" : warning)
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                    Text("Textured rigged hero meshes when Unity material and image assets are available. Unrigged props and scene geometry are excluded. Static preview; animation playback is not included.")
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
            let entries = manifest["modelEntries"] as? [[String: Any]]
                ?? []

            for entry in entries {
                guard entry["rendererType"] as? String == "SkinnedMeshRenderer",
                      let path = entry["path"] as? String else { continue }
                let previewRoot = folderURL.standardizedFileURL.resolvingSymlinksInPath()
                let fileURL: URL
                if path.hasPrefix("/") {
                    // Backward compatibility for manifests created by older builds.
                    fileURL = URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath()
                } else {
                    let components = path.split(separator: "/", omittingEmptySubsequences: false)
                    guard !components.isEmpty,
                          components.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }) else {
                        errors.append("Invalid relative model path in preview manifest.")
                        continue
                    }
                    fileURL = components.reduce(previewRoot) {
                        $0.appendingPathComponent(String($1), isDirectory: false)
                    }.standardizedFileURL.resolvingSymlinksInPath()
                }
                let rootPrefix = previewRoot.path.hasSuffix("/") ? previewRoot.path : previewRoot.path + "/"
                guard fileURL.path.hasPrefix(rootPrefix),
                      FileManager.default.fileExists(atPath: fileURL.path) else {
                    errors.append("Model file is missing or outside the preview folder: \\(path)")
                    continue
                }
                do {
                    let modelScene = try SCNScene(url: fileURL, options: nil)
                    let children = modelScene.rootNode.childNodes
                    guard !children.isEmpty else {
                        errors.append("\(fileURL.lastPathComponent): no scene nodes")
                        continue
                    }

                    let hierarchy = entry["hierarchy"] as? [[String: Any]] ?? []
                    var parent = combined.rootNode
                    for transform in hierarchy {
                        let node = SCNNode()
                        node.name = transform["name"] as? String
                        let position = transform["position"] as? [NSNumber] ?? []
                        let rotation = transform["rotation"] as? [NSNumber] ?? []
                        let scale = transform["scale"] as? [NSNumber] ?? []
                        if position.count == 3 {
                            node.position = SCNVector3(position[0].floatValue, position[1].floatValue, position[2].floatValue)
                        }
                        if rotation.count == 4 {
                            node.orientation = SCNQuaternion(rotation[0].floatValue, rotation[1].floatValue, rotation[2].floatValue, rotation[3].floatValue)
                        }
                        if scale.count == 3 {
                            node.scale = SCNVector3(scale[0].floatValue, scale[1].floatValue, scale[2].floatValue)
                        }
                        parent.addChildNode(node)
                        parent = node
                    }
                    for child in children {
                        parent.addChildNode(child.clone())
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
            // Snapshot before reparenting; childNodes changes as nodes are moved.
            let modelNodes = combined.rootNode.childNodes
            for child in modelNodes {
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
                textureCount = manifest["textureFileCount"] as? Int ?? 0
                warning = errors.isEmpty ? "Loaded converted model geometry." : "\(errors.count) model part(s) could not be loaded."
                loadFailed = false
            }
        }
    }
}
