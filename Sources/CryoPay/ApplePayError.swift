import Foundation

/// 请求构建或面板流程中的错误。 Request construction and payment sheet errors.
public enum ApplePayError: Error {
    /// 附带商户配置未通过校验的原因。 Carries the invalid merchant setting and reason.
    case invalidConfiguration(String)

    /// 附带金额或标签校验失败的原因。 Carries the reason an amount or label failed validation.
    case invalidPaymentSummary(String)

    /// 设备或系统不允许 Apple Pay。 Apple Pay is unavailable on this device.
    case applePayUnavailable

    /// 钱包中没有匹配的卡。 No Wallet card matches the request.
    case supportedCardUnavailable

    /// 同一客户端仍在处理上一笔。 This client is still handling another payment.
    case paymentInProgress

    /// 系统未能展示面板，通过异步回调返回。 The sheet failed to open, reported asynchronously.
    case presentationFailed

    /// 用户或应用取消流程，不能据此判断扣款状态。 User or app cancellation does not establish charge status.
    case cancelled

    /// 授权未成功，附带上次失败的错误列表，可能为空。 Last unsuccessful authorization errors, possibly empty.
    case authorizationFailed([Error])
}

extension ApplePayError: LocalizedError {
    /// 优先使用首个授权错误的本地描述，其他情况使用中文。 Uses the first localized authorization error if present, otherwise Chinese text.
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
