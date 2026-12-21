import ComposableArchitecture
import NovelCore
import SwiftUI

extension ReaderView {
    func usesCoverTurning(_ viewStore: ViewStore<ReaderFeature.State, ReaderFeature.Action>) -> Bool {
        viewStore.config.pageTurnMode != .scroll
            && viewStore.config.pageTurnAnimation == .cover
            && !reduceMotion
            && !viewStore.pages.isEmpty
    }

    func usesCurlTurning(_ viewStore: ViewStore<ReaderFeature.State, ReaderFeature.Action>) -> Bool {
        viewStore.config.pageTurnMode != .scroll
            && viewStore.config.pageTurnAnimation == .curl
            && !reduceMotion
            && !viewStore.pages.isEmpty
            && viewStore.currentPageIndex >= 0
    }

    @ViewBuilder
    func readerGesture(
        _ content: some View,
        viewStore: ViewStore<ReaderFeature.State, ReaderFeature.Action>,
        availableWidth: CGFloat,
        onCenterTap: @escaping () -> Void
    ) -> some View {
        switch viewStore.config.pageTurnMode {
        case .slide:
            slideGesture(content, viewStore: viewStore, availableWidth: availableWidth, onCenterTap: onCenterTap)
        case .tap:
            tapGesture(content, viewStore: viewStore, availableWidth: availableWidth, onCenterTap: onCenterTap)
        case .scroll:
            scrollGesture(content, availableWidth: availableWidth, onCenterTap: onCenterTap)
        }
    }

    func coverPages(
        _ viewStore: ViewStore<ReaderFeature.State, ReaderFeature.Action>,
        availableWidth: CGFloat
    ) -> some View {
        let current = viewStore.currentPageIndex
        let target = current + (slideDirection == .next ? 1 : -1)
        return ForEach([current - 1, current, current + 1], id: \.self) { index in
            if viewStore.pages.indices.contains(index) {
                panPage(viewStore, pageIndex: index)
                    .offset(x: coverOffset(
                        index: index,
                        current: current,
                        target: target,
                        width: availableWidth,
                        isAtEdge: !viewStore.pages.indices.contains(target)
                    ))
                    .accessibilityHidden(index != current)
                    .zIndex(index == current ? 0 : 1)
            }
        }
    }

