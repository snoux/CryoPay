import Foundation
@preconcurrency import PassKit
#if os(macOS)
import AppKit
#endif

/// 支付授权处理器。
///
/// 在处理器中把 `payment.token.paymentData` 发送到商户服务端或支付服务商。只有服务端确认扣款成功后，
/// 才应返回状态为 `.success` 的 `PKPaymentAuthorizationResult`。
public typealias ApplePayAuthorizationHandler = @MainActor (PKPayment) async throws -> PKPaymentAuthorizationResult

/// 支付流程结束后的回调。
public typealias ApplePayCompletion = @MainActor (Result<PKPayment, ApplePayError>) -> Void

/// 支付成功回调，参数包含系统授权后的支付对象。
public typealias ApplePaySuccessHandler = @MainActor (PKPayment) -> Void

/// 支付失败回调；用户取消、配置错误和授权失败都会进入此回调。
public typealias ApplePayFailureHandler = @MainActor (ApplePayError) -> Void

/// Apple Pay 可用状态。
public enum ApplePayAvailability: Equatable, Sendable {
    /// 设备支持 Apple Pay，并且钱包中存在符合配置的卡片。
    case available

    /// 当前设备或系统环境不支持 Apple Pay。
    case applePayUnavailable

    /// 设备支持 Apple Pay，但钱包中没有符合商户配置的卡片。
    case supportedCardUnavailable
}

/// 负责检查能力、展示支付面板并转发支付授权结果。
@MainActor
public final class ApplePayClient: NSObject {
    /// 当前使用的商户配置。
    public let configuration: ApplePayConfiguration

    private let requestBuilder: ApplePayRequestBuilder
    private var session: PaymentSession?

    /// 当前是否已有一笔支付正在处理，可用于防止支付按钮被重复点击。
    public var isPaymentInProgress: Bool {
        session != nil
    }

    /// 创建 Apple Pay 客户端。
    /// - Parameter configuration: 商户、地区、货币与银行卡网络配置。
    public init(configuration: ApplePayConfiguration) {
        self.configuration = configuration
        requestBuilder = ApplePayRequestBuilder(configuration: configuration)
        super.init()
    }

    /// 检查设备是否支持 Apple Pay，以及钱包中是否存在符合当前配置的卡片。
    public func availability() -> ApplePayAvailability {
        guard PKPaymentAuthorizationController.canMakePayments() else {
            return .applePayUnavailable
        }
        guard PKPaymentAuthorizationController.canMakePayments(
            usingNetworks: configuration.supportedNetworks,
            capabilities: configuration.merchantCapabilities
        ) else {
            return .supportedCardUnavailable
        }
        return .available
    }

    /// 构建一次性付款请求，适合需要在展示前继续自定义 `PKPaymentRequest` 的场景。
    /// - Parameters:
    ///   - items: 商品、折扣、税费等金额明细。
    ///   - total: 最终应付金额。
    ///   - shippingMethods: 可选配送方式。
    ///   - shippingType: 配送类型。
    ///   - applicationData: 商户自定义数据。
    /// - Returns: 系统支付请求。
    /// - Throws: 配置或金额无效时抛出 `ApplePayError`。
    public func makeRequest(
        items: [ApplePayItem] = [],
        total: ApplePayItem,
        shippingMethods: [PKShippingMethod] = [],
        shippingType: PKShippingType = .shipping,
        applicationData: Data? = nil
    ) throws -> PKPaymentRequest {
        try requestBuilder.makeRequest(
            items: items,
            total: total,
            shippingMethods: shippingMethods,
            shippingType: shippingType,
            applicationData: applicationData
        )
    }

    /// 构建并展示一次性付款。
    /// - Parameters:
    ///   - items: 商品、折扣、税费等金额明细。
    ///   - total: 最终应付金额。
    ///   - shippingMethods: 可选配送方式。
    ///   - shippingType: 配送类型。
    ///   - applicationData: 商户自定义数据。
    ///   - authorizationHandler: 将支付令牌交给服务端处理，并返回 Apple Pay 授权结果。
    ///   - completion: 支付面板关闭后的最终结果；成功时包含已授权的 `PKPayment`。
    /// - Throws: 请求无效、设备不可用、重复支付或面板展示失败时抛出错误。
    public func present(
        items: [ApplePayItem] = [],
        total: ApplePayItem,
        shippingMethods: [PKShippingMethod] = [],
        shippingType: PKShippingType = .shipping,
        applicationData: Data? = nil,
        authorizationHandler: @escaping ApplePayAuthorizationHandler,
        completion: @escaping ApplePayCompletion
    ) throws {
        let request = try makeRequest(
            items: items,
            total: total,
            shippingMethods: shippingMethods,
            shippingType: shippingType,
            applicationData: applicationData
        )
        try present(
            request: request,
            authorizationHandler: authorizationHandler,
            completion: completion
        )
    }

