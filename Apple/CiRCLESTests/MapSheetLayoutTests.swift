import SwiftUI
import Testing
@testable import CiRCLES

@MainActor
struct MapSheetLayoutTests {
    @Test func landscapeSheetPreservesPortraitHeightAndMapInteraction() {
        let unifier = Unifier()
        unifier.show()
        #expect(unifier.sheetDetents == [.height(88), .height(360), .large])
        unifier.updateDisplayMode(.landscapeSheet)
        #expect(unifier.sheetDetents == [.height(88), .large])
        #expect(unifier.isLandscapeBar && unifier.usesWidePanel)
        #expect(unifier.safeAreaHeight == 68)
        #expect(unifier.presentsMyComiketFromPanel)

        unifier.presentedControlMenu = .hall
        unifier.expand()
        #expect(unifier.selectedDetent == .large)
        #expect(unifier.presentedControlMenu == nil)
        #expect(unifier.safeAreaHeight == 0)
        unifier.revealMap()
        #expect(unifier.isLandscapeBar)
        unifier.updateDisplayMode(.sheet)
        #expect(unifier.selectedDetent == .height(360))
        #expect(!unifier.usesWidePanel)
    }

    @Test func rotatingDoesNotPresentAHiddenSheet() {
        let unifier = Unifier()
        unifier.updateDisplayMode(.landscapeSheet)
        #expect(!unifier.isPresenting && unifier.safeAreaHeight == 0)
        unifier.updateDisplayMode(.sheet)
        #expect(!unifier.isPresenting)
        unifier.show()
        unifier.selectedDetent = .large
        unifier.updateDisplayMode(.landscapeSheet)
        #expect(unifier.isLandscapeExpanded)
        unifier.hide()
        #expect(!unifier.isLandscapeExpanded)
        unifier.updateDisplayMode(.sheet)
        #expect(!unifier.isPresenting)
        #expect(unifier.selectedDetent == .large)
    }

    @Test func navigatingFromTheMapUsesSupportedDetents() {
        let unifier = Unifier()
        unifier.show()
        unifier.selectedDetent = unifier.compactDetent
        unifier.updateDisplayMode(.landscapeSheet)
        unifier.append(.routePriority)
        #expect(unifier.selectedDetent == .large)
        unifier.revealMap()
        #expect(unifier.sheetPath == [.routePriority])
        unifier.expand()
        unifier.closeRouteScreen(.routePriority)
        #expect(unifier.isLandscapeBar && unifier.sheetPath.isEmpty)
        unifier.updateDisplayMode(.sheet)
        #expect(unifier.isMinimized)
        unifier.expand()
        #expect(unifier.selectedDetent == .height(360))
    }

    @Test func foldedAndUnfoldedMapKeepNavigation() {
        let unifier = Unifier()
        unifier.show()
        unifier.updateDisplayMode(.landscapeSheet)
        unifier.append(.routePriority)
        unifier.updateDisplayMode(.panel)
        #expect(!unifier.panel.isMinimized && !unifier.isPresenting)
        unifier.updateDisplayMode(.landscapeSheet)
        #expect(unifier.isPresenting && unifier.sheetDetents.contains(unifier.selectedDetent))
        #expect(unifier.sheetPath == [.routePriority])
        unifier.revealMap()
        unifier.updateDisplayMode(.panel)
        #expect(unifier.panel.isMinimized)
    }

    @Test func localMenusStayAboveTheBarOnShortScreens() {
        let unifier = Unifier()
        unifier.controlFrame = CGRect(x: 16, y: 24, width: 180, height: 44)
        unifier.show()
        unifier.updateDisplayMode(.landscapeSheet)
        for window in [CGSize(width: 667, height: 375), CGSize(width: 874, height: 402)] {
            unifier.windowSize = window
            let menuBottom = unifier.controlFrame.minY + unifier.availableMenuHeight
            let barTop = window.height - unifier.compactBarHeight - 28
            #expect(menuBottom <= barTop - 12)
        }
    }

    @Test func eventMenuLeavesRoomForTheMapActionsAndClock() {
        let unifier = Unifier()
        unifier.controlFrame = CGRect(x: 20, y: 24, width: 180, height: 44)
        unifier.mapActionsFrame = CGRect(x: 519, y: 24, width: 128, height: 44)
        #expect(unifier.availableMenuWidth == 487)
        unifier.mapActionsFrame = CGRect(x: 449, y: 24, width: 198, height: 44)
        #expect(unifier.availableMenuWidth == 417)
        unifier.controlFrame = CGRect(x: 467, y: 24, width: 180, height: 44)
        unifier.mapActionsFrame = CGRect(x: 20, y: 24, width: 128, height: 44)
        #expect(unifier.availableMenuWidth == 487)
    }

    @Test func attachmentSearchKeepsTheSheetHiddenUntilItFinishes() {
        let unifier = Unifier()
        unifier.pendingAttachmentData = Data([1])
        unifier.updateDisplayMode(.landscapeSheet)
        unifier.show()
        #expect(!unifier.isPresenting)
        unifier.pendingAttachmentData = nil
        unifier.show()
        #expect(unifier.isLandscapeBar && unifier.isPresenting)
    }

    @Test func toolbarAdaptsToSheetAndClockWidths() {
        let pro = MapSheetLayout.preferredWidth(in: 874)
        let small = MapSheetLayout.preferredWidth(in: 667)
        #expect(pro == 720)
        #expect(small == 635)
        var sheet = MapSheetLayout(width: pro, clockWidth: 76)
        #expect(sheet.tabs(collapsed: false, selection: .circles) == .labels)
        sheet.clockWidth = 108
        #expect(sheet.tabs(collapsed: false, selection: .circles) == .icons)
        #expect(sheet.tabs(collapsed: true, selection: .circles) == .labels)
        sheet.width = small
        sheet.clockWidth = 92
        #expect(sheet.tabs(collapsed: false, selection: .circles) == .icons)
        #expect(sheet.tabs(collapsed: true, selection: .favorites) == .labels)
        sheet.width = 540
        #expect(sheet.tabs(collapsed: false, selection: .circles) == .menu)
        #expect(sheet.tabs(collapsed: true, selection: .circles) == .labels)
        #expect(sheet.tabs(collapsed: true, selection: .favorites) == .icons)
        #expect(sheet.tabs(collapsed: true, selection: .buys) == .icons)
    }
}
