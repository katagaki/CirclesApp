import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let circleCut = UTType(exportedAs: "com.tsubuzaki.kamicut.cut")
}

enum CutPackageCoder {

    nonisolated static func meta(at packageURL: URL) throws -> CutMeta {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let data = try Data(contentsOf: packageURL.appendingPathComponent("Meta.json"))
        return try decoder.decode(CutMeta.self, from: data)
    }

    nonisolated static func document(at packageURL: URL) throws -> EditorDocument {
        try document(from: FileWrapper(url: packageURL, options: .immediate))
    }

    nonisolated static func document(from fileWrapper: FileWrapper) throws -> EditorDocument {
        guard fileWrapper.isDirectory else {
            throw CocoaError(.fileReadCorruptFile)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        guard let metaWrapper = fileWrapper.fileWrappers?["Meta.json"],
              let metaData = metaWrapper.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let meta = try decoder.decode(CutMeta.self, from: metaData)

        guard let layersWrapper = fileWrapper.fileWrappers?["Layers.json"],
              let layersData = layersWrapper.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let manifest = try decoder.decode(LayersManifest.self, from: layersData)

        let elementsDir = fileWrapper.fileWrappers?["Elements"]
        let assetsDir = fileWrapper.fileWrappers?["Assets"]

        let backgroundImage = loadBackgroundImage(
            decoder: decoder, elementsDir: elementsDir, assetsDir: assetsDir
        )
        let layers = loadLayers(
            manifest: manifest, decoder: decoder,
            elementsDir: elementsDir, assetsDir: assetsDir
        )

        var doc = EditorDocument()
        doc.id = meta.id
        doc.circleName = meta.circleName
        doc.template = meta.template
        doc.bleedOption = meta.bleedOption
        doc.backgroundColor = meta.backgroundColor
        doc.backgroundImage = backgroundImage
        doc.layers = layers
        doc.spaceNumber = meta.spaceNumber
        doc.exportSettings = meta.exportSettings
        let isBackgroundUnreadable = backgroundImage == nil && elementsDir?.fileWrappers?["background.json"] != nil
        doc.hasUnreadableLayers = isBackgroundUnreadable || layers.count < manifest.layers.count
        return doc
    }

    private nonisolated static func loadBackgroundImage(
        decoder: JSONDecoder,
        elementsDir: FileWrapper?,
        assetsDir: FileWrapper?
    ) -> ImageElement? {
        guard let bgElementWrapper = elementsDir?.fileWrappers?["background.json"],
              let bgData = bgElementWrapper.regularFileContents,
              let bgPayload = try? decoder.decode(ElementPayload.self, from: bgData),
              case .image(let bgFile) = bgPayload,
              let bgAssetWrapper = assetsDir?.fileWrappers?[bgFile.assetFilename],
              let imageData = bgAssetWrapper.regularFileContents else {
            return nil
        }
        return ImageElement(
            id: bgFile.id,
            customName: bgFile.customName,
            imageData: imageData,
            position: bgFile.position,
            scale: bgFile.scale,
            rotation: bgFile.rotation,
            isBackground: true,
            shadow: bgFile.shadow
        )
    }

    private nonisolated static func loadLayers(
        manifest: LayersManifest,
        decoder: JSONDecoder,
        elementsDir: FileWrapper?,
        assetsDir: FileWrapper?
    ) -> [CanvasLayer] {
        var layers: [CanvasLayer] = []
        for ref in manifest.layers {
            let filename = "\(ref.elementID.uuidString).json"
            guard let elementWrapper = elementsDir?.fileWrappers?[filename],
                  let elementData = elementWrapper.regularFileContents,
                  let payload = try? decoder.decode(ElementPayload.self, from: elementData) else {
                continue
            }

            switch payload {
            case .image(let imgFile):
                guard let assetWrapper = assetsDir?.fileWrappers?[imgFile.assetFilename],
                      let imageData = assetWrapper.regularFileContents else { continue }
                let element = ImageElement(
                    id: imgFile.id,
                    customName: imgFile.customName,
                    imageData: imageData,
                    position: imgFile.position,
                    scale: imgFile.scale,
                    rotation: imgFile.rotation,
                    isBackground: false,
                    shadow: imgFile.shadow
                )
                layers.append(.image(element))
            case .text(let txt):
                layers.append(.text(txt))
            case .shape(let shp):
                layers.append(.shape(shp))
            }
        }
        return layers
    }

    @discardableResult
    nonisolated static func write(
        document: EditorDocument,
        to packageURL: URL,
        createdAt: Date
    ) throws -> CutMeta {
        guard !document.hasUnreadableLayers else { throw CutPackageError.unreadableLayers }
        let fileManager = FileManager.default
        let assetsDir = packageURL.appendingPathComponent("Assets", isDirectory: true)
        let elementsDir = packageURL.appendingPathComponent("Elements", isDirectory: true)
        try fileManager.createDirectory(at: assetsDir, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: elementsDir, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        var expectedAssets: Set<String> = []
        var expectedElements: Set<String> = []
        var layerRefs: [LayerReference] = []

        if let backgroundImage = document.backgroundImage {
            let assetFilename = "background-\(backgroundImage.id.uuidString).png"
            expectedAssets.insert(assetFilename)
            let assetURL = assetsDir.appendingPathComponent(assetFilename)
            if !fileManager.fileExists(atPath: assetURL.path) {
                try backgroundImage.imageData.write(to: assetURL, options: .atomic)
            }
            let bgPayload = ElementPayload.image(
                ImageElementFile(from: backgroundImage, assetFilename: assetFilename)
            )
            let elementFilename = "background.json"
            expectedElements.insert(elementFilename)
            try encoder.encode(bgPayload).write(
                to: elementsDir.appendingPathComponent(elementFilename),
                options: .atomic
            )
        }

        for layer in document.layers {
            switch layer {
            case .image(let img):
                let assetFilename = "\(img.id.uuidString).png"
                expectedAssets.insert(assetFilename)
                let assetURL = assetsDir.appendingPathComponent(assetFilename)
                if !fileManager.fileExists(atPath: assetURL.path) {
                    try img.imageData.write(to: assetURL, options: .atomic)
                }
                let payload = ElementPayload.image(
                    ImageElementFile(from: img, assetFilename: assetFilename)
                )
                let elementFilename = "\(img.id.uuidString).json"
                expectedElements.insert(elementFilename)
                try encoder.encode(payload).write(
                    to: elementsDir.appendingPathComponent(elementFilename),
                    options: .atomic
                )
                layerRefs.append(LayerReference(elementID: img.id, type: .image))
            case .text(let txt):
                let payload = ElementPayload.text(txt)
                let elementFilename = "\(txt.id.uuidString).json"
                expectedElements.insert(elementFilename)
                try encoder.encode(payload).write(
                    to: elementsDir.appendingPathComponent(elementFilename),
                    options: .atomic
                )
                layerRefs.append(LayerReference(elementID: txt.id, type: .text))
            case .shape(let shp):
                let payload = ElementPayload.shape(shp)
                let elementFilename = "\(shp.id.uuidString).json"
                expectedElements.insert(elementFilename)
                try encoder.encode(payload).write(
                    to: elementsDir.appendingPathComponent(elementFilename),
                    options: .atomic
                )
                layerRefs.append(LayerReference(elementID: shp.id, type: .shape))
            }
        }

        removeStaleFiles(in: assetsDir, keeping: expectedAssets, fileManager: fileManager)
        removeStaleFiles(in: elementsDir, keeping: expectedElements, fileManager: fileManager)

        let manifest = LayersManifest(layers: layerRefs)
        try encoder.encode(manifest).write(
            to: packageURL.appendingPathComponent("Layers.json"),
            options: .atomic
        )

        if let thumbnailData = buildThumbnailData(document: document) {
            try thumbnailData.write(
                to: packageURL.appendingPathComponent("Thumbnail.jpg"),
                options: .atomic
            )
        }

        let meta = CutMeta(
            id: document.id,
            circleName: document.circleName,
            createdAt: createdAt,
            updatedAt: Date(),
            template: document.template,
            bleedOption: document.bleedOption,
            backgroundColor: document.backgroundColor,
            spaceNumber: document.spaceNumber,
            exportSettings: document.exportSettings
        )
        try encoder.encode(meta).write(
            to: packageURL.appendingPathComponent("Meta.json"),
            options: .atomic
        )
        return meta
    }

    nonisolated static func exportFilename(for circleName: String) -> String {
        let name = circleName
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
            .prefix(60)
        return name.isEmpty ? "CircleCut" : String(name)
    }

    nonisolated static func exportCopy(of packageURL: URL, in directory: URL) throws -> URL {
        guard try !document(at: packageURL).hasUnreadableLayers else { throw CutPackageError.unreadableLayers }
        let folder = directory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let filename = exportFilename(for: try meta(at: packageURL).circleName)
        let copyURL = folder.appendingPathComponent("\(filename).cut", isDirectory: true)
        try FileManager.default.copyItem(at: packageURL, to: copyURL)
        return copyURL
    }

    private nonisolated static func removeStaleFiles(
        in directory: URL,
        keeping expected: Set<String>,
        fileManager: FileManager
    ) {
        let existing = (try? fileManager.contentsOfDirectory(atPath: directory.path)) ?? []
        for filename in existing where !expected.contains(filename) {
            try? fileManager.removeItem(at: directory.appendingPathComponent(filename))
        }
    }

    private nonisolated static func buildThumbnailData(document: EditorDocument) -> Data? {
        let renderer = CircleCutRenderer()
        let rendered = renderer.renderCanvas(document: document)
        let maxDimension: CGFloat = 512
        guard rendered.size.height > 0, rendered.size.width > 0 else { return nil }
        let aspect = rendered.size.width / rendered.size.height
        let thumbSize: CGSize
        if aspect > 1 {
            thumbSize = CGSize(
                width: maxDimension,
                height: (maxDimension / aspect).rounded(.down)
            )
        } else {
            thumbSize = CGSize(
                width: (maxDimension * aspect).rounded(.down),
                height: maxDimension
            )
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let thumb = UIGraphicsImageRenderer(size: thumbSize, format: format).image { _ in
            rendered.draw(in: CGRect(origin: .zero, size: thumbSize))
        }
        return thumb.jpegData(compressionQuality: 0.7)
    }
}
