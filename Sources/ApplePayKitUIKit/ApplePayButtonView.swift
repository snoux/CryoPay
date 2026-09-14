#if canImport(UIKit)
import ApplePayKit
import PassKit
import UIKit

/// UIKit 使用的 Apple Pay 官方样式按钮视图。
///
/// 内部使用系统 `PKPaymentButton`，仅负责按钮展示与点击转发，不会自动创建或执行支付。
@MainActor
public final class ApplePayButtonView: UIView {
    /// 内部的系统 Apple Pay 按钮。
    ///
    /// 可通过此属性继续配置 UIKit 提供的按钮能力。
    public let paymentButton: PKPaymentButton

    /// 用户点击按钮时执行的操作，通常在这里调用 `ApplePayClient`。
    public var action: (@MainActor () -> Void)?

    /// 按钮是否可以响应点击。
    public var isEnabled: Bool {
        get { paymentButton.isEnabled }
        set { paymentButton.isEnabled = newValue }
    }

    /// 按钮圆角半径。
    public var cornerRadius: CGFloat {
        get { paymentButton.cornerRadius }
        set { paymentButton.cornerRadius = newValue }
    }

    /// 创建 UIKit Apple Pay 按钮视图。
    /// - Parameters:
    ///   - type: 官方按钮用途样式，默认使用 `.buy`。
    ///   - style: 官方按钮外观，默认使用 `.black`。
    ///   - cornerRadius: 按钮圆角半径，默认是 8 点。
    ///   - action: 用户点击按钮时执行的操作。
    public init(
        type: PKPaymentButtonType = .buy,
        style: PKPaymentButtonStyle = .black,
        cornerRadius: CGFloat = 8,
        action: (@MainActor () -> Void)? = nil
    ) {
        paymentButton = PKPaymentButton(
            paymentButtonType: type,
            paymentButtonStyle: style
        )
        self.action = action
        super.init(frame: .zero)
        configure(cornerRadius: cornerRadius)
    }

    /// 从 Storyboard 或 XIB 创建按钮视图。
    ///
    /// 解码时使用 `.buy`、`.black` 和 8 点圆角；可在解码后继续修改公开属性。
    public required init?(coder: NSCoder) {
        paymentButton = PKPaymentButton(
            paymentButtonType: .buy,
            paymentButtonStyle: .black
        )
        super.init(coder: coder)
        configure(cornerRadius: 8)
    }

    /// 返回系统 Apple Pay 按钮建议的固有尺寸。
    public override var intrinsicContentSize: CGSize {
        paymentButton.intrinsicContentSize
    }

    private func configure(cornerRadius: CGFloat) {
        paymentButton.cornerRadius = cornerRadius
        paymentButton.translatesAutoresizingMaskIntoConstraints = false
        paymentButton.addTarget(self, action: #selector(didTap), for: .touchUpInside)
        addSubview(paymentButton)

        NSLayoutConstraint.activate([
            paymentButton.leadingAnchor.constraint(equalTo: leadingAnchor),
            paymentButton.trailingAnchor.constraint(equalTo: trailingAnchor),
            paymentButton.topAnchor.constraint(equalTo: topAnchor),
            paymentButton.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    @objc private func didTap() {
        action?()
    }
}
#endif
