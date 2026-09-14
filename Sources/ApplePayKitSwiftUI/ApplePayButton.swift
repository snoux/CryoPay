#if os(iOS)
import ApplePayKit
import PassKit
import SwiftUI

/// SwiftUI 使用的 Apple Pay 官方样式按钮。
///
/// 此组件只负责展示按钮并转发点击事件，不会自动创建或执行支付。
/// 如需完全自定义界面，可直接调用 `ApplePayClient`，无需使用此组件。
@available(iOS 16.0, *)
@MainActor
public struct ApplePayButton: View {
    /// 按钮显示的官方文案样式，例如 `.buy`、`.checkout` 或 `.subscribe`。
    public let label: PayWithApplePayButtonLabel

    /// 按钮外观，例如 `.automatic`、`.black`、`.white` 或 `.whiteOutline`。
    public let style: PayWithApplePayButtonStyle

    private let action: @MainActor () -> Void

    /// 创建 SwiftUI Apple Pay 按钮。
    /// - Parameters:
    ///   - label: 官方按钮文案样式，默认使用 `.buy`。
    ///   - style: 官方按钮外观，默认跟随当前环境。
    ///   - action: 用户点击按钮时执行的操作，通常在这里调用 `ApplePayClient`。
    public init(
        _ label: PayWithApplePayButtonLabel = .buy,
        style: PayWithApplePayButtonStyle = .automatic,
        action: @escaping @MainActor () -> Void
    ) {
        self.label = label
        self.style = style
        self.action = action
    }

    public var body: some View {
        PayWithApplePayButton(label, action: action)
            .payWithApplePayButtonStyle(style)
    }
}
#endif