    /// 构建并展示一次性付款，自动将最终结果分发到成功或失败回调。
    ///
    /// 此重载不会向调用方抛出错误。请求校验、设备能力、支付展示、用户取消和支付授权产生的
    /// 所有错误都会统一传给 `onFailure`。
    /// - Parameters:
    ///   - items: 商品、折扣、税费等金额明细。
    ///   - total: 最终应付金额。
    ///   - shippingMethods: 可选配送方式。
    ///   - shippingType: 配送类型。
    ///   - applicationData: 商户自定义数据。
    ///   - authorizationHandler: 将支付令牌交给服务端处理，并返回 Apple Pay 授权结果。
    ///   - onSuccess: 支付成功且系统面板关闭后调用。
    ///   - onFailure: 支付未成功时调用，包括用户取消产生的 `.cancelled`。
    public func present(
        items: [ApplePayItem] = [],
        total: ApplePayItem,
        shippingMethods: [PKShippingMethod] = [],
        shippingType: PKShippingType = .shipping,
        applicationData: Data? = nil,
        authorizationHandler: @escaping ApplePayAuthorizationHandler,
        onSuccess: @escaping ApplePaySuccessHandler,
        onFailure: @escaping ApplePayFailureHandler
    ) {
        do {
            try present(
                items: items,
                total: total,
                shippingMethods: shippingMethods,
                shippingType: shippingType,
                applicationData: applicationData,
                authorizationHandler: authorizationHandler
            ) { result in
                self.route(result, onSuccess: onSuccess, onFailure: onFailure)
            }
        } catch let error as ApplePayError {
            onFailure(error)
        } catch {
            // 当前实现只会抛出 ApplePayError；此处为未来扩展保留失败兜底。
            onFailure(.authorizationFailed([error]))
        }
    }

    /// 展示已经构建好的系统支付请求。
    /// - Parameters:
    ///   - request: 完整的 `PKPaymentRequest`，可用于周期付款等高级能力。
    ///   - authorizationHandler: 将支付令牌交给服务端处理，并返回 Apple Pay 授权结果。
    ///   - completion: 支付面板关闭后的最终结果。
    /// - Throws: 设备不可用、没有符合要求的卡片、重复支付或面板展示失败时抛出错误。
    public func present(
        request: PKPaymentRequest,
        authorizationHandler: @escaping ApplePayAuthorizationHandler,
        completion: @escaping ApplePayCompletion
    ) throws {
        guard session == nil else {
            throw ApplePayError.paymentInProgress
        }

        switch availability(for: request) {
        case .available:
            break
        case .applePayUnavailable:
            throw ApplePayError.applePayUnavailable
        case .supportedCardUnavailable:
            throw ApplePayError.supportedCardUnavailable
        }

        let controller = PKPaymentAuthorizationController(paymentRequest: request)
        let session = PaymentSession(
            controller: controller,
            authorizationHandler: authorizationHandler,
            completion: completion
        )
        self.session = session
        controller.delegate = self

        controller.present { [weak self] presented in
            Task { @MainActor in
                self?.handlePresentationResult(presented)
            }
        }
    }

    /// 展示已经构建好的系统支付请求，并自动分发成功或失败结果。
    ///
    /// 此重载不会向调用方抛出错误，展示前和支付过程中的错误都会传给 `onFailure`。
    /// - Parameters:
    ///   - request: 完整的 `PKPaymentRequest`。
    ///   - authorizationHandler: 将支付令牌交给服务端处理，并返回 Apple Pay 授权结果。
    ///   - onSuccess: 支付成功且系统面板关闭后调用。
    ///   - onFailure: 支付未成功时调用，包括用户取消产生的 `.cancelled`。
    public func present(
        request: PKPaymentRequest,
        authorizationHandler: @escaping ApplePayAuthorizationHandler,
        onSuccess: @escaping ApplePaySuccessHandler,
        onFailure: @escaping ApplePayFailureHandler
    ) {
        do {
            try present(
                request: request,
                authorizationHandler: authorizationHandler
            ) { result in
                self.route(result, onSuccess: onSuccess, onFailure: onFailure)
            }
        } catch let error as ApplePayError {
            onFailure(error)
        } catch {
            onFailure(.authorizationFailed([error]))
        }
    }

