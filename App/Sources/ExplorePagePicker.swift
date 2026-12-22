import SwiftUI
import UIKit

/// 书城分类页码选择器。
///
/// 总页数未知时只允许跳到当前已经观测到的页码上界，界面明确标注未知状态，
/// 不把可见页码上界当成源站总页数。
struct ExplorePagePicker: View {
    let currentPage: Int
    let totalPages: Int?
    let maximumObservedPage: Int?
    let isLoading: Bool
    let onSelect: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var batchStart: Int
    @State private var pageInput: String
    @State private var validationMessage: String?

    private let batchSize = 100

    init(
        currentPage: Int,
        totalPages: Int?,
        maximumObservedPage: Int?,
        isLoading: Bool,
        onSelect: @escaping (Int) -> Void
    ) {
        self.currentPage = currentPage
        self.totalPages = totalPages
        self.maximumObservedPage = maximumObservedPage
        self.isLoading = isLoading
        self.onSelect = onSelect
        _batchStart = State(initialValue: Self.batchStart(for: currentPage))
        _pageInput = State(initialValue: String(currentPage))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.lg) {
                    statusCard
                    inputCard
                    pageGrid
                    batchControls
                }
                .padding(DesignTokens.Spacing.md)
            }
            .background(AppTheme.Surface.page)
            .navigationTitle("选择页码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        dismiss()
                    }
                    .disabled(isLoading)
                }
            }
            .onAppear {
                syncPageState()
            }
            .onChange(of: currentPage) { _, _ in
                syncPageState()
            }
        }
    }
}

private extension ExplorePagePicker {
    var pageLimit: Int {
        max(currentPage, totalPages ?? maximumObservedPage ?? currentPage)
    }

    var pageRange: ClosedRange<Int> {
        let start = min(max(1, batchStart), pageLimit)
        let end = min(pageLimit, start + batchSize - 1)
        return start ... end
    }

    var hasPreviousBatch: Bool {
        batchStart > 1
    }

    var hasNextBatch: Bool {
        pageRange.upperBound < pageLimit
    }

    var statusCard: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.xs) {
                Text("当前第 \(currentPage) 页")
                    .font(.headline)
                    .foregroundStyle(.primary)

                Spacer(minLength: DesignTokens.Spacing.xs)

                if let totalPages {
                    Text("共 \(totalPages) 页")
                        .font(.body)
                        .foregroundStyle(.primary)
                } else {
                    Text("总页数未知")
                        .font(.body)
                        .foregroundStyle(.primary)
                }
            }

            if totalPages == nil {
                Text("可跳转到已发现的第 1–\(pageLimit) 页，继续浏览后会发现更多页码。")
                    .font(.body)
                    .foregroundStyle(.primary)
            }
        }
        .padding(DesignTokens.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.Surface.card, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(statusAccessibilityLabel)
    }

    var inputCard: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            Text("输入页码")
                .font(.headline)
                .foregroundStyle(.primary)

            HStack(spacing: DesignTokens.Spacing.sm) {
                TextField("页码", text: $pageInput)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                    .frame(minHeight: 44)
                    .accessibilityLabel("输入页码")
                    .accessibilityValue(pageInput)

                Button("跳转") {
                    submitInput()
                }
                .font(.body.weight(.medium))
                .foregroundStyle(Color.white)
                .frame(minWidth: 72, minHeight: 44)
                .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
                .buttonStyle(PressableCardButtonStyle(
                    shape: AnyShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
                ))
                .disabled(isLoading)
                .accessibilityHint("跳转到输入的页码")
            }

            if let validationMessage {
                Text(validationMessage)
                    .font(.body)
                    .foregroundStyle(.primary)
            }
        }
        .padding(DesignTokens.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.Surface.card, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
    }

    var pageGrid: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            Text("页码")
                .font(.headline)
                .foregroundStyle(.primary)

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 64), spacing: DesignTokens.Spacing.sm)],
                spacing: DesignTokens.Spacing.sm
            ) {
                ForEach(pageRange, id: \.self) { page in
                    pageButton(page)
                }
            }
        }
        .padding(DesignTokens.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.Surface.card, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
    }

    func pageButton(_ page: Int) -> some View {
        let isSelected = page == currentPage
        return Button {
            select(page)
        } label: {
            Text(String(page))
                .font(.body.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    isSelected ? AppTheme.accent : AppTheme.Surface.inset,
                    in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                )
        }
        .buttonStyle(PressableCardButtonStyle(
            shape: AnyShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
        ))
        .disabled(isLoading)
        .accessibilityLabel("第 \(page) 页")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    var batchControls: some View {
        HStack(spacing: DesignTokens.Spacing.sm) {
            Button("上一组") {
                batchStart = max(1, batchStart - batchSize)
            }
            .font(.body)
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(AppTheme.Surface.card, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
            .buttonStyle(PressableCardButtonStyle(
                shape: AnyShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
            ))
            .disabled(!hasPreviousBatch || isLoading)

            Button("下一组") {
                batchStart = min(
                    Self.batchStart(for: pageRange.upperBound + 1),
                    pageLimit
                )
            }
            .font(.body)
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(AppTheme.Surface.card, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
            .buttonStyle(PressableCardButtonStyle(
                shape: AnyShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
            ))
            .disabled(!hasNextBatch || isLoading)
        }
    }

    var statusAccessibilityLabel: String {
        if let totalPages {
            return "当前第 \(currentPage) 页，共 \(totalPages) 页"
        }
        return "当前第 \(currentPage) 页，总页数未知，已发现到第 \(pageLimit) 页"
    }

    func showValidationError(_ message: String) {
        validationMessage = message
        UIAccessibility.post(notification: .announcement, argument: message)
    }

    func submitInput() {
        let normalizedInput = pageInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let page = Int(normalizedInput), page > 0 else {
            showValidationError("请输入有效的页码。")
            return
        }
        guard page <= pageLimit else {
            showValidationError("请输入 1 到第 \(pageLimit) 页之间的页码。")
            return
        }
        validationMessage = nil
        select(page)
    }

    func select(_ page: Int) {
        guard !isLoading else { return }
        pageInput = String(page)
        validationMessage = nil
        onSelect(page)
        dismiss()
    }

    func syncPageState() {
        pageInput = String(currentPage)
        batchStart = Self.batchStart(for: currentPage)
        validationMessage = nil
    }

    static func batchStart(for page: Int) -> Int {
        let safePage = max(1, page)
        return ((safePage - 1) / 100) * 100 + 1
    }
}

#Preview {
    ExplorePagePicker(
        currentPage: 37,
        totalPages: nil,
        maximumObservedPage: 84,
        isLoading: false,
        onSelect: { _ in }
    )
}
