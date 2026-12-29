import Foundation
@preconcurrency import PassKit
#if os(macOS)
import AppKit
#endif

/// 接收本次 PKPayment，将 payment.token.paymentData 交给服务端。仅在确认成功后返回 .success。
/// Send the payment token to your server. Return a successful PassKit result only after confirmation.
/// 抛出的错误会反馈给面板，允许重试。 Thrown errors are reported to the sheet for retry.
public typealias ApplePayAuthorizationHandler = @MainActor (PKPayment) async throws -> PKPaymentAuthorizationResult

/// 接收已授权付款或终止原因。 Receives the authorized payment or final ApplePayError.
public typealias ApplePayCompletion = @MainActor (Result<PKPayment, ApplePayError>) -> Void

/// 面板关闭后接收成功的 PKPayment。 Receives the successful payment after dismissal.
public typealias ApplePaySuccessHandler = @MainActor (PKPayment) -> Void

/// 接收检查失败、取消或授权错误。 Receives preflight, cancellation or authorization errors.
public typealias ApplePayFailureHandler = @MainActor (ApplePayError) -> Void

/// 当前设备与卡片能否用于付款。 Device and card eligibility for a payment.
public enum ApplePayAvailability: Equatable, Sendable {
    /// 设备与卡片均符合要求。 Device and card checks passed.
    case available

    /// 设备不允许使用 Apple Pay。 The device cannot use Apple Pay.
    case applePayUnavailable

    /// 设备支持但缺少匹配的卡。 The device supports Apple Pay but lacks an eligible card.
    case supportedCardUnavailable
}

/// 在主线程管理支付，每个实例同时处理一笔。 Manages one payment at a time per instance on the main actor.
@MainActor
public final class ApplePayClient: NSObject {
    /// 构建请求所用的商户设置。 Merchant settings used to build requests.
    public let configuration: ApplePayConfiguration

    private let requestBuilder: ApplePayRequestBuilder
    private var session: PaymentSession?

    /// 从开始展示到关闭期间为真，可用于禁止重复点击。 True through dismissal, useful for disabling repeat taps.
    public var isPaymentInProgress: Bool {
        session != nil
    }

    /// 创建可复用的支付客户端。 Creates a reusable client.
    /// - Parameter configuration: 设备检查和请求构建所用的设置。 Settings for eligibility checks and request creation.
    public init(configuration: ApplePayConfiguration) {
        self.configuration = configuration
        requestBuilder = ApplePayRequestBuilder(configuration: configuration)
        super.init()
    }

    /// 检查当前配置，不展示面板。 Checks the configuration without presenting a sheet.
    /// - Returns: 设备与卡片的可用状态。 Eligibility for the configured networks and capabilities.
    public func availability() -> ApplePayAvailability {
        availability(networks: configuration.supportedNetworks, capabilities: configuration.merchantCapabilities)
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
        try requestBuilder.makeRequest(
            items: items,
            total: total,
            shippingMethods: shippingMethods,
            shippingType: shippingType,
            applicationData: applicationData
        )
    }

    /// 构建并展示一次性付款。 Builds and presents a one-time payment.
    /// - Parameters:
    ///   - items: 商品、折扣或税费，可省略。 Optional goods, discounts or taxes.
    ///   - total: 最后一行的商户名和非负确定金额，由调用方计算。 Merchant and final nonnegative total calculated by the caller.
    ///   - shippingMethods: 可选配送方案及费用。 Delivery options and their prices.
    ///   - shippingType: 面板显示的配送或取货类型。 Delivery or pickup terminology for the sheet.
    ///   - applicationData: 可选订单关联数据。 Optional data linking the request to an order.
    ///   - authorizationHandler: 每次授权时向服务端确认并返回系统结果。 Confirm each attempt with your server and return its PassKit result.
    ///   - completion: 未抛错时接收一次最终结果，包括展示失败。 Receives one outcome, including presentation failure, unless this call throws.
    /// - Throws: 构建、设备、卡片或重复付款检查失败。 Request validation, device, card or concurrent payment check failed.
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

