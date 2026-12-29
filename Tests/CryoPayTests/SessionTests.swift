import XCTest
@preconcurrency import PassKit
@testable import CryoPay

private final class Sheet: PKPaymentAuthorizationController {
    var presentation: ((Bool) -> Void)?
    var dismissals: [() -> Void] = []

    override func present(completion: ((Bool) -> Void)?) {
        presentation = completion
    }

    override func dismiss(completion: (() -> Void)?) {
        if let completion { dismissals.append(completion) }
    }
}

@MainActor
final class SessionTests: XCTestCase {
    private let configuration = ApplePayConfiguration(
        merchantIdentifier: "merchant.com.example", countryCode: "US",
        currencyCode: "USD", supportedNetworks: [.visa]
    )

    func testInvalidAmounts() throws {
        let builder = ApplePayRequestBuilder(configuration: configuration)
        let invalid = ApplePayItem(label: "Item", amount: .nan)
        let total = ApplePayItem(label: "Store", amount: 0)
        XCTAssertThrowsError(try builder.makeRequest(items: [invalid], total: total))
        XCTAssertThrowsError(try builder.makeRequest(total: invalid))
        let shipping = PKShippingMethod(label: "Delivery", amount: .notANumber)
        XCTAssertThrowsError(try builder.makeRequest(total: total, shippingMethods: [shipping]))
    }

    func testCancelAndFinishCannotCloseNextPayment() async throws {
        let client = ApplePayClient(configuration: configuration)
        let request = try client.makeRequest(total: .init(label: "Store", amount: 1))
        let sheet = Sheet(paymentRequest: request)
        let reject: ApplePayAuthorizationHandler = { _ in .init(status: .failure, errors: []) }
        let next = Sheet(paymentRequest: request)
        var count = 0
        client.start(controller: sheet, authorizationHandler: reject) { result in
            guard case .failure(.cancelled) = result else { return XCTFail() }
            XCTAssertFalse(client.isPaymentInProgress)
            count += 1
            client.start(controller: next, authorizationHandler: reject) { result in
                guard case .failure(.presentationFailed) = result else { return XCTFail() }
            }
        }
        sheet.presentation?(true)
        client.cancel()
        client.cancel()
        await waitFor { !sheet.dismissals.isEmpty }
        client.paymentAuthorizationControllerDidFinish(sheet)
        XCTAssertEqual(sheet.dismissals.count, 1)
        for dismiss in sheet.dismissals { dismiss() }
        await waitFor { count == 1 }
        sheet.presentation?(false)
        await Task.yield()
        XCTAssertEqual(count, 1)
        XCTAssertTrue(client.isPaymentInProgress)
        next.presentation?(false)
        await waitFor { !client.isPaymentInProgress }
    }

    private func waitFor(_ condition: () -> Bool) async {
        let deadline = Date().addingTimeInterval(2)
        while !condition() {
            guard Date() < deadline else { return XCTFail("Timed out waiting for a callback") }
            await Task.yield()
        }
    }

    private func makeSheet() throws -> Sheet {
        let request = try ApplePayRequestBuilder(configuration: configuration)
            .makeRequest(total: .init(label: "Store", amount: 1))
        return Sheet(paymentRequest: request)
    }

    func testCancelDuringAuthorizationRejectsLateSuccessAndDuplicate() async throws {
        let client = ApplePayClient(configuration: configuration)
        let sheet = try makeSheet()
        var suspended: CheckedContinuation<Void, Never>?
        var resumed = false
        var results = 0
        var replies: [PKPaymentAuthorizationStatus] = []
        client.start(controller: sheet, authorizationHandler: { _ in
            await withCheckedContinuation { suspended = $0 }
            resumed = true
            return .init(status: .success, errors: [])
        }) { result in
            results += 1
            guard case .failure(.cancelled) = result else { return XCTFail() }
        }
        for _ in 0..<2 {
            client.paymentAuthorizationController(sheet, didAuthorizePayment: PKPayment()) {
                replies.append($0.status)
            }
        }
        await waitFor { suspended != nil }
        XCTAssertEqual(replies, [.failure])
        client.cancel()
        XCTAssertEqual(replies, [.failure, .failure])
        XCTAssertTrue(client.isPaymentInProgress)
        sheet.dismissals.first?()
        await waitFor { results == 1 }
        suspended?.resume()
        await waitFor { resumed }
        XCTAssertEqual(results, 1)
        XCTAssertEqual(replies.count, 2)
        XCTAssertFalse(client.isPaymentInProgress)
    }

