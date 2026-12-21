import NovelCore
import SwiftUI

/// 阅读设置中的逐页转场。
extension ReaderView {
    /// 翻页转场：Reduce Motion 下退化为纯透明度（§13）。
    func pageTransition(
        for animation: PageTurnAnimation,
        direction: PageTurnDirection
    ) -> AnyTransition {
        guard animation != .none else { return .identity }
        if reduceMotion {
            return .opacity
        }
        switch animation {
        case .none:
            return .identity
        case .cover:
            if direction == .forward {
                return .asymmetric(
                    insertion: .move(edge: .trailing),
                    removal: .move(edge: .leading)
                )
            } else {
                return .asymmetric(
                    insertion: .move(edge: .leading),
                    removal: .move(edge: .trailing)
                )
            }
        case .curl:
            return .opacity
        }
    }

    /// 系统 page curl 由 UIPageViewController 驱动。此处为无动画与覆盖模式提供轻量转场。
    func pageAnimation(for animation: PageTurnAnimation) -> Animation? {
        guard animation != .none else { return nil }
        if reduceMotion {
            return .easeInOut(duration: 0.2)
        }
        switch animation {
        case .none:
            return nil
        case .cover:
            return .easeOut(duration: 0.22)
        case .curl:
            return nil
        }
    }
}
