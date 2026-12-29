#if canImport(UIKit)
import CryoPay
import PassKit
import UIKit

/// 包装 PKPaymentButton，仅转发点击。 Wraps PKPaymentButton without initiating payment.
@MainActor
public final class ApplePayButtonView: UIView {
    /// 供宿主配置的系统按钮。 Underlying system button for further customization.
    public let paymentButton: PKPaymentButton

    /// 点击时调用，设为 nil 可停止转发。 Tap handler, or nil to disable forwarding.
    public var action: (@MainActor () -> Void)?

    /// 读写内部按钮的启用状态。 Enables or disables the underlying control.
    public var isEnabled: Bool {
        get { paymentButton.isEnabled }
        set { paymentButton.isEnabled = newValue }
    }

    /// 系统按钮圆角半径，单位为点。 System button corner radius in points.
    public var cornerRadius: CGFloat {
        get { paymentButton.cornerRadius }
        set { paymentButton.cornerRadius = newValue }
    }

    /// 创建 UIKit 支付入口。 Creates a UIKit payment button.
    /// - Parameters:
    ///   - type: 按钮用途，默认 .buy。 Button purpose, defaulting to .buy.
    ///   - style: 外观，默认黑色。 Button appearance, black by default.
    ///   - cornerRadius: 圆角半径，默认 8 点。 Corner radius, defaulting to 8 points.
    ///   - action: 可选的主线程点击回调。 Optional main-actor tap handler.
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

    /// 从归档恢复，使用黑色购买按钮和 8 点圆角。 Decodes a black buy button with an 8-point radius.
    /// - Parameter coder: Storyboard 或 XIB 解码器。 Storyboard or XIB decoder.
    /// - Returns: 解码失败时为 nil。 A view, or nil if decoding fails.
    public required init?(coder: NSCoder) {
        paymentButton = PKPaymentButton(
            paymentButtonType: .buy,
            paymentButtonStyle: .black
        )
        super.init(coder: coder)
        configure(cornerRadius: 8)
    }

    /// 转发系统按钮的固有尺寸。 Intrinsic size supplied by the system button.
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
