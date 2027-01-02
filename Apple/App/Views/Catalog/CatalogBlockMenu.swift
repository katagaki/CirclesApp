import AXiS
import SwiftUI

struct CatalogBlockMenu: View {
    @Environment(Database.self) private var database
    @Environment(UserSelections.self) private var selections

    @State private var blocks: [ComiketBlock] = []
    @State private var selectableBlocks: [ComiketBlock]?
    @State private var isBlockPopoverPresented: Bool = false

    var body: some View {
        Button {
            isBlockPopoverPresented = true
        } label: {
            blockLabel()
        }
        .popover(isPresented: $isBlockPopoverPresented) {
            blockPopover()
                .presentationCompactAdaptation(.popover)
        }
        .onChange(of: selections.map, initial: true) {
            reloadSelectableBlocks()
        }
        .onChange(of: selections.date, initial: true) {
            reloadSelectableBlocks()
        }
        .onChange(of: selections.genres) {
            reloadSelectableBlocks()
        }
    }

    @ViewBuilder
    private func blockLabel() -> some View {
        if selections.blocks.count == 1, let firstBlock = selections.blocks.first {
            ToolbarButtonLabel(
                LocalizedStringKey(firstBlock.name),
                image: .system("rectangle.split.3x1")
            )
        } else if selections.blocks.count > 1 {
            ToolbarButtonLabel(
                "Shared.Block.Multiple",
                image: .system("rectangle.split.3x1")
            )
        } else {
            ToolbarButtonLabel(
                "Shared.Block",
                image: .system("rectangle.split.3x1")
            )
        }
    }

    @ViewBuilder
    private func blockPopover() -> some View {
        ScrollView {
            LazyVGrid(
                columns: Array(
                    repeating: .init(.flexible(), spacing: 8.0),
                    count: 5
                ),
                spacing: 8.0
            ) {
                ForEach(selectableBlocks ?? blocks) { block in
                    let isSelected = selections.blocks.contains(block)
                    Button {
                        toggle(block)
                    } label: {
                        Text(block.name)
                            .font(.body)
                            .fontWeight(.semibold)
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(
                                isSelected ? Color.accentColor : Color.primary.opacity(0.1),
                                in: .rect(cornerRadius: 20.0)
                            )
                            .aspectRatio(1.0, contentMode: .fit)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding([.horizontal, .top])
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                withAnimation(.smooth.speed(2.0)) {
                    selections.blocks.removeAll()
                }
            } label: {
                Text("Shared.All")
                    .fontWeight(.bold)
                    .padding(.vertical, 2.0)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .disabled(selections.blocks.isEmpty)
            .padding([.horizontal, .bottom])
            .padding(.top, 8.0)
        }
        .frame(width: 344.0)
        .frame(minHeight: 200.0, maxHeight: 360.0)
    }

    private func toggle(_ block: ComiketBlock) {
        withAnimation(.smooth.speed(2.0)) {
            selections.blocks.formSymmetricDifference([block])
        }
    }

    private func reloadSelectableBlocks() {
        if blocks.isEmpty {
            blocks = database.blocks()
        }
        if let mapID = selections.map?.id, let dayID = selections.date?.id {
            let selectedGenreIDs = selections.genres.isEmpty ? nil :
                Array(selections.genres.map({ (genre: ComiketGenre) in genre.id }))

            Task {
                let blockIDs = await CatalogCache.fetchBlockIDs(
                    inMap: mapID, onDay: dayID, withGenreIDs: selectedGenreIDs, database: database
                )
                withAnimation(.smooth.speed(2.0)) {
                    selectableBlocks = blocks
                        .filter({ blockIDs.contains($0.id) })
                        .sorted(by: {$0.name < $1.name})
                }
            }
        } else {
            selectableBlocks = nil
        }
    }
}
