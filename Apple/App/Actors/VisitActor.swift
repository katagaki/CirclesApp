import Foundation
import SwiftData

@ModelActor
actor VisitActor {

    func toggleVisit(circleID: Int, eventNumber: Int) {
        let fetchDescriptor = FetchDescriptor<CirclesVisitEntry>(
            predicate: #Predicate {
                $0.circleID == circleID && $0.eventNumber == eventNumber
            }
        )
        if let existingVisits = try? modelContext.fetch(fetchDescriptor) {
            if existingVisits.isEmpty {
                modelContext.insert(
                    CirclesVisitEntry(eventNumber: eventNumber,
                                      circleID: circleID,
                                      visitDate: .now)
                )
            } else {
                for visit in existingVisits {
                    modelContext.delete(visit)
                }
            }
        }
        try? modelContext.save()
    }

    func markVisited(circleID: Int, eventNumber: Int) {
        let fetchDescriptor = FetchDescriptor<CirclesVisitEntry>(
            predicate: #Predicate {
                $0.circleID == circleID && $0.eventNumber == eventNumber
            }
        )
        guard (try? modelContext.fetchCount(fetchDescriptor)) == 0 else { return }
        modelContext.insert(CirclesVisitEntry(eventNumber: eventNumber, circleID: circleID, visitDate: .now))
        try? modelContext.save()
    }

    func toggleCorporateVisit(boothID: Int, eventNumber: Int) {
        let fetchDescriptor = FetchDescriptor<CorporateVisitEntry>(
            predicate: #Predicate {
                $0.boothID == boothID && $0.eventNumber == eventNumber
            }
        )
        if let existingVisits = try? modelContext.fetch(fetchDescriptor) {
            if existingVisits.isEmpty {
                modelContext.insert(
                    CorporateVisitEntry(eventNumber: eventNumber, boothID: boothID, visitDate: .now)
                )
            } else {
                for visit in existingVisits {
                    modelContext.delete(visit)
                }
            }
        }
        try? modelContext.save()
    }

    func markCorporateVisited(boothID: Int, eventNumber: Int) {
        let fetchDescriptor = FetchDescriptor<CorporateVisitEntry>(
            predicate: #Predicate {
                $0.boothID == boothID && $0.eventNumber == eventNumber
            }
        )
        guard (try? modelContext.fetchCount(fetchDescriptor)) == 0 else { return }
        modelContext.insert(CorporateVisitEntry(eventNumber: eventNumber, boothID: boothID, visitDate: .now))
        try? modelContext.save()
    }
}
