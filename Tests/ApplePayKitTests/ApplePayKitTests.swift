import Foundation
import PassKit
import XCTest
@testable import ApplePayKit

final class ApplePayKitTests: XCTestCase {
    func testRequestContainsConfigurationAndSummaryItems() throws {
        let builder = ApplePayRequestBuilder(configuration: makeConfiguration())
        let request = try builder.makeRequest(
            items: [ApplePayItem(label: "商品", amount: 88)],
            total: ApplePayItem(label: "示例商户", amount: 88),
            applicationData: Data("order-1001".utf8)
        )

        XCTAssertEqual(request.merchantIdentifier, "merchant.com.example")
        XCTAssertEqual(request.countryCode, "CN")
        XCTAssertEqual(request.currencyCode, "CNY")
        XCTAssertEqual(request.paymentSummaryItems.count, 2)
        XCTAssertEqual(request.paymentSummaryItems.last?.label, "示例商户")
        XCTAssertEqual(request.paymentSummaryItems.last?.amount, NSDecimalNumber(value: 88))
        XCTAssertEqual(request.applicationData, Data("order-1001".utf8))
    }

    func testRequestNormalizesCountryAndCurrencyCodes() throws {
        let configuration = ApplePayConfiguration(
            merchantIdentifier: "merchant.com.example",
            countryCode: "cn",
            currencyCode: "cny",
            supportedNetworks: [.visa]
        )
        let request = try ApplePayRequestBuilder(configuration: configuration).makeRequest(
            total: ApplePayItem(label: "示例商户", amount: 1)
        )

        XCTAssertEqual(request.countryCode, "CN")
        XCTAssertEqual(request.currencyCode, "CNY")
    }

    func testEmptyMerchantIdentifierIsRejected() {
        let configuration = ApplePayConfiguration(
            merchantIdentifier: "  ",
            countryCode: "CN",
            currencyCode: "CNY",
            supportedNetworks: [.visa]
        )

        XCTAssertThrowsError(
            try ApplePayRequestBuilder(configuration: configuration).makeRequest(
                total: ApplePayItem(label: "示例商户", amount: 1)
            )
        ) { error in
            guard case ApplePayError.invalidConfiguration = error else {
                return XCTFail("应抛出 invalidConfiguration，实际为 \(error)")
            }
        }
    }

    func testNegativeTotalIsRejectedButDiscountIsAllowed() throws {
        let builder = ApplePayRequestBuilder(configuration: makeConfiguration())

        XCTAssertNoThrow(
            try builder.makeRequest(
                items: [ApplePayItem(label: "优惠", amount: -10)],
                total: ApplePayItem(label: "示例商户", amount: 90)
            )
        )
        XCTAssertThrowsError(
            try builder.makeRequest(
                total: ApplePayItem(label: "示例商户", amount: -1)
            )
        ) { error in
            guard case ApplePayError.invalidPaymentSummary = error else {
                return XCTFail("应抛出 invalidPaymentSummary，实际为 \(error)")
            }
        }
    }

    func testEMVCapabilityCanBeUsedAsPaymentProtocol() {
        let configuration = ApplePayConfiguration(
            merchantIdentifier: "merchant.com.example",
            countryCode: "CN",
            currencyCode: "CNY",
            supportedNetworks: [.chinaUnionPay],
            merchantCapabilities: .emv
        )

        XCTAssertNoThrow(
            try ApplePayRequestBuilder(configuration: configuration).makeRequest(
                total: ApplePayItem(label: "示例商户", amount: 1)
            )
        )
    }

    func testNonASCIICountryCodeIsRejected() {
        let configuration = ApplePayConfiguration(
            merchantIdentifier: "merchant.com.example",
            countryCode: "中国",
            currencyCode: "CNY",
            supportedNetworks: [.visa]
        )

        XCTAssertThrowsError(
            try ApplePayRequestBuilder(configuration: configuration).makeRequest(
                total: ApplePayItem(label: "示例商户", amount: 1)
            )
        )
    }

    @MainActor
    func testSeparateCallbacksReceivePreflightFailure() {
        let client = ApplePayClient(
            configuration: ApplePayConfiguration(
                merchantIdentifier: "",
                countryCode: "CN",
                currencyCode: "CNY",
                supportedNetworks: [.visa]
            )
        )
        var receivedError: ApplePayError?

        client.present(
            total: ApplePayItem(label: "示例商户", amount: 1),
            authorizationHandler: { _ in
                XCTFail("配置校验失败时不应进入授权处理器")
                return PKPaymentAuthorizationResult(status: .failure, errors: [])
            },
            onSuccess: { _ in
                XCTFail("配置校验失败时不应进入成功回调")
            },
            onFailure: { error in
                receivedError = error
            }
        )

        guard case .invalidConfiguration = receivedError else {
            return XCTFail("配置错误应自动分发到 onFailure")
        }
    }

    private func makeConfiguration() -> ApplePayConfiguration {
        ApplePayConfiguration(
            merchantIdentifier: "merchant.com.example",
            countryCode: "CN",
            currencyCode: "CNY",
            supportedNetworks: [.visa, .masterCard, .chinaUnionPay]
        )
    }
}
