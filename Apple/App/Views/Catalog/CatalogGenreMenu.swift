import AXiS
import SwiftUI

struct CatalogGenreMenu: View {
    @Environment(Database.self) private var database
    @Environment(UserSelections.self) private var selections

    @State private var genres: [ComiketGenre] = []
    @State private var selectableGenres: [ComiketGenre]?
    @State private var blueArchiveHalo: BlueArchiveHalo = .random()

    var body: some View {
        Menu {
            Button("Shared.All") {
                self.selections.genres.removeAll()
            }
            Divider()
            ForEach(selectableGenres ?? genres) { genre in
                Button {
                    selections.genres.formSymmetricDifference([genre])
                } label: {
                    if selections.genres.contains(genre) {
                        Label(genre.name, systemImage: "checkmark")
                    } else {
                        Text(genre.name)
                    }
                }
            }
        } label: {
            genreIcon(selections.genres)
        }
        .menuActionDismissBehavior(.disabled)
        .onChange(of: selections.map, initial: true) {
            reloadSelectableGenres()
        }
        .onChange(of: selections.date, initial: true) {
            reloadSelectableGenres()
        }
        .onChange(of: selections.genres) {
            blueArchiveHalo = .random()
        }
    }

    @ViewBuilder
    private func genreIcon(_ genres: Set<ComiketGenre>) -> some View {
        if genres.count == 1, let firstGenre = genres.first {
            let genreName = firstGenre.name
            switch genreName {
            case "男性向":
                ToolbarButtonLabel(
                    LocalizedStringKey(genreName),
                    image: .asset("Button.R18")
                )
            case "ブルーアーカイブ":
                ToolbarButtonLabel(
                    LocalizedStringKey(genreName),
                    image: .asset(blueArchiveHalo.imageName)
                )
            case "艦これ", "アズールレーン":
                ToolbarButtonLabel(
                    LocalizedStringKey(genreName),
                    image: .system("water.waves")
                )
            case "コスプレ":
                ToolbarButtonLabel(
                    LocalizedStringKey(genreName),
                    image: .system("tshirt")
                )
            default:
                ToolbarButtonLabel(
                    LocalizedStringKey(genreName),
                    image: .system("theatermask.and.paintbrush")
                )
            }
        } else if genres.count > 1 {
            ToolbarButtonLabel(
                "Shared.Genre.Multiple",
                image: .system("theatermask.and.paintbrush")
            )
        } else {
            ToolbarButtonLabel(
                "Shared.Genre",
                image: .system("theatermask.and.paintbrush")
            )
        }
    }

    private func reloadSelectableGenres() {
        if genres.isEmpty {
            genres = database.genres()
        }
        if let mapID = selections.map?.id, let dayID = selections.date?.id {
            Task {
                let genreIDs = await CatalogCache.fetchGenreIDs(
                    inMap: mapID,
                    onDay: dayID,
                    database: database
                )
                withAnimation(.smooth.speed(2.0)) {
                    selectableGenres = genres
                        .filter({ genreIDs.contains($0.id) })
                        .sorted(by: {$0.name < $1.name})
                }
            }
        } else {
            selectableGenres = nil
        }
    }
}
