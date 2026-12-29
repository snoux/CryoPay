import Foundation
import PassKit

/// 面板中的金额行，可作明细或总计。 A line item or total on the payment sheet.
public struct ApplePayItem: Equatable, Sendable {
    /// 控制面板如何显示金额。 Controls how the sheet displays an amount.
    public enum AmountType: Equatable, Sendable {
        /// 金额已确定，总计必须使用此值。 Known amount, required for the total.
        case final

        /// 金额待定，例如按重量结算。 Amount to be determined, for example by weight.
        case pending
    }

    /// 用户看到的项目或商户名。 Item or merchant name shown on the sheet.
    public let label: String

    /// 以订单货币计价，折扣可为负。 Amount in order currency, negative for discounts.
    public let amount: Decimal

    /// 指示金额是否已确定。 Indicates whether the amount is final.
    public let type: AmountType

    /// 创建一行，构建请求时校验。 Creates a row validated at request creation.
    /// - Parameters:
    ///   - label: 非空的显示名称。 Nonblank display name.
    ///   - amount: 订单币种的十进制金额。 Decimal amount in the order currency.
    ///   - type: 默认金额已确定。 Defaults to a final amount.
    public init(label: String, amount: Decimal, type: AmountType = .final) {
        self.label = label
        self.amount = amount
        self.type = type
    }

    func makeSummaryItem() -> PKPaymentSummaryItem {
        PKPaymentSummaryItem(
            label: label,
            amount: NSDecimalNumber(decimal: amount),
            type: type == .final ? .final : .pending
        )
    }
}
