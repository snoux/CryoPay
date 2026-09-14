import Foundation
import PassKit

/// Apple Pay 支付面板中展示的一条金额明细。
public struct ApplePayItem: Equatable, Sendable {
    /// 金额状态。
    public enum AmountType: Equatable, Sendable {
        /// 金额已经确定。
        case final

        /// 金额仍可能变化，例如按实际重量结算的商品。
        case pending
    }

    /// 明细名称，例如“商品金额”或“运费”。
    public let label: String

    /// 明细金额；折扣可使用负数。
    public let amount: Decimal

    /// 金额是否已经确定。
    public let type: AmountType

    /// 创建支付金额明细。
    /// - Parameters:
    ///   - label: 展示给用户的名称。
    ///   - amount: 十进制金额，避免使用浮点数造成精度误差。
    ///   - type: 金额状态，默认是已确定。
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
