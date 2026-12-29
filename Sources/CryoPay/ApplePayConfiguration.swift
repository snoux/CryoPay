import Foundation
import PassKit

/// 商户身份及接受的付款方式。 Merchant identity and accepted payment methods.
public struct ApplePayConfiguration {
    /// 与应用 Apple Pay 权限一致的商户标识。 Merchant ID registered in the app entitlement.
    public let merchantIdentifier: String

    /// 商户所在国家或地区的 ISO 3166-1 两字母代码。 Two-letter ISO 3166-1 merchant country code.
    public let countryCode: String

    /// 订单的 ISO 4217 三字母货币代码。 Three-letter ISO 4217 order currency.
    public let currencyCode: String

    /// 商户与支付服务商共同接受的卡组织。 Card networks accepted by both merchant and processor.
    public let supportedNetworks: [PKPaymentNetwork]

    /// 支付协议与卡类型限制。 Supported payment protocols and card restrictions.
    public let merchantCapabilities: PKMerchantCapability

    /// 付款时必填的账单字段。 Billing fields required at checkout.
    public let requiredBillingContactFields: Set<PKContactField>

    /// 付款时必填的收货字段。 Shipping fields required at checkout.
    public let requiredShippingContactFields: Set<PKContactField>

    /// 发卡地区限制，空集合表示不限。 Card issuer countries, unrestricted when empty.
    public let supportedCountries: Set<String>

    /// 保存商户设置，构建请求时校验。 Stores settings for validation at request creation.
    /// - Parameters:
    ///   - merchantIdentifier: 应用签名中允许的 Merchant ID。 Merchant ID enabled for the signed app.
    ///   - countryCode: 两字母商户地区，如 CN。 Two-letter merchant country, such as CN.
    ///   - currencyCode: 三字母订单币种，如 CNY。 Three-letter order currency, such as CNY.
    ///   - supportedNetworks: 至少一个支持的卡组织。 At least one accepted network.
    ///   - merchantCapabilities: 至少包含 .threeDSecure 或 .emv。 Include .threeDSecure (default) or .emv.
    ///   - requiredBillingContactFields: 需向用户索取的账单信息。 Billing details to collect.
    ///   - requiredShippingContactFields: 配送所需的联系信息。 Contact details needed for delivery.
    ///   - supportedCountries: 两字母发卡地区代码，默认不限。 Two-letter issuer country codes, unrestricted by default.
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
