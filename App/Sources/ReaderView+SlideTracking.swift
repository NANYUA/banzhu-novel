import SwiftUI

extension ReaderView {
    /// 覆盖时当前页保持原位，相邻页沿拖动方向进入。首末页向外拖动保留橡皮筋位移。
    func coverOffset(index: Int, current: Int, target: Int, width: CGFloat, isAtEdge: Bool) -> CGFloat {
        if index == current {
            return isAtEdge ? slideOffset : 0
        }
        return CGFloat(index - current) * width + (index == target ? slideOffset : 0)
    }
}
