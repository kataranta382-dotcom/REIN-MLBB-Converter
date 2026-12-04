import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct REINPatchCreatorView: View {
    @State private var patchName: String
    @State private var bundleID = "com.mobile.legends"
    @State private var targetFolder = ""

    init(convertedFilename: String? = nil) {
        let baseName = convertedFilename?
            .replacingOccurrences(of: "\\.[^.]+$", with: "", options: .regularExpression) ?? ""
        _patchName = State(initialValue: baseName)
    }
    @State private var storedFiles: [URL] = []
    @State private var outputURL: URL?
    @State private var showPicker = false
    @State private var showShare = false
    @State private var errorMessage: String?
    @State private var status = "Choose replacement files to begin."

    private let red = Color(red: 0.68, green: 0.36, blue: 1.00)
    private let panel = Color(red: 0.075, green: 0.045, blue: 0.125)

    var body: some View {
        ZStack {
            Color(red: 0.018, green: 0.012, blue: 0.038).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("3105 PATCH CREATOR")
                        .font(.system(size: 22, weight: .black))
                        .tracking(1.5)
                        .foregroundColor(red)

                    Text("Create a password-free .3105 patch for Mobile Legends. The patch name starts from your converted file name.")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)

                    inputField("PATCH NAME", text: $patchName, placeholder: "My MLBB patch")
                    inputField("TARGET APP BUNDLE ID", text: $bundleID, placeholder: "com.mobile.legends")
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .disabled(true)
                    inputField("TARGET PATH INSIDE MOBILE LEGENDS", text: $targetFolder, placeholder: "Example: Documents/...")
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    VStack(alignment: .leading, spacing: 10) {
                        Text("REPLACEMENT FILES")
                            .font(.system(size: 11, weight: .black))
                            .foregroundColor(.white)
                        Button { showPicker = true } label: {
                            Label("SELECT FILES", systemImage: "doc.badge.plus")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(15)
                                .background(red)
                                .cornerRadius(12)
                        }
                        .buttonStyle(.plain)

                        ForEach(storedFiles, id: \.self) { file in
                            HStack {
                                Image(systemName: "doc.fill").foregroundColor(red)
                                Text(file.lastPathComponent)
                                    .font(.system(size: 11))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Spacer()
                            }
                        }
                        Text("\(storedFiles.count) file(s) selected")
                            .font(.system(size: 11))
                            .foregroundColor(.gray)
                    }
                    .padding(16)
                    .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.075), lineWidth: 1))
                    .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)

                    Text(status)
                        .font(.system(size: 12))
                        .foregroundColor(.white)

                    Button(action: createPackage) {
                        Label("BUILD .3105 PATCH", systemImage: "shippingbox.fill")
                            .font(.system(size: 14, weight: .black))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(17)
                            .background(red)
                            .cornerRadius(13)
                    }
                    .buttonStyle(.plain)
                    .disabled(patchName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || bundleID.isEmpty || targetFolder.isEmpty || storedFiles.isEmpty)

                    if let outputURL {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("PACKAGE READY")
                                .font(.system(size: 11, weight: .black))
                                .foregroundColor(.green)
                            Text(outputURL.lastPathComponent)
                                .font(.system(size: 12))
                                .foregroundColor(.white)
                            Button { showShare = true } label: {
                                Label("SAVE / SHARE .3105", systemImage: "square.and.arrow.up")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(14)
                                    .background(Color.green.opacity(0.75))
                                    .cornerRadius(12)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(16)
                        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .cornerRadius(14)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.075), lineWidth: 1))
                        .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
                    }
                }
                .padding(18)
            }
        }
        .navigationTitle("Patch Creator")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(
            isPresented: $showPicker,
            allowedContentTypes: [.item],
            allowsMultipleSelection: true,
            onCompletion: importFiles
        )
        .sheet(isPresented: $showShare) {
            if let outputURL { ActivityView(activityItems: [outputURL]) }
        }
        .alert("Patch Creator", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func inputField(_ title: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 10, weight: .black))
                .foregroundColor(.gray)
            TextField(placeholder, text: text)
                .font(.system(size: 13))
                .foregroundColor(.white)
                .padding(13)
                .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.045, green: 0.025, blue: 0.085)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .cornerRadius(10)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.075), lineWidth: 1))
                .shadow(color: Color(red: 0.42, green: 0.16, blue: 0.82).opacity(0.10), radius: 16, y: 7)
        }
    }

    private func importFiles(_ result: Result<[URL], Error>) {
        do {
            let urls = try result.get()
            let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("PatchInputs", isDirectory: true)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            var copies: [URL] = []
            for source in urls {
                let access = source.startAccessingSecurityScopedResource()
                defer { if access { source.stopAccessingSecurityScopedResource() } }
                let importFolder = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
                try FileManager.default.createDirectory(at: importFolder, withIntermediateDirectories: true)
                let destination = importFolder.appendingPathComponent(source.lastPathComponent)
                try FileManager.default.copyItem(at: source, to: destination)
                copies.append(destination)
            }
            storedFiles.append(contentsOf: copies)
            outputURL = nil
            status = "Imported \(storedFiles.count) replacement file(s)."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func createPackage() {
        do {
            let outputDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Patches", isDirectory: true)
            try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
            let safeName = patchName.replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "\\", with: "_")
            let destination = outputDirectory.appendingPathComponent(safeName + ".3105")
            try REIN3105PatchWriter.create(
                name: patchName,
                bundleID: bundleID,
                targetFolder: targetFolder,
                files: storedFiles,
                outputURL: destination
            )
            outputURL = destination
            status = "Created. Share or save the .3105 file into On My iPhone/3105/Patches in the 3105 app workspace."
        } catch {
            errorMessage = error.localizedDescription
            status = "Package creation failed."
        }
    }
}