    func testRetryThenCancelPreservesConfirmedSuccess() async throws {
        let client = ApplePayClient(configuration: configuration)
        let sheet = try makeSheet()
        let payment = PKPayment()
        var attempts = 0
        var replies: [PKPaymentAuthorizationStatus] = []
        var successes = 0
        client.start(controller: sheet, authorizationHandler: { _ in
            attempts += 1
            if attempts == 1 { throw CocoaError(.fileReadUnknown) }
            return .init(status: .success, errors: [])
        }) { result in
            XCTAssertTrue((try? result.get()) === payment)
            successes += 1
        }
        for index in 1...3 {
            client.paymentAuthorizationController(sheet, didAuthorizePayment: payment) {
                replies.append($0.status)
            }
            await waitFor { replies.count == index }
        }
        XCTAssertEqual(replies, [.failure, .success, .failure])
        XCTAssertEqual(attempts, 2)
        client.cancel()
        client.paymentAuthorizationControllerDidFinish(sheet)
        XCTAssertEqual(sheet.dismissals.count, 1)
        sheet.dismissals.first?()
        sheet.dismissals.first?()
        await waitFor { !client.isPaymentInProgress }
        XCTAssertEqual(successes, 1)
    }

    func testPaymentInProgressAndSystemFailure() async throws {
        let client = ApplePayClient(configuration: configuration)
        let sheet = try makeSheet()
        var failed = false
        var replied = false
        let reject: ApplePayAuthorizationHandler = { _ in
            .init(status: .failure, errors: [CocoaError(.fileReadUnknown)])
        }
        client.start(controller: sheet, authorizationHandler: reject) { result in
            guard case let .failure(.authorizationFailed(errors)) = result else { return XCTFail() }
            XCTAssertEqual(errors.count, 1)
            failed = true
        }
        XCTAssertThrowsError(try client.present(total: .init(label: "Store", amount: 1),
                                                authorizationHandler: reject) { _ in XCTFail() }) {
            guard case ApplePayError.paymentInProgress = $0 else { return XCTFail() }
        }
        client.paymentAuthorizationController(sheet, didAuthorizePayment: PKPayment()) { _ in replied = true }
        await waitFor { replied }
        client.paymentAuthorizationControllerDidFinish(sheet)
        client.cancel()
        sheet.dismissals.first?()
        await waitFor { failed }
        XCTAssertFalse(client.isPaymentInProgress)
    }

    func testDelegateLifetimeAndPresentationFailure() async throws {
        var client: ApplePayClient? = ApplePayClient(configuration: configuration)
        weak let delegate = client
        let sheet = try makeSheet()
        var count = 0
        client?.start(controller: sheet, authorizationHandler: { _ in
            XCTFail()
            return .init(status: .failure, errors: [])
        }) { result in
            guard case .failure(.presentationFailed) = result else { return XCTFail() }
            count += 1
        }
        client = nil
        XCTAssertNotNil(delegate)
        sheet.presentation?(false)
        sheet.presentation?(false)
        await waitFor { delegate == nil }
        XCTAssertEqual(count, 1)
    }

    func testZeroTotalAndExactDecimalDiscount() throws {
        let amount = try XCTUnwrap(Decimal(string: "19.99"))
        let request = try ApplePayRequestBuilder(configuration: configuration).makeRequest(
            items: [.init(label: "Book", amount: amount), .init(label: "Coupon", amount: -amount)],
            total: .init(label: "Store", amount: 0)
        )
        XCTAssertEqual(request.paymentSummaryItems.map { $0.amount.decimalValue }, [amount, -amount, 0])
    }
}
