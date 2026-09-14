import Foundation

/// ApplePayKit 在构建或执行支付流程时可能产生的错误。
public enum ApplePayError: Error {
    /// 配置不符合 Apple Pay 要求。
    case invalidConfiguration(String)

    /// 支付明细不符合 Apple Pay 要求。
    case invalidPaymentSummary(String)

    /// 当前设备或系统环境不支持 Apple Pay。
    case applePayUnavailable

    /// 钱包中没有符合商户配置的银行卡。
    case supportedCardUnavailable

    /// 当前客户端已经有一个正在进行的支付。
    case paymentInProgress

    /// 系统未能展示 Apple Pay 支付面板。
    case presentationFailed

    /// 用户取消了支付。
    case cancelled

    /// 支付服务端或支付服务商拒绝了授权。
    case authorizationFailed([Error])
}

extension ApplePayError: LocalizedError {
    /// 适合直接展示或记录的中文错误说明。
    public var errorDescription: String? {
        switch self {
        case let .invalidConfiguration(reason):
            return "Apple Pay 配置无效：\(reason)"
        case let .invalidPaymentSummary(reason):
            return "Apple Pay 支付明细无效：\(reason)"
        case .applePayUnavailable:
            return "当前设备或系统环境不支持 Apple Pay"
        case .supportedCardUnavailable:
            return "钱包中没有可用于本次支付的银行卡"
        case .paymentInProgress:
            return "已有一笔 Apple Pay 支付正在进行"
        case .presentationFailed:
            return "无法展示 Apple Pay 支付面板"
        case .cancelled:
            return "用户取消了 Apple Pay 支付"
        case let .authorizationFailed(errors):
            return errors.first?.localizedDescription ?? "Apple Pay 支付授权失败"
        }
    }
}
