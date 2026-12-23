import Foundation
import PassKit

/// 根据商户配置构建系统 `PKPaymentRequest`。
public struct ApplePayRequestBuilder {
    /// 当前使用的商户配置。
    public let configuration: ApplePayConfiguration

    /// 创建支付请求构建器。
    /// - Parameter configuration: 商户与支付能力配置。
    public init(configuration: ApplePayConfiguration) {
        self.configuration = configuration
    }

    /// 构建一次性付款请求。
    /// - Parameters:
    ///   - items: 商品、折扣、税费等明细，可为空。
    ///   - total: 最终应付金额。Apple Pay 要求它显示在所有明细的最后一行。
    ///   - shippingMethods: 可选配送方式。
    ///   - shippingType: 配送类型。
    ///   - applicationData: 商户自定义数据；系统会将其哈希后写入支付令牌。
    /// - Returns: 可直接交给 `ApplePayClient` 的系统支付请求。
    /// - Throws: 配置或支付明细无效时抛出 `ApplePayError`。
    public func makeRequest(
        items: [ApplePayItem] = [],
        total: ApplePayItem,
        shippingMethods: [PKShippingMethod] = [],
        shippingType: PKShippingType = .shipping,
        applicationData: Data? = nil
    ) throws -> PKPaymentRequest {
        try validateConfiguration()
        try validate(items: items, total: total)

        let request = PKPaymentRequest()
        request.merchantIdentifier = configuration.merchantIdentifier
        request.countryCode = configuration.countryCode.uppercased()
        request.currencyCode = configuration.currencyCode.uppercased()
        request.supportedNetworks = configuration.supportedNetworks
        request.merchantCapabilities = configuration.merchantCapabilities
        request.requiredBillingContactFields = configuration.requiredBillingContactFields
        request.requiredShippingContactFields = configuration.requiredShippingContactFields
        request.supportedCountries = Set(configuration.supportedCountries.map { $0.uppercased() })
        request.shippingMethods = shippingMethods
        request.shippingType = shippingType
        request.applicationData = applicationData
        request.paymentSummaryItems = (items + [total]).map { $0.makeSummaryItem() }
        return request
    }

    private func validateConfiguration() throws {
        guard !configuration.merchantIdentifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ApplePayError.invalidConfiguration("Merchant ID 不能为空")
        }
        guard isASCIILetterCode(configuration.countryCode, length: 2) else {
            throw ApplePayError.invalidConfiguration("countryCode 必须是两位英文字母")
        }
        guard isASCIILetterCode(configuration.currencyCode, length: 3) else {
            throw ApplePayError.invalidConfiguration("currencyCode 必须是三位英文字母")
        }
        guard !configuration.supportedNetworks.isEmpty else {
            throw ApplePayError.invalidConfiguration("supportedNetworks 不能为空")
        }
        let supportsPaymentProtocol = configuration.merchantCapabilities.contains(.threeDSecure)
            || configuration.merchantCapabilities.contains(.emv)
        guard supportsPaymentProtocol else {
            throw ApplePayError.invalidConfiguration(
                "merchantCapabilities 必须包含 threeDSecure 或 emv"
            )
        }
        guard configuration.supportedCountries.allSatisfy({ isASCIILetterCode($0, length: 2) }) else {
            throw ApplePayError.invalidConfiguration("supportedCountries 必须使用两位英文字母代码")
        }
    }

    private func validate(items: [ApplePayItem], total: ApplePayItem) throws {
        guard !total.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ApplePayError.invalidPaymentSummary("总金额名称不能为空")
        }
        guard total.type == .final else {
            throw ApplePayError.invalidPaymentSummary("总金额必须是 final 类型")
        }
        guard total.amount >= 0 else {
            throw ApplePayError.invalidPaymentSummary("总金额不能小于 0")
        }
        guard items.allSatisfy({ !$0.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw ApplePayError.invalidPaymentSummary("金额明细名称不能为空")
        }
    }

    private func isASCIILetterCode(_ value: String, length: Int) -> Bool {
        let bytes = Array(value.utf8)
        guard bytes.count == length else { return false }
        return bytes.allSatisfy { byte in
            (65...90).contains(byte) || (97...122).contains(byte)
        }
    }
}
