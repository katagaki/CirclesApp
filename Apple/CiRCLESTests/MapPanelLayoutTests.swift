import CoreGraphics
import SwiftUI
import Testing
@testable import CiRCLES

struct MapPanelLayoutTests {
    let landscape = MapPanelLayout(CGSize(width: 1376, height: 980))
    let portrait = MapPanelLayout(CGSize(width: 1032, height: 1324))
    let narrow = MapPanelLayout(CGSize(width: 744, height: 1133))

    @Test func automaticPlacementAndTemporaryFallback() {
        #expect(landscape.placement(for: .automatic) == .left)
        #expect(portrait.placement(for: .automatic) == .bottom)
        #expect(narrow.placement(for: .automatic) == .bottom)
        let state = MapPanelState(placement: .right)
        #expect(narrow.expandedFrame(state).width == narrow.bounds.width)
        #expect(landscape.expandedFrame(state).maxX == landscape.bounds.maxX)
        #expect(portrait.expandedFrame(state).width == MapPanelLayout.sideWidth)
    }

    @Test func panelClearsTheToolbarOnUnfoldedDuo() {
        let size = CGSize(width: 867, height: 635)
        let controlBottom: CGFloat = 70
        let layout = MapPanelLayout(size, controlBottom: controlBottom)
        for placement in [MapPanelPlacement.automatic, .left, .right, .floating] {
            let state = MapPanelState(placement: placement, anchor: .zero)
            #expect(layout.expandedFrame(state).minY - controlBottom == 12)
        }
        #expect(layout.bounds.maxY == MapPanelLayout(size).bounds.maxY)
        #expect(MapPanelLayout(size).bounds.minY == 56)
    }

    @Test func minimizeTargetIsConcentricWithCorner() {
        let centerInset = MapPanelLayout.targetInset + MapPanelLayout.targetSize / 2
        #expect(centerInset == MapPanelLayout.cornerRadius)
        #expect(centerInset - MapPanelLayout.minimizeDiameter / 2 == 12)
        #expect(MapPanelLayout.targetSize >= 44)
    }

    @Test(arguments: MapPanelPlacement.allCases)
    func keepPanelInBounds(_ placement: MapPanelPlacement) {
        let state = MapPanelState(placement: placement)
        let shortWindow = MapPanelLayout(CGSize(width: 865, height: 375))
        for layout in [landscape, portrait, narrow, shortWindow] {
            let start = layout.expandedFrame(state)
            #expect(layout.bounds.contains(start))
            let grip = CGPoint(x: start.midX, y: start.minY + MapPanelLayout.cornerRadius)
            for direction: CGFloat in [-1, 1] {
                let delta = CGSize(width: 1600 * direction, height: -1400 * direction)
                let move = layout.move(start, state: state, translation: delta, grab: grip)
                let resized = layout.resize(move.frame, translation: delta)
                #expect(layout.bounds.contains(move.frame))
                #expect(layout.bounds.contains(resized))
                #expect(resized.origin == move.frame.origin)
            }
        }
    }

    @Test func dragKeepsGripUnderFingerAndSnapsPastAnEdge() {
        let state = MapPanelState(placement: .left)
        let start = landscape.expandedFrame(state)
        let grip = CGPoint(x: start.midX, y: start.minY + MapPanelLayout.cornerRadius)
        func move(_ horizontal: CGFloat, _ vertical: CGFloat) -> (frame: CGRect, dock: MapPanelPlacement?) {
            let delta = CGSize(width: horizontal, height: vertical)
            return landscape.move(start, state: state, translation: delta, grab: grip)
        }
        let floating = move(155, 120)
        #expect(floating.dock == nil)
        #expect(floating.frame.midX == start.midX + 155)
        #expect(floating.frame.minY == start.minY + 120)
        #expect(move(-40, 50).dock == .left)
        #expect(move(1150, 20).dock == .right)
        #expect(move(400, 550).dock == .bottom)
        let left = narrow.move(narrow.expandedFrame(state), state: state,
                               translation: CGSize(width: -900, height: -150), grab: grip)
        #expect(left.dock == nil)
    }

    @Test func resizingKeepsTheOppositeCornerAndRestoresAfterRotation() {
        var state = MapPanelState(placement: .floating, anchor: CGPoint(x: 0.25, y: 0.125))
        let start = landscape.expandedFrame(state)
        let frame = landscape.resize(start, translation: CGSize(width: 114, height: 45))
        #expect(frame.size == CGSize(width: 490, height: 709))
        #expect(frame.origin == start.origin)
        state.size = frame.size
        state.anchor = landscape.anchor(for: frame)
        #expect(portrait.bounds.contains(portrait.expandedFrame(state)))
        #expect(landscape.expandedFrame(state) == frame)
    }

    @Test(arguments: [216, 338, 476])
    func minimizedBarSlidesOnlyAlongBottom(_ width: CGFloat) {
        var state = MapPanelState(placement: .floating, isMinimized: true)
        let expanded = landscape.expandedFrame(state)
        let bar = landscape.barFrame(width: width, position: state.barPosition)
        #expect(bar.midX == landscape.bounds.midX)
        #expect(bar.maxY == landscape.bounds.maxY)
        let move = landscape.move(bar, state: state, translation: CGSize(width: 1600, height: -700), grab: bar.origin)
        #expect(move.dock == nil)
        #expect(move.frame.maxX == landscape.bounds.maxX)
        #expect(move.frame.maxY == landscape.bounds.maxY)
        state.barPosition = landscape.anchor(for: move.frame).x
        let rotated = narrow.barFrame(width: width, position: state.barPosition)
        #expect(rotated.maxX == narrow.bounds.maxX)
        #expect(rotated.maxY == narrow.bounds.maxY)
        state.isMinimized = false
        #expect(landscape.expandedFrame(state) == expanded)
    }

    @Test func compactSheetAndPanelPreserveMinimization() {
        let unifier = Unifier()
        unifier.panelLayout = landscape
        unifier.updateDisplayMode(.panel)
        #expect(unifier.panelDock == .left)
        unifier.panel.isMinimized = true
        #expect(unifier.panelDock == nil)
        unifier.updateDisplayMode(.sheet)
        #expect(unifier.isPresenting && unifier.isMinimized)
        unifier.updateDisplayMode(.panel)
        #expect(unifier.panel.isMinimized && !unifier.isPresenting)
        unifier.append(.routePriority)
        #expect(!unifier.panel.isMinimized)
        #expect(unifier.sheetPath.last == .routePriority)
        #expect(unifier.panelDock == .left)
    }
}
