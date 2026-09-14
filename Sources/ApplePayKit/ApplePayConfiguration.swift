import Foundation
import PassKit

/// Apple Pay 商户与支付能力配置。
public struct ApplePayConfiguration {
    /// Apple Developer 后台创建并写入 App entitlement 的 Merchant ID。
    public let merchantIdentifier: String

    /// 商户所在国家或地区的两位 ISO 3166-1 代码，例如 `CN`。
    public let countryCode: String

    /// 订单使用的三位 ISO 4217 货币代码，例如 `CNY`。
    public let currencyCode: String

    /// 商户及支付服务商支持的银行卡网络。
    public let supportedNetworks: [PKPaymentNetwork]

    /// 商户支持的支付处理能力；至少包含 `.threeDSecure` 或 `.emv`。
    public let merchantCapabilities: PKMerchantCapability

    /// 支付时要求用户提供的账单联系人字段。
    public let requiredBillingContactFields: Set<PKContactField>

    /// 支付时要求用户提供的收货联系人字段。
    public let requiredShippingContactFields: Set<PKContactField>

    /// 可用于付款的发卡国家或地区。空集合表示不限制。
    public let supportedCountries: Set<String>

    /// 创建 Apple Pay 配置。
    /// - Parameters:
    ///   - merchantIdentifier: Apple Developer 中配置的 Merchant ID。
    ///   - countryCode: 两位国家或地区代码，例如 `CN`。
    ///   - currencyCode: 三位货币代码，例如 `CNY`。
    ///   - supportedNetworks: 商户支持的银行卡网络。
    ///   - merchantCapabilities: 支付处理能力，默认支持 3-D Secure；银联通常还需 `.emv`。
    ///   - requiredBillingContactFields: 必填账单联系人字段。
    ///   - requiredShippingContactFields: 必填收货联系人字段。
    ///   - supportedCountries: 允许的发卡国家或地区；默认不限制。
    public init(
        merchantIdentifier: String,
        countryCode: String,
        currencyCode: String,
        supportedNetworks: [PKPaymentNetwork],
        merchantCapabilities: PKMerchantCapability = .threeDSecure,
        requiredBillingContactFields: Set<PKContactField> = [],
        requiredShippingContactFields: Set<PKContactField> = [],
        supportedCountries: Set<String> = []
    ) {
        self.merchantIdentifier = merchantIdentifier
        self.countryCode = countryCode
        self.currencyCode = currencyCode
        self.supportedNetworks = supportedNetworks
        self.merchantCapabilities = merchantCapabilities
        self.requiredBillingContactFields = requiredBillingContactFields
        self.requiredShippingContactFields = requiredShippingContactFields
        self.supportedCountries = supportedCountries
    }
}
