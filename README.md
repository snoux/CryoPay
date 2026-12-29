![CryoPay 中文封面](./assets/CryoPay-zh.svg)

简体中文 · [English](./README.en.md)

# CryoPay

用 Swift 构建 Apple Pay 请求、展示系统面板并处理授权。商户服务端或支付服务商负责扣款。

## 安装

在 Xcode 的 **File → Add Package Dependencies…** 输入 `https://github.com/snoux/CryoPay.git`，选择 **Exact Version** → [1.0.0](https://github.com/snoux/CryoPay/releases/tag/1.0.0)。需要 Swift 工具链 6.3 或更高版本。

- 添加 `CryoPay` 核心库，支持 iOS 16+ 和 macOS 11+。
- iOS 按需添加 `CryoPaySwiftUI` 或 `CryoPayUIKit`。这两个模块只展示系统按钮并转发点击。

**本地开发版尚未发布。** 取消与延迟回调隔离、重复授权保护和明细及配送费的 NaN 校验仅在本地修改中。要验证这些修复，请在 Xcode 中添加本地包。下方示例也适用于 1.0.0。

## 先离线构建一次请求

新建 macOS Command Line Tool，添加核心库，将默认 main.swift 改名为 Demo.swift 并替换全部内容。运行后控制台应输出 `USD 12`。这一步无需商户证书，不会弹出支付面板。

```swift
import CryoPay
import PassKit

@main
struct Demo {
    static func main() throws {
        let builder = ApplePayRequestBuilder(configuration: .init(
            merchantIdentifier: "merchant.com.example",
            countryCode: "us", currencyCode: "usd", supportedNetworks: [.visa]
        ))
        let request = try builder.makeRequest(total: .init(label: "Bookshop", amount: 12))
        print(request.currencyCode, request.paymentSummaryItems[0].amount)
    }
}
```

## 在 iOS 应用里接入支付面板

1. 按 [Apple Pay 设置指南](https://developer.apple.com/documentation/passkit/setting-up-apple-pay) 配置 Merchant ID 和支付处理证书。在应用的 **Signing & Capabilities → Apple Pay** 勾选同一个 ID。
2. 将下面的 Checkout 放入应用，替换商户 ID、国家、币种和卡组织。使用 `Decimal` 金额，自行计算最终总额。示例中图书 15 美元，优惠 3 美元，应付 12 美元。
3. 添加下方任一按钮并展示对应页面。设备和卡片可用时，点击会请求展示面板。示例授权始终失败，不上传令牌，面板可能允许重试。

```swift
import CryoPay
import PassKit

@MainActor
final class Checkout {
    let client = ApplePayClient(configuration: .init(
        merchantIdentifier: "merchant.com.example",
        countryCode: "US", currencyCode: "USD", supportedNetworks: [.visa]
    ))

    func pay() {
        client.present(
            items: [.init(label: "Book", amount: 15), .init(label: "Coupon", amount: -3)],
            total: .init(label: "Bookshop", amount: 12),
            authorizationHandler: { _ in
                // 演示始终拒绝授权。
                PKPaymentAuthorizationResult(status: .failure, errors: [])
            },
            onSuccess: { _ in print("Authorized") },
            onFailure: { error in print(error) }
        )
    }
}
```

正式接入时将闭包参数改为 `payment`，把 `payment.token.paymentData` 和订单标识送到可信服务端。仅在服务端确认成功后返回 `.success`。服务端应按订单防止重复扣款，发货前核实订单状态。私钥留在服务端。

### SwiftUI

在应用窗口展示 `CheckoutView()`，用页面状态保留客户端。

```swift
import CryoPaySwiftUI
import SwiftUI

@MainActor
struct CheckoutView: View {
    @State private var checkout = Checkout()

    var body: some View {
        ApplePayButton(.buy, style: .black) { checkout.pay() }
            .frame(height: 48)
    }
}
```

### UIKit

展示 `CheckoutViewController()`，按钮会居中显示。

```swift
import CryoPayUIKit
import UIKit

final class CheckoutViewController: UIViewController {
    private let checkout = Checkout()

    override func viewDidLoad() {
        super.viewDidLoad()
        let button = ApplePayButtonView { [weak self] in self?.checkout.pay() }
        button.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(button)
        NSLayoutConstraint.activate([
            button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            button.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            button.widthAnchor.constraint(equalToConstant: 200),
            button.heightAnchor.constraint(equalToConstant: 48)
        ])
    }
}
```

## 排查付款问题

- **面板未出现**。检查 `client.availability()`。遇到 `.applePayUnavailable` 时提供其他支付方式，遇到 `.supportedCardUnavailable` 时核对 Wallet 卡片和商户支持的卡组织。若收到 `.presentationFailed`，检查签名和商户权限。
- **请求被拒绝**。遇到 `.invalidConfiguration` 时检查商户 ID、两字母地区和三字母币种。遇到 `.invalidPaymentSummary` 时检查空标签、无效金额和负总额。折扣可以为负，总计必须是 `.final`。传入自定义 `present(request:…)` 前请自行校验请求。
- **重复点击**。为同一订单保留同一个客户端直到回调结束，使用 `isPaymentInProgress` 防止重复提交。已有付款时会收到 `.paymentInProgress`。
- **授权失败或取消**。授权处理器可能因重试被多次调用。最终结果通过 `onSuccess` 或 `onFailure` 返回。使用抛错重载时，同步检查失败会直接抛错，展示失败通过 `completion` 返回。调用 `client.cancel()` 关闭面板无法撤销已提交的扣款。遇到 `.cancelled`、超时或 `.authorizationFailed` 时先向服务端查询订单，再决定是否重试。

运行 `swift test` 可检查本地模拟流程。完整验证还需使用正确签名的应用、支持 Apple Pay 的设备、沙盒测试卡和测试服务端。