    /// 主动关闭当前支付面板。
    ///
    /// 通常无需调用；仅在订单已在其他终端失效等业务场景中使用。
    public func cancel() {
        guard let session else { return }
        session.controller.dismiss { [weak self] in
            Task { @MainActor in
                self?.finishCurrentSession(result: .failure(.cancelled))
            }
        }
    }

    private func handlePresentationResult(_ presented: Bool) {
        guard !presented else { return }
        finishCurrentSession(result: .failure(.presentationFailed))
    }

    private func finishCurrentSession(result: Result<PKPayment, ApplePayError>) {
        guard let session else { return }
        finish(session, result: result)
    }

    private func route(
        _ result: Result<PKPayment, ApplePayError>,
        onSuccess: ApplePaySuccessHandler,
        onFailure: ApplePayFailureHandler
    ) {
        switch result {
        case let .success(payment):
            onSuccess(payment)
        case let .failure(error):
            onFailure(error)
        }
    }

    private func availability(for request: PKPaymentRequest) -> ApplePayAvailability {
        guard PKPaymentAuthorizationController.canMakePayments() else {
            return .applePayUnavailable
        }
        guard PKPaymentAuthorizationController.canMakePayments(
            usingNetworks: request.supportedNetworks,
            capabilities: request.merchantCapabilities
        ) else {
            return .supportedCardUnavailable
        }
        return .available
    }

    private func finish(
        _ session: PaymentSession,
        result: Result<PKPayment, ApplePayError>
    ) {
        guard self.session === session else { return }
        self.session = nil
        session.completion(result)
    }
}

#if os(macOS)
extension ApplePayClient: @preconcurrency PKPaymentAuthorizationControllerDelegate {}
#else
extension ApplePayClient: PKPaymentAuthorizationControllerDelegate {}
#endif

@MainActor
extension ApplePayClient {
    /// 接收系统授权结果并调用商户提供的服务端授权处理器。
    ///
    /// 这是 PassKit 委托回调，业务方不应直接调用。
    public func paymentAuthorizationController(
        _ controller: PKPaymentAuthorizationController,
        didAuthorizePayment payment: PKPayment,
        handler completion: @escaping (PKPaymentAuthorizationResult) -> Void
    ) {
        guard let session, session.controller === controller else {
            completion(PKPaymentAuthorizationResult(status: .failure, errors: []))
            return
        }

        session.didAuthorize = true
        Task { @MainActor [weak self, weak session] in
            guard let self, let session, self.session === session else {
                completion(PKPaymentAuthorizationResult(status: .failure, errors: []))
                return
            }

            do {
                let result = try await session.authorizationHandler(payment)
                session.lastAuthorizationErrors = result.errors
                if result.status == .success {
                    session.authorizedPayment = payment
                }
                completion(result)
            } catch {
                // 将业务服务端错误反馈给系统支付面板，用户仍可重试或取消。
                session.lastAuthorizationErrors = [error]
                completion(PKPaymentAuthorizationResult(status: .failure, errors: [error]))
            }
        }
    }

    /// 在系统支付面板结束后统一派发成功、失败或取消结果。
    ///
    /// 这是 PassKit 委托回调，业务方不应直接调用。
    public func paymentAuthorizationControllerDidFinish(
        _ controller: PKPaymentAuthorizationController
    ) {
        guard let session, session.controller === controller else { return }

        controller.dismiss { [weak self] in
            Task { @MainActor in
                self?.completeAfterSystemDidFinish()
            }
        }
    }

#if os(macOS)
    /// 返回 macOS 上用于承载支付面板的窗口。
    public func presentationWindow(
        for controller: PKPaymentAuthorizationController
    ) -> NSWindow? {
        NSApplication.shared.keyWindow
    }
#endif

    private func completeAfterSystemDidFinish() {
        guard let session else { return }
        if let payment = session.authorizedPayment {
            finish(session, result: .success(payment))
        } else if session.didAuthorize {
            finish(
                session,
                result: .failure(.authorizationFailed(session.lastAuthorizationErrors))
            )
        } else {
            finish(session, result: .failure(.cancelled))
        }
    }
}

@MainActor
private final class PaymentSession {
    let controller: PKPaymentAuthorizationController
    let authorizationHandler: ApplePayAuthorizationHandler
    let completion: ApplePayCompletion
    var didAuthorize = false
    var authorizedPayment: PKPayment?
    var lastAuthorizationErrors: [Error] = []

    init(
        controller: PKPaymentAuthorizationController,
        authorizationHandler: @escaping ApplePayAuthorizationHandler,
        completion: @escaping ApplePayCompletion
    ) {
        self.controller = controller
        self.authorizationHandler = authorizationHandler
        self.completion = completion
    }
}
