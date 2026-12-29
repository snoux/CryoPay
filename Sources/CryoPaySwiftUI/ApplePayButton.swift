#if os(iOS)
import CryoPay
import PassKit
import SwiftUI

/// 包装系统 SwiftUI 按钮，仅转发点击。 Wraps the SwiftUI system button and forwards taps without starting payment.
@available(iOS 16.0, *)
@MainActor
public struct ApplePayButton: View {
    /// 系统本地化的用途文案。 Localized system label for the payment action.
    public let label: PayWithApplePayButtonLabel

    /// 按钮配色及描边。 System button color and outline.
    public let style: PayWithApplePayButtonStyle

    private let action: @MainActor () -> Void

    /// 创建 SwiftUI 付款入口。 Creates a SwiftUI payment button.
    /// - Parameters:
    ///   - label: 按钮用途，默认 .buy。 Button purpose, defaulting to .buy.
    ///   - style: 外观默认随环境变化。 Appearance adapts to the environment by default.
    ///   - action: 点击时在主线程执行。 Main-actor action invoked on tap.
    public init(
        _ label: PayWithApplePayButtonLabel = .buy,
        style: PayWithApplePayButtonStyle = .automatic,
        action: @escaping @MainActor () -> Void
    ) {
        self.label = label
        self.style = style
        self.action = action
    }

    /// 应用所选外观的系统按钮。 Native payment button with the selected style.
    public var body: some View {
        PayWithApplePayButton(label, action: action)
            .payWithApplePayButtonStyle(style)
    }
}
#endif
