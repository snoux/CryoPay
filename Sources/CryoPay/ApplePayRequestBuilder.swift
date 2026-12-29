import Foundation
import PassKit

/// 无需展示面板即可构建请求。 Builds PassKit requests independently of presentation.
public struct ApplePayRequestBuilder {
    /// 构建请求所用的商户设置。 Merchant settings used to build requests.
    public let configuration: ApplePayConfiguration

    /// 创建构建器。 Creates a request builder.
    /// - Parameter configuration: 供各次请求复用的设置。 Settings shared by subsequent requests.
    public init(configuration: ApplePayConfiguration) {
        self.configuration = configuration
    }

    /// 构建一次性付款请求，不展示面板。 Builds a one-time request without presenting it.
    /// - Parameters:
    ///   - items: 商品、折扣或税费，可省略。 Optional goods, discounts or taxes.
    ///   - total: 最后一行的商户名和非负确定金额，由调用方计算。 Merchant and final nonnegative total calculated by the caller.
    ///   - shippingMethods: 可选配送方案及费用。 Delivery options and their prices.
    ///   - shippingType: 面板显示的配送或取货类型。 Delivery or pickup terminology for the sheet.
    ///   - applicationData: 可选订单关联数据。 Optional data linking the request to an order.
    /// - Returns: 可继续修改的系统请求。 A customizable PassKit request.
    /// - Throws: 配置或金额行无效时抛出 ApplePayError。 ApplePayError for invalid settings or summary rows.
    public func makeRequest(
        items: [ApplePayItem] = [],
        total: ApplePayItem,
        shippingMethods: [PKShippingMethod] = [],
        shippingType: PKShippingType = .shipping,
        applicationData: Data? = nil
    ) throws -> PKPaymentRequest {
        try validateConfiguration()
        try validate(items: items, total: total)
        guard shippingMethods.allSatisfy({ $0.amount.decimalValue.isFinite }) else {
            throw ApplePayError.invalidPaymentSummary("配送金额必须是有效数字")
        }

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
        guard total.amount.isFinite, items.allSatisfy({ $0.amount.isFinite }) else {
            throw ApplePayError.invalidPaymentSummary("支付金额必须是有效数字")
        }
        guard total.amount >= 0 else {
            throw ApplePayError.invalidPaymentSummary("总金额不能小于 0")
        }
        guard items.allSatisfy({ !$0.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw ApplePayError.invalidPaymentSummary("金额明细名称不能为空")
        }
    }

    private func isASCIILetterCode(_ value: String, length: Int) -> Bool {
        let bytes = value.utf8
        guard bytes.count == length else { return false }
        return bytes.allSatisfy { byte in
            (65...90).contains(byte) || (97...122).contains(byte)
        }
    }
}