    private func panPage(
        _ viewStore: ViewStore<ReaderFeature.State, ReaderFeature.Action>,
        pageIndex: Int
    ) -> some View {
        PageTextView(
            text: pageText(at: pageIndex, in: viewStore),
            offset: 0,
            configuration: viewStore.config,
            onOffsetChange: { _ in }
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    private func pageText(
        at pageIndex: Int,
        in viewStore: ViewStore<ReaderFeature.State, ReaderFeature.Action>
    ) -> String {
        let pages = viewStore.pages
        let text = viewStore.displayText
        guard pages.indices.contains(pageIndex), !text.isEmpty else { return "" }
        let page = pages[pageIndex]
        let characters = Array(text)
        let start = min(page.location, characters.count)
        let end = min(page.location + page.length, characters.count)
        guard start < end else { return "" }
        return String(characters[start ..< end])
    }

    private func slideGesture(
        _ content: some View,
        viewStore: ViewStore<ReaderFeature.State, ReaderFeature.Action>,
        availableWidth: CGFloat,
        onCenterTap: @escaping () -> Void
    ) -> some View {
        content
            .gesture(DragGesture(minimumDistance: 10)
                .onChanged { value in trackSlide(value, viewStore: viewStore, availableWidth: availableWidth) }
                .onEnded { value in endSlide(value, viewStore: viewStore, availableWidth: availableWidth) })
            .simultaneousGesture(SpatialTapGesture().onEnded { value in
                if isCenterTap(value.location.x, width: availableWidth) {
                    onCenterTap()
                }
            })
            .accessibilityAction(named: "下一页") {
                requestPageTurn(.next, viewStore: viewStore, availableWidth: availableWidth)
            }
            .accessibilityAction(named: "上一页") {
                requestPageTurn(.previous, viewStore: viewStore, availableWidth: availableWidth)
            }
    }

    private func trackSlide(
        _ value: DragGesture.Value,
        viewStore: ViewStore<ReaderFeature.State, ReaderFeature.Action>,
        availableWidth: CGFloat
    ) {
        guard !isPageSettling else { return }
        slideIsHorizontal = slideIsHorizontal ?? (abs(value.translation.width) > abs(value.translation.height))
        guard slideIsHorizontal == true else { return }
        slideOffset = PagePanTracking.panOffset(
            fromDisplayedOffset: 0,
            translation: value.translation.width,
            availableWidth: availableWidth,
            pageIndex: viewStore.currentPageIndex,
            pageCount: viewStore.pages.count
        )
        slideDirection = slideOffset < 0 ? .next : .previous
    }

    private func endSlide(
        _ value: DragGesture.Value,
        viewStore: ViewStore<ReaderFeature.State, ReaderFeature.Action>,
        availableWidth: CGFloat
    ) {
        let wasHorizontal = slideIsHorizontal == true
        slideIsHorizontal = nil
        guard wasHorizontal, !isPageSettling else { return }
        let geometry = PagePanGeometry(
            availableWidth: availableWidth,
            pageIndex: viewStore.currentPageIndex,
            pageCount: viewStore.pages.count
        )
        let turn = PagePanTracking.turn(
            trackedOffset: slideOffset,
            translation: value.translation.width,
            predictedEndTranslation: value.predictedEndTranslation.width,
            geometry: geometry
        )
        settleSlide(turn, geometry: geometry, viewStore: viewStore)
    }

    private func settleSlide(
        _ turn: PagePanTurn,
        geometry: PagePanGeometry,
        viewStore: ViewStore<ReaderFeature.State, ReaderFeature.Action>
    ) {
        guard !reduceMotion, viewStore.config.pageTurnAnimation != .none else {
            if turn != .none {
                commitPageTurn(turn, viewStore: viewStore)
            }
            slideOffset = 0
            return
        }
        let targetOffset = PagePanTracking.targetOffset(for: turn, geometry: geometry)
        if turn != .none {
            slideDirection = turn
        }
        let generation = pageTurnGeneration
        let chapterPath = viewStore.chapterPath
        let configuration = viewStore.config
        isPageSettling = true
        withAnimation(slideSettleAnimation(), completionCriteria: .logicallyComplete) {
            slideOffset = targetOffset
        } completion: {
            guard pageTurnGeneration == generation else { return }
            guard viewStore.chapterPath == chapterPath,
                  viewStore.config == configuration, viewStore.currentPageIndex == geometry.pageIndex
            else {
                resetPageTurn()
                return
            }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                if turn != .none {
                    commitPageTurn(turn, viewStore: viewStore)
                }
                slideOffset = 0
                isPageSettling = false
            }
        }
    }

    func commitPageTurn(
        _ turn: PagePanTurn,
        viewStore: ViewStore<ReaderFeature.State, ReaderFeature.Action>
    ) {
        switch turn {
        case .next: viewStore.send(.nextPage)
        case .previous: viewStore.send(.prevPage)
        case .none: break
        }
    }

    func resetPageTurn() {
        pageTurnGeneration &+= 1
        slideOffset = 0
        slideIsHorizontal = nil
        slideDirection = .none
        isPageSettling = false
    }

    private func slideSettleAnimation() -> Animation {
        .timingCurve(0.22, 1, 0.36, 1, duration: 0.28)
    }

    private func tapGesture(
        _ content: some View,
        viewStore: ViewStore<ReaderFeature.State, ReaderFeature.Action>,
        availableWidth: CGFloat,
        onCenterTap: @escaping () -> Void
    ) -> some View {
        content.gesture(SpatialTapGesture().onEnded { value in
            let locationX = value.location.x
            if isCenterTap(locationX, width: availableWidth) {
                onCenterTap()
            } else if locationX < availableWidth / 2 {
                requestPageTurn(.previous, viewStore: viewStore, availableWidth: availableWidth)
            } else {
                requestPageTurn(.next, viewStore: viewStore, availableWidth: availableWidth)
            }
        })
    }

    private func requestPageTurn(
        _ turn: PagePanTurn,
        viewStore: ViewStore<ReaderFeature.State, ReaderFeature.Action>,
        availableWidth: CGFloat
    ) {
        guard !isPageSettling else { return }
        let geometry = PagePanGeometry(
            availableWidth: availableWidth,
            pageIndex: viewStore.currentPageIndex,
            pageCount: viewStore.pages.count
        )
        guard usesCoverTurning(viewStore) else {
            commitPageTurn(turn, viewStore: viewStore)
            return
        }
        guard PagePanTracking.targetOffset(for: turn, geometry: geometry) != 0 else { return }
        slideDirection = turn
        settleSlide(turn, geometry: geometry, viewStore: viewStore)
    }

    private func scrollGesture(
        _ content: some View,
        availableWidth: CGFloat,
        onCenterTap: @escaping () -> Void
    ) -> some View {
        content.simultaneousGesture(SpatialTapGesture().onEnded { value in
            if isCenterTap(value.location.x, width: availableWidth) {
                onCenterTap()
            }
        })
    }

    private func isCenterTap(_ locationX: CGFloat, width: CGFloat) -> Bool {
        locationX >= width / 3 && locationX <= width * 2 / 3
    }
}