    /// 构建并展示一次性付款。 Builds and presents a one-time payment. 通过两个回调之一报告结果。 Calls one of the two callbacks.
    /// - Parameters:
    ///   - items: 商品、折扣或税费，可省略。 Optional goods, discounts or taxes.
    ///   - total: 最后一行的商户名和非负确定金额，由调用方计算。 Merchant and final nonnegative total calculated by the caller.
    ///   - shippingMethods: 可选配送方案及费用。 Delivery options and their prices.
    ///   - shippingType: 面板显示的配送或取货类型。 Delivery or pickup terminology for the sheet.
    ///   - applicationData: 可选订单关联数据。 Optional data linking the request to an order.
    ///   - authorizationHandler: 每次授权时向服务端确认并返回系统结果。 Confirm each attempt with your server and return its PassKit result.
    ///   - onSuccess: 面板关闭后收到已授权付款。 Receives the authorized payment after dismissal.
    ///   - onFailure: 接收同步检查错误或异步失败，包括取消。 Receives preflight errors or asynchronous failures including cancellation.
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
        route(onSuccess: onSuccess, onFailure: onFailure) { completion in
            try present(
                items: items,
                total: total,
                shippingMethods: shippingMethods,
                shippingType: shippingType,
                applicationData: applicationData,
                authorizationHandler: authorizationHandler,
                completion: completion
            )
        }
    }

    /// 展示已有请求。 Presents an existing request.
    /// - Parameters:
    ///   - request: 已由调用方校验的完整请求，跳过构建器。 Caller-validated request, bypassing the builder.
    ///   - authorizationHandler: 每次授权时向服务端确认并返回系统结果。 Confirm each attempt with your server and return its PassKit result.
    ///   - completion: 未抛错时接收一次最终结果，包括展示失败。 Receives one outcome, including presentation failure, unless this call throws.
    /// - Throws: 设备或卡不可用，或已有付款。 Device or card unavailable, or payment already active.
    public func present(
        request: PKPaymentRequest,
        authorizationHandler: @escaping ApplePayAuthorizationHandler,
        completion: @escaping ApplePayCompletion
    ) throws {
        guard session == nil else {
            throw ApplePayError.paymentInProgress
        }

        switch availability(networks: request.supportedNetworks, capabilities: request.merchantCapabilities) {
        case .available:
            break
        case .applePayUnavailable:
            throw ApplePayError.applePayUnavailable
        case .supportedCardUnavailable:
            throw ApplePayError.supportedCardUnavailable
        }

        start(controller: PKPaymentAuthorizationController(paymentRequest: request),
              authorizationHandler: authorizationHandler, completion: completion)
    }

    func start(
        controller: PKPaymentAuthorizationController,
        authorizationHandler: @escaping ApplePayAuthorizationHandler,
        completion: @escaping ApplePayCompletion
    ) {
        let session = PaymentSession(
            controller: controller,
            authorizationHandler: authorizationHandler,
            // PassKit 弱引用代理，保留到结束。Keep the weak PassKit delegate alive until finish.
            completion: { [self] result in
                withExtendedLifetime(self) { completion(result) }
            }
        )
        self.session = session
        controller.delegate = self

        controller.present { [weak self, weak session] presented in
            Task { @MainActor in
                guard let self, let session, self.session === session else { return }
                switch session.phase {
                case .presenting, .cancelling:
                    let cancelled = session.phase == .cancelling
                    if !presented {
                        self.finish(session, result: .failure(cancelled ? .cancelled : .presentationFailed))
                    } else if cancelled {
                        self.dismiss(session, result: .failure(.cancelled))
                    } else {
                        session.phase = .active
                    }
                case .active, .dismissing:
                    break
                }
            }
        }
    }

    /// 展示已有请求。 Presents an existing request. 通过两个回调之一报告结果。 Calls one of the two callbacks.
    /// - Parameters:
    ///   - request: 已由调用方校验的完整请求，跳过构建器。 Caller-validated request, bypassing the builder.
    ///   - authorizationHandler: 每次授权时向服务端确认并返回系统结果。 Confirm each attempt with your server and return its PassKit result.
    ///   - onSuccess: 面板关闭后收到已授权付款。 Receives the authorized payment after dismissal.
    ///   - onFailure: 接收同步检查错误或异步失败，包括取消。 Receives preflight errors or asynchronous failures including cancellation.
    public func present(
        request: PKPaymentRequest,
        authorizationHandler: @escaping ApplePayAuthorizationHandler,
        onSuccess: @escaping ApplePaySuccessHandler,
        onFailure: @escaping ApplePayFailureHandler
    ) {
        route(onSuccess: onSuccess, onFailure: onFailure) { completion in
            try present(
                request: request,
                authorizationHandler: authorizationHandler,
                completion: completion
            )
        }
    }

    /// 取消当前面板，空闲时无操作。已确认的成功结果优先，关闭面板无法撤销扣款。
    /// Cancels the current sheet, if any. Confirmed success takes precedence. Dismissal cannot reverse a charge.
    public func cancel() {
        guard let session else { return }
        switch session.phase {
        case .presenting:
            session.phase = .cancelling
        case .active:
            dismiss(session, result: session.authorizedPayment.map { .success($0) } ?? .failure(.cancelled))
        case .cancelling, .dismissing:
            break
        }
    }

    private func dismiss(_ session: PaymentSession, result: Result<PKPayment, ApplePayError>) {
        guard session.phase != .dismissing else { return }
        session.phase = .dismissing
        // 先清空再应答，防止同步重入。Clear before replying to prevent reentrancy.
        let reply = session.reply
        session.reply = nil
        session.task?.cancel()
        reply?(PKPaymentAuthorizationResult(status: .failure, errors: []))
        let didDismiss: @MainActor @Sendable () -> Void = { [weak self, weak session] in
            guard let session else { return }
            self?.finish(session, result: result)
        }
        session.controller.dismiss {
            Task { @MainActor in didDismiss() }
        }
    }

    private func route(
        onSuccess: @escaping ApplePaySuccessHandler,
        onFailure: @escaping ApplePayFailureHandler,
        start: (@escaping ApplePayCompletion) throws -> Void
    ) {
        do {
            try start { result in
                switch result {
                case let .success(payment): onSuccess(payment)
                case let .failure(error): onFailure(error)
                }
            }
        } catch {
            onFailure(error as? ApplePayError ?? .authorizationFailed([error]))
        }
    }

    private func availability(networks: [PKPaymentNetwork], capabilities: PKMerchantCapability) -> ApplePayAvailability {
        guard PKPaymentAuthorizationController.canMakePayments() else {
            return .applePayUnavailable
        }
        guard PKPaymentAuthorizationController.canMakePayments(
            usingNetworks: networks,
            capabilities: capabilities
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
        session.controller.delegate = nil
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
    /// 供 PassKit 调用，将授权交给商户处理。 PassKit delegate entry for merchant authorization.
    /// - Parameters:
    ///   - controller: 发起授权的系统控制器。 Controller requesting authorization.
    ///   - payment: 本次待确认的付款。 Payment to confirm for this attempt.
    ///   - completion: 向系统回复一次授权结果。 Replies to PassKit once for this attempt.
    public func paymentAuthorizationController(
        _ controller: PKPaymentAuthorizationController,
        didAuthorizePayment payment: PKPayment,
        handler completion: @escaping (PKPaymentAuthorizationResult) -> Void
    ) {
        guard let session, session.controller === controller,
              session.phase == .active || session.phase == .presenting,
              session.reply == nil, session.authorizedPayment == nil else {
            completion(PKPaymentAuthorizationResult(status: .failure, errors: []))
            return
        }

        session.phase = .active
        session.reply = completion
        let authorize = session.authorizationHandler
        session.task = Task { @MainActor [weak self, weak session] in
            guard !Task.isCancelled else { return }
            let result: PKPaymentAuthorizationResult
            do {
                result = try await authorize(payment)
            } catch {
                result = PKPaymentAuthorizationResult(status: .failure, errors: [error])
            }
            // 等待期间面板可能已关闭。The sheet may have closed during authorization.
            guard let session, self?.session === session, let reply = session.reply else { return }
            session.reply = nil
            session.task = nil
            session.lastAuthorizationErrors = result.errors
            if result.status == .success { session.authorizedPayment = payment }
            reply(result)
        }
    }

    /// 供 PassKit 调用，关闭面板并报告结果。 PassKit delegate entry for dismissal and completion.
    /// - Parameter controller: 已结束流程的控制器。 Controller whose payment flow ended.
    public func paymentAuthorizationControllerDidFinish(
        _ controller: PKPaymentAuthorizationController
    ) {
        guard let session, session.controller === controller else { return }

        if let payment = session.authorizedPayment {
            dismiss(session, result: .success(payment))
        } else if let errors = session.lastAuthorizationErrors, session.reply == nil {
            dismiss(session, result: .failure(.authorizationFailed(errors)))
        } else {
            dismiss(session, result: .failure(.cancelled))
        }
    }

#if os(macOS)
    /// 为 macOS 面板选择窗口。 Selects the macOS presentation window.
    /// - Parameter controller: 请求窗口的支付控制器。 Controller requesting a window.
    /// - Returns: 当前主键窗口，没有时返回 nil。 Current key window, or nil if absent.
    public func presentationWindow(
        for controller: PKPaymentAuthorizationController
    ) -> NSWindow? {
        NSApplication.shared.keyWindow
    }
#endif

}

@MainActor
private final class PaymentSession {
    let controller: PKPaymentAuthorizationController
    let authorizationHandler: ApplePayAuthorizationHandler
    let completion: ApplePayCompletion
    enum Phase { case presenting, cancelling, active, dismissing }
    var phase = Phase.presenting
    var reply: ((PKPaymentAuthorizationResult) -> Void)?
    var task: Task<Void, Never>?
    var authorizedPayment: PKPayment?
    var lastAuthorizationErrors: [Error]?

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
