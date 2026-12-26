enum SharedMapStatus {
    case new
    case update
    case upToDate
    case replacesEdits
    case older

    init(package: SharedMapPackage, existing: CustomEvent?) {
        guard let existing else {
            self = .new
            return
        }
        let localRevision = existing.revision ?? 1
        if existing.hasSameMaps(as: package) {
            self = .upToDate
        } else if localRevision != existing.importedRevision {
            self = .replacesEdits
        } else if package.revision < localRevision {
            self = .older
        } else {
            self = .update
        }
    }
}

private extension CustomEvent {

    func hasSameMaps(as package: SharedMapPackage) -> Bool {
        let withoutFilenames = { (maps: [CustomMap]) in
            maps.map { map in
                var map = map
                map.filename = ""
                return map
            }
        }
        return withoutFilenames(maps) == withoutFilenames(package.maps)
    }
}
