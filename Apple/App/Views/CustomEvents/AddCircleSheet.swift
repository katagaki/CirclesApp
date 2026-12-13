import AXiS
import PhotosUI
import RADiUS
import SwiftUI
import UIKit

struct AddCircleSheet: View {

    @Environment(\.dismiss) var dismiss
    @Environment(CustomEventStore.self) var customEvents
    @Environment(UserSelections.self) var selections
    @Environment(Unifier.self) var unifier

    let request: AddCircleRequest

    @State private var circleName: String = ""
    @State private var penName: String = ""
    @State private var descriptionText: String = ""
    @State private var memo: String = ""
    @State private var selectedColor: WebCatalogColor = .orange
    @State private var urlString: String = ""
    @State private var twitterURLString: String = ""
    @State private var pixivURLString: String = ""

    @State private var selectedMapID: Int?
    @State private var selectedSpace: CustomMapSpace?
    @State private var spaceSuffix: Int = -1

    @State private var cutPhotoItem: PhotosPickerItem?
    @State private var cutImage: UIImage?
    @State private var didRemoveCut: Bool = false

    @State private var isParsingImportedText: Bool = false
    @State private var isAutoDetectFailedAlertPresented: Bool = false
    @State private var isConfirmingDelete: Bool = false
    @State private var isSaving: Bool = false

    var isEditing: Bool {
        request.editingCircle != nil
    }

    var activeEvent: CustomEvent? {
        if let targetID = request.preselectedSpace?.eventID,
           let match = customEvents.events.first(where: { $0.id == targetID }) {
            return match
        }
        return customEvents.activeEvent
    }

    var selectedMap: CustomMap? {
        guard let event = activeEvent else { return nil }
        if let selectedMapID, let match = event.maps.first(where: { $0.id == selectedMapID }) {
            return match
        }
        if let currentMapID = selections.map?.id,
           let match = event.maps.first(where: { $0.id == currentMapID }) {
            return match
        }
        return event.maps.first
    }

