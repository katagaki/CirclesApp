import Foundation
import SwiftData
import RADiUS

@ModelActor
actor FavoritesActor {

    func all(authToken: OpenIDToken) async -> (
        items: [UserFavorites.Response.FavoriteItem],
        wcIDMappedItems: [Int: UserFavorites.Response.FavoriteItem]
    ) {
        let request = urlRequestForReadersAPI(endpoint: "FavoriteCircles/", method: "GET", authToken: authToken)

        var wcIDMappedItems: [Int: UserFavorites.Response.FavoriteItem] = [:]
        var items: [UserFavorites.Response.FavoriteItem] = []
        if let (data, response) = try? await URLSession.shared.data(for: request),
           (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? true,
           let favorites = try? JSONDecoder().decode(UserFavorites.self, from: data) {
            items = favorites.response.list.sorted(by: {
                $0.favorite.color.rawValue < $1.favorite.color.rawValue
            })
            for favorite in items {
                wcIDMappedItems[favorite.circle.webCatalogID] = favorite
            }
            try? modelContext.transaction {
                try? modelContext.delete(model: CirclesFavorite.self)
                wcIDMappedItems.keys.forEach { webCatalogID in
                    if let favoriteItem = wcIDMappedItems[webCatalogID] {
                        let favorite = CirclesFavorite(
                            webCatalogID: webCatalogID,
                            favoriteItem: favoriteItem
                        )
                        modelContext.insert(favorite)
                    }
                }
                try? modelContext.save()
            }
        } else {
            return cached()
        }
        return (items, wcIDMappedItems)
    }

    func cached() -> (
        items: [UserFavorites.Response.FavoriteItem],
        wcIDMappedItems: [Int: UserFavorites.Response.FavoriteItem]
    ) {
        var wcIDMappedItems: [Int: UserFavorites.Response.FavoriteItem] = [:]
        var items: [UserFavorites.Response.FavoriteItem] = []
        if let cachedFavorites: [CirclesFavorite] = try? modelContext.fetch(FetchDescriptor<CirclesFavorite>()) {
            items = cachedFavorites
                .map({ $0.favoriteItem() })
                .sorted(by: {
                    $0.favorite.color.rawValue < $1.favorite.color.rawValue
                })
            for item in items {
                wcIDMappedItems[item.circle.webCatalogID] = item
            }
        }
        return (items, wcIDMappedItems)
    }

    func corporateFavorites(eventNumber: Int) -> [Int: CorporateFavoriteItem] {
        let descriptor = FetchDescriptor<CorporateFavorite>(
            predicate: #Predicate { $0.eventNumber == eventNumber }
        )
        guard let entries = try? modelContext.fetch(descriptor) else { return [:] }
        var mapped: [Int: CorporateFavoriteItem] = [:]
        for entry in entries {
            mapped[entry.boothID] = entry.item()
        }
        return mapped
    }

    func saveCorporateFavorite(
        eventNumber: Int,
        boothID: Int,
        color: WebCatalogColor,
        memo: String
    ) -> [Int: CorporateFavoriteItem] {
        let descriptor = FetchDescriptor<CorporateFavorite>(
            predicate: #Predicate {
                $0.eventNumber == eventNumber && $0.boothID == boothID
            }
        )
        if let existing = try? modelContext.fetch(descriptor), let first = existing.first {
            first.colorRawValue = color.rawValue
            first.memo = memo
            first.updateDate = .now
            for duplicate in existing.dropFirst() {
                modelContext.delete(duplicate)
            }
        } else {
            modelContext.insert(
                CorporateFavorite(
                    eventNumber: eventNumber,
                    boothID: boothID,
                    color: color,
                    memo: memo,
                    updateDate: .now
                )
            )
        }
        try? modelContext.save()
        return corporateFavorites(eventNumber: eventNumber)
    }

    func deleteCorporateFavorite(eventNumber: Int, boothID: Int) -> [Int: CorporateFavoriteItem] {
        let descriptor = FetchDescriptor<CorporateFavorite>(
            predicate: #Predicate {
                $0.eventNumber == eventNumber && $0.boothID == boothID
            }
        )
        if let existing = try? modelContext.fetch(descriptor) {
            for entry in existing {
                modelContext.delete(entry)
            }
            try? modelContext.save()
        }
        return corporateFavorites(eventNumber: eventNumber)
    }

    func add(
        _ webCatalogID: Int,
        to color: WebCatalogColor,
        memo: String = "",
        authToken: OpenIDToken
    ) async -> Bool {
        await save(webCatalogID, to: color, memo: memo, method: "POST", authToken: authToken)
    }

    func update(
        _ webCatalogID: Int,
        to color: WebCatalogColor,
        memo: String,
        authToken: OpenIDToken
    ) async -> Bool {
        await save(webCatalogID, to: color, memo: memo, method: "PUT", authToken: authToken)
    }

    private func save(
        _ webCatalogID: Int,
        to color: WebCatalogColor,
        memo: String,
        method: String,
        authToken: OpenIDToken
    ) async -> Bool {
        let request = urlRequestForReadersAPI(
            endpoint: "Favorite",
            method: method,
            parameters: [
                "access_token": authToken.accessToken,
                "wcid": String(webCatalogID),
                "color": String(color.rawValue),
                "memo": memo
                ],
            authToken: authToken
        )

        if let (data, _) = try? await URLSession.shared.data(for: request),
           let response = try? JSONDecoder().decode(UserCircleWithFavorite.self, from: data) {
            if response.status == "success" {
                if let circle = response.response.circle,
                   let favorite = response.response.favorite {
                    let favoriteItem = UserFavorites.Response.FavoriteItem(
                        circle: circle, favorite: favorite
                    )
                    deleteCached(webCatalogID)
                    modelContext.insert(
                        CirclesFavorite(
                            webCatalogID: webCatalogID,
                            favoriteItem: favoriteItem
                        )
                    )
                }
                return true
            }
        }
        return false
    }

    func delete(
        _ webCatalogID: Int,
        authToken: OpenIDToken
    ) async -> Bool {
        let request = urlRequestForReadersAPI(
            endpoint: "Favorite",
            method: "DELETE",
            parameters: [
                "access_token": authToken.accessToken,
                "wcid": String(webCatalogID)
                ],
            authToken: authToken
        )

        if let (data, _) = try? await URLSession.shared.data(for: request),
           let response = try? JSONDecoder().decode(UserResponse.self, from: data) {
            if response.status == "success" {
                deleteCached(webCatalogID)
                return true
            }
        }
        return false
    }

    private func deleteCached(_ webCatalogID: Int) {
        let fetchDescriptor = FetchDescriptor<CirclesFavorite>(
            predicate: #Predicate<CirclesFavorite> {
                $0.webCatalogID == webCatalogID
            }
        )
        if let matchedFavorites = try? modelContext.fetch(fetchDescriptor) {
            try? modelContext.transaction {
                matchedFavorites.forEach {
                    modelContext.delete($0)
                }
                try? modelContext.save()
            }
        }
    }

    func urlRequestForReadersAPI(
        endpoint: String,
        method: String = "POST",
        parameters: [String: String] = [:],
        authToken: OpenIDToken
    ) -> URLRequest {
        var endpointComponents = URLComponents(string: "\(circleMsAPIEndpoint)/v2/Readers/\(endpoint)")!

        if parameters.keys.count > 0 {
            var queryItems: [URLQueryItem] = []
            for (key, value) in parameters {
                queryItems.append(URLQueryItem(name: key, value: value))
            }
            endpointComponents.queryItems = queryItems
            endpointComponents.percentEncodedQuery = endpointComponents.percentEncodedQuery?
                .replacingOccurrences(of: "+", with: "%2B")
        }

        if let endpoint = endpointComponents.url {
            var request = URLRequest(url: endpoint, timeoutInterval: circleMsAPITimeout)
            request.httpMethod = method
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(authToken.accessToken)", forHTTPHeaderField: "Authorization")
            return request
        } else {
            fatalError("Fatal error when trying to get URL request for Favorites API")
        }
    }
}
