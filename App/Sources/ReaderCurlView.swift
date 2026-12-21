import NovelCore
import SwiftUI
import UIKit

/// 原生纸张卷曲。UIKit 完成交互后才提交翻页，取消时保留原阅读位置。
struct ReaderCurlView: UIViewControllerRepresentable {
    let chapterPath: String
    let text: String
    let pages: [PageRange]
    let pageIndex: Int
    let configuration: PaginationConfiguration
    let onTurn: (PagePanTurn) -> Void
    let onCenterTap: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let controller = UIPageViewController(
            transitionStyle: .pageCurl,
            navigationOrientation: .horizontal,
            options: [
                .spineLocation: NSNumber(value: UIPageViewController.SpineLocation.min.rawValue),
            ]
        )
        context.coordinator.attach(to: controller)
        context.coordinator.synchronize()
        return controller
    }

    func updateUIViewController(_: UIPageViewController, context: Context) {
        context.coordinator.update(parent: self)
    }

    static func dismantleUIViewController(_ controller: UIPageViewController, coordinator: Coordinator) {
        coordinator.detach()
        controller.delegate = nil
        controller.dataSource = nil
    }
}

extension ReaderCurlView {
    @MainActor
    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        private var parent: ReaderCurlView
        private weak var controller: UIPageViewController?
        private var generation = 0
        private var transitionGeneration: Int?

        init(parent: ReaderCurlView) {
            self.parent = parent
        }

        func attach(to controller: UIPageViewController) {
            self.controller = controller
            controller.isDoubleSided = false
            controller.dataSource = self
            controller.delegate = self
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
            tap.cancelsTouchesInView = false
            controller.view.addGestureRecognizer(tap)
            controller.view.accessibilityCustomActions = [
                UIAccessibilityCustomAction(name: "下一页", target: self, selector: #selector(nextPage(_:))),
                UIAccessibilityCustomAction(name: "上一页", target: self, selector: #selector(previousPage(_:))),
            ]
            updateGestures()
        }

        func update(parent: ReaderCurlView) {
            let contentChanged = self.parent.chapterPath != parent.chapterPath || self.parent.text != parent.text
                || self.parent.pages != parent.pages || self.parent.configuration != parent.configuration
            if contentChanged {
                generation &+= 1
                transitionGeneration = nil
            }
            self.parent = parent
            updateGestures()
            synchronize()
        }

        func detach() {
            transitionGeneration = nil
            controller = nil
        }

        func synchronize() {
            guard transitionGeneration == nil, let controller,
                  parent.pages.indices.contains(parent.pageIndex)
            else { return }
            let visible = controller.viewControllers?.first as? CurlPageController
            guard visible?.pageIndex != parent.pageIndex || visible?.generation != generation else { return }
            controller.setViewControllers([makePage(at: parent.pageIndex)], direction: .forward, animated: false)
            updateGestures()
        }

        func pageViewController(
            _: UIPageViewController,
            viewControllerBefore viewController: UIViewController
        ) -> UIViewController? {
            adjacentPage(to: viewController, delta: -1)
        }

        func pageViewController(
            _: UIPageViewController,
            viewControllerAfter viewController: UIViewController
        ) -> UIViewController? {
            adjacentPage(to: viewController, delta: 1)
        }

        func pageViewController(
            _: UIPageViewController,
            willTransitionTo _: [UIViewController]
        ) {
            transitionGeneration = generation
        }

        func pageViewController(
            _: UIPageViewController,
            didFinishAnimating finished: Bool,
            previousViewControllers _: [UIViewController],
            transitionCompleted completed: Bool
        ) {
            finishTransition(completed: finished && completed)
        }

        private func updateGestures() {
            controller?.gestureRecognizers.forEach { gesture in
                // 系统点击翻页会与中央菜单区域冲突，点击统一交给 handleTap。
                gesture.isEnabled = gesture is UIPanGestureRecognizer && parent.configuration.pageTurnMode == .slide
            }
        }

        @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let view = controller?.view else { return }
            let location = gesture.location(in: view).x
            let width = view.bounds.width
            if location >= width / 3, location <= width * 2 / 3 {
                parent.onCenterTap()
            } else if parent.configuration.pageTurnMode == .tap {
                turn(forward: location > width / 2)
            }
        }

        @objc private func nextPage(_: UIAccessibilityCustomAction) -> Bool {
            turn(forward: true)
        }

        @objc private func previousPage(_: UIAccessibilityCustomAction) -> Bool {
            turn(forward: false)
        }

        @discardableResult
        private func turn(forward: Bool) -> Bool {
            guard transitionGeneration == nil, let controller,
                  let current = controller.viewControllers?.first as? CurlPageController,
                  current.generation == generation
            else { return false }
            let target = current.pageIndex + (forward ? 1 : -1)
            guard parent.pages.indices.contains(target) else { return false }
            transitionGeneration = generation
            controller.setViewControllers(
                [makePage(at: target)],
                direction: forward ? .forward : .reverse,
                animated: true
            ) { [weak self] completed in
                self?.finishTransition(completed: completed)
            }
            return true
        }

        private func finishTransition(completed: Bool) {
            guard let startingGeneration = transitionGeneration else { return }
            transitionGeneration = nil
            guard completed, startingGeneration == generation,
                  let visible = controller?.viewControllers?.first as? CurlPageController,
                  visible.generation == generation,
                  abs(visible.pageIndex - parent.pageIndex) == 1
            else {
                synchronize()
                return
            }
            parent.onTurn(visible.pageIndex > parent.pageIndex ? .next : .previous)
            updateGestures()
        }

        private func adjacentPage(to controller: UIViewController, delta: Int) -> UIViewController? {
            guard let page = controller as? CurlPageController, page.generation == generation else { return nil }
            let target = page.pageIndex + delta
            return parent.pages.indices.contains(target) ? makePage(at: target) : nil
        }

        private func makePage(at index: Int) -> CurlPageController {
            let range = parent.pages[index]
            let characters = Array(parent.text)
            let start = min(max(0, range.location), characters.count)
            let end = min(max(start, range.location + range.length), characters.count)
            let page = PageTextView(
                text: String(characters[start ..< end]),
                offset: 0,
                configuration: parent.configuration,
                onOffsetChange: { _ in }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
            let hosting = CurlPageController(pageIndex: index, generation: generation, rootView: page)
            hosting.safeAreaRegions = []
            hosting.view.backgroundColor = parent.configuration.backgroundStyle.uiColor(
                custom: parent.configuration.customBackgroundColor
            )
            return hosting
        }
    }
}

@MainActor
private final class CurlPageController: UIHostingController<AnyView> {
    let pageIndex: Int
    let generation: Int

    init(pageIndex: Int, generation: Int, rootView: some View) {
        self.pageIndex = pageIndex
        self.generation = generation
        super.init(rootView: AnyView(rootView))
    }

    @available(*, unavailable)
    dynamic required init?(coder _: NSCoder) {
        nil
    }
}