    var canSave: Bool {
        guard !isSaving, !isParsingImportedText, activeEvent != nil, selectedMap != nil, selectedSpace != nil else {
            return false
        }
        return !circleName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Group {
                if let event = activeEvent, !event.maps.isEmpty {
                    Form {
                        if isParsingImportedText {
                            Section {
                                HStack(spacing: 12.0) {
                                    ProgressView()
                                    Text("CustomEvents.AddCircle.AnalyzingText")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }

                        basicInfoSection()
                        spaceSection(event: event)
                        colorSection()
                        detailsSection()
                        linksSection()

                        if isEditing {
                            Section {
                                Button("CustomEvents.AddCircle.Delete", role: .destructive) {
                                    isConfirmingDelete = true
                                }
                            }
                        }
                    }
                } else {
                    ContentUnavailableView {
                        Label("CustomEvents.NoMaps", systemImage: "map")
                    } description: {
                        Text("CustomEvents.AddCircle.ImportMapFirst")
                    }
                }
            }
            .navigationTitle(isEditing ? "CustomEvents.EditCircle.Title" : "CustomEvents.AddCircle.Title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Shared.Cancel", role: .cancel) {
                        dismiss()
                    }
                    .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Shared.Save") {
                            Task { await save() }
                        }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                    }
                }
            }
        }
        .interactiveDismissDisabled(isSaving)
        .task {
            await initializeFields()
        }
        .onChange(of: cutPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    cutImage = image
                    didRemoveCut = false
                }
            }
        }
        .alert("CustomEvents.VisualSearch.Failed.Title", isPresented: $isAutoDetectFailedAlertPresented) {
            Button("Shared.OK", role: .cancel) { }
        } message: {
            Text("CustomEvents.VisualSearch.Failed.Message")
        }
        .alert("CustomEvents.AddCircle.DeleteConfirm.Title", isPresented: $isConfirmingDelete) {
            Button("Shared.Cancel", role: .cancel) { }
            Button("Shared.Delete", role: .destructive) {
                Task { await deleteCircle() }
            }
        } message: {
            Text("CustomEvents.AddCircle.DeleteConfirm.Message")
        }
    }

    @ViewBuilder
    func basicInfoSection() -> some View {
        Section {
            HStack(alignment: .center, spacing: 14.0) {
                PhotosPicker(selection: $cutPhotoItem, matching: .images) {
                    ZStack {
                        if let cutImage {
                            Image(uiImage: cutImage)
                                .resizable()
                                .scaledToFill()
                        } else {
                            Color.primary.opacity(0.06)
                            VStack(spacing: 4.0) {
                                Image(systemName: "photo.badge.plus")
                                    .font(.title3)
                                    .foregroundStyle(.secondary)
                                Text("CustomEvents.AddCircle.Cut")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(width: 72.0, height: 102.0)
                    .clipShape(.rect(cornerRadius: 8.0, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8.0, style: .continuous)
                            .stroke(Color.primary.opacity(0.15), lineWidth: 1.0)
                    }
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 10.0) {
                    TextField("CustomEvents.AddCircle.NamePlaceholder", text: $circleName)
                        .font(.body.weight(.medium))
                    Divider()
                    TextField("CustomEvents.AddCircle.PenNamePlaceholder", text: $penName)
                        .font(.subheadline)
                    if cutImage != nil {
                        Button("CustomEvents.AddCircle.RemoveCut", role: .destructive) {
                            cutImage = nil
                            cutPhotoItem = nil
                            didRemoveCut = true
                        }
                        .font(.caption)
                    }
                }
            }
            .padding(.vertical, 4.0)
        }
    }

    @ViewBuilder
    func spaceSection(event: CustomEvent) -> some View {
        Section("CustomEvents.AddCircle.SpaceSection") {
            NavigationLink {
                SpacePickerView(
                    event: event,
                    selectedMapID: $selectedMapID,
                    selectedSpace: $selectedSpace
                )
            } label: {
                HStack {
                    Text("CustomEvents.AddCircle.Space")
                    Spacer()
                    if let selectedSpace {
                        HStack(spacing: 6.0) {
                            if let map = selectedMap, event.maps.count > 1 {
                                Text(map.hallName)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            CircleBlockPill(LocalizedStringKey(formattedSelectedSpace(selectedSpace)))
                        }
                    } else {
                        Text("CustomEvents.AddCircle.SelectSpace")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if selectedSpace != nil {
                Picker("CustomEvents.AddCircle.Subspace", selection: $spaceSuffix) {
                    Text("CustomEvents.AddCircle.Subspace.None").tag(-1)
                    Text(verbatim: "a").tag(0)
                    Text(verbatim: "b").tag(1)
                }
                .pickerStyle(.segmented)
            }
        }
    }

    @ViewBuilder
    func colorSection() -> some View {
        Section("Shared.SelectColor") {
            CircleColorPickerGrid(selectedColor: $selectedColor)
        }
    }

    @ViewBuilder
    func detailsSection() -> some View {
        Section("Shared.Description") {
            TextField(
                "CustomEvents.AddCircle.DescriptionPlaceholder",
                text: $descriptionText,
                axis: .vertical
            )
            .lineLimit(3...8)
        }
        Section("Shared.Memo.Favorites") {
            TextField(
                "Shared.Memo.Placeholder",
                text: $memo,
                axis: .vertical
            )
            .lineLimit(2...5)
        }
    }

    @ViewBuilder
    func linksSection() -> some View {
        Section("Shared.Links") {
            TextField("CustomEvents.AddCircle.WebsitePlaceholder", text: $urlString)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("CustomEvents.AddCircle.TwitterPlaceholder", text: $twitterURLString)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("CustomEvents.AddCircle.PixivPlaceholder", text: $pixivURLString)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
    }

    func formattedSelectedSpace(_ space: CustomMapSpace) -> String {
        let suffix = switch spaceSuffix {
        case 0: "a"
        case 1: "b"
        default: ""
        }
        return "\(space.displayName)\(suffix)"
    }

    func initializeFields() async {
        guard let event = activeEvent else { return }

        if let editing = request.editingCircle {
            circleName = editing.circleName
            penName = editing.penName
            descriptionText = editing.descriptionText
            memo = editing.memo
            selectedColor = editing.color
            urlString = editing.urlString
            twitterURLString = editing.twitterURLString
            pixivURLString = editing.pixivURLString
            selectedMapID = editing.mapID
            spaceSuffix = editing.spaceNumberSuffix
            if let map = event.maps.first(where: { $0.id == editing.mapID }) {
                selectedSpace = map.spaces.first(where: {
                    $0.blockID == editing.blockID && $0.spaceNumber == editing.spaceNumber
                })
            }
            cutImage = customEvents.cutImage(for: editing)
            return
        }

        if let preselected = request.preselectedSpace,
           let map = event.maps.first(where: { $0.id == preselected.mapID }) {
            selectedMapID = map.id
            selectedSpace = map.spaces.first(where: {
                $0.blockID == preselected.blockID && $0.spaceNumber == preselected.spaceNumber
            })
            if preselected.spaceNumberSuffix >= 0 {
                spaceSuffix = preselected.spaceNumberSuffix
            } else if map.supportsSubspaces {
                let existing = event.circles.filter {
                    $0.mapID == map.id && $0.blockID == preselected.blockID && $0.spaceNumber == preselected.spaceNumber
                }
                if existing.contains(where: { $0.spaceNumberSuffix == 0 }) && !existing.contains(where: { $0.spaceNumberSuffix == 1 }) {
                    spaceSuffix = 1
                } else {
                    spaceSuffix = 0
                }
            } else {
                spaceSuffix = -1
            }
        } else if let defaultMap = selectedMap {
            selectedMapID = defaultMap.id
            spaceSuffix = defaultMap.supportsSubspaces ? 0 : -1
        }

        if let importedText = request.importedText, !importedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            await parseImportedText(importedText, in: event)
        }
    }

    func parseImportedText(_ text: String, in event: CustomEvent) async {
        isParsingImportedText = true
        let parsed = await CustomCircleTextParser.parse(text: text, event: event)
        isParsingImportedText = false

        if let name = parsed.circleName, !name.isEmpty, circleName.isEmpty {
            circleName = name
        }
        if let author = parsed.penName, !author.isEmpty, penName.isEmpty {
            penName = author
        }

        if let matchedMap = parsed.matchedMap, let matchedSpace = parsed.matchedSpace {
            selectedMapID = matchedMap.id
            selectedSpace = matchedSpace
            if let suffix = parsed.spaceSuffix {
                spaceSuffix = suffix
            } else {
                spaceSuffix = matchedMap.supportsSubspaces ? 0 : -1
            }
            if let desc = parsed.descriptionText, !desc.isEmpty {
                descriptionText = desc
            } else {
                descriptionText = text
            }
        } else {
            descriptionText = text
            isAutoDetectFailedAlertPresented = true
        }
    }

    func save() async {
        guard let event = activeEvent, let map = selectedMap, let space = selectedSpace else { return }
        isSaving = true
        await customEvents.saveCircle(
            in: event.id,
            existingCircleID: request.editingCircle?.id,
            dayID: map.dayID,
            mapID: map.id,
            blockID: space.blockID,
            blockName: space.blockName,
            spaceNumber: space.spaceNumber,
            spaceNumberSuffix: spaceSuffix,
            circleName: circleName,
            penName: penName,
            descriptionText: descriptionText,
            memo: memo,
            color: selectedColor,
            cutImage: cutImage,
            removeExistingCut: didRemoveCut,
            urlString: urlString,
            twitterURLString: twitterURLString,
            pixivURLString: pixivURLString
        )
        dismiss()
    }

    func deleteCircle() async {
        guard let event = activeEvent, let editing = request.editingCircle else { return }
        isSaving = true
        await customEvents.deleteCircle(in: event.id, circleID: editing.id)
        if !unifier.sheetPath.isEmpty {
            unifier.sheetPath.removeLast()
        }
        dismiss()
    }
}
