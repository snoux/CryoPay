![CryoPay cover](./assets/CryoPay.svg)

[简体中文](./README.md) · English

# CryoPay

Build Apple Pay requests, present the system sheet and handle authorization in Swift. Your server or payment processor handles the charge.

## Install

In Xcode, choose **File → Add Package Dependencies…**, enter `https://github.com/snoux/CryoPay.git` and select **Exact Version** → [1.0.0](https://github.com/snoux/CryoPay/releases/tag/1.0.0). Use Swift tools 6.3 or later.

- Add `CryoPay` for the core API on iOS 16+ or macOS 11+.
- On iOS, optionally add `CryoPaySwiftUI` or `CryoPayUIKit`. Both display native buttons and forward taps.

**Unreleased local changes** isolate cancellation and late callbacks, guard against overlapping authorizations and reject NaN line items and shipping prices. Add the local package in Xcode to try these fixes. The examples also work with 1.0.0.

## Build a request offline

Create a macOS Command Line Tool, add the core product, rename main.swift to Demo.swift and replace its contents below. Run it to see `USD 12` in the console. This requires no merchant certificate and opens no sheet.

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

## Present the sheet in an iOS app

1. Follow [Apple Pay setup](https://developer.apple.com/documentation/passkit/setting-up-apple-pay) to configure a Merchant ID and payment processing certificate. Select the same ID in **Signing & Capabilities → Apple Pay**.
2. Add Checkout below to the app. Replace the merchant ID, country, currency and card networks. Calculate the final total yourself using Decimal. Here a $15 book costs $12 after a $3 discount.
3. Present either screen below. On an eligible device with a supported card, tapping the button requests the sheet. The demo always declines authorization locally without uploading tokens. The sheet may offer a retry.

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
                // Always decline in this demo.
                PKPaymentAuthorizationResult(status: .failure, errors: [])
            },
            onSuccess: { _ in print("Authorized") },
            onFailure: { error in print(error) }
        )
    }
}
```

For production, name the closure argument `payment` and send `payment.token.paymentData` with the order ID to your trusted server. Return `.success` only after server confirmation. Prevent duplicate charges per order and verify order status before fulfillment. Keep private keys on the server.

### SwiftUI

Show `CheckoutView()` in the app window. View state keeps the client alive.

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

Present `CheckoutViewController()` to display a centered button.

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

## Troubleshoot checkout

- **No sheet appears.** Check `client.availability()`. Offer another payment method for `.applePayUnavailable`. For `.supportedCardUnavailable`, check Wallet cards against accepted networks. For `.presentationFailed`, check signing and merchant entitlements.
- **Request rejected.** For `.invalidConfiguration`, check the merchant ID, two-letter country and three-letter currency. For `.invalidPaymentSummary`, check for blank labels, invalid amounts or a negative total. Discounts may be negative. The total must be `.final`. Validate custom requests yourself before using `present(request:…)`.
- **Repeated taps.** Keep the same client alive for the order through completion. Use `isPaymentInProgress` to prevent another submission and avoid `.paymentInProgress`.
- **Failure or cancellation.** Retries can invoke the authorization handler several times. Expect the final outcome in `onSuccess` or `onFailure`. The throwing overload throws preflight errors synchronously and reports presentation failure via `completion`. Calling `client.cancel()` cannot reverse a submitted charge. Check server order status after `.cancelled`, a timeout or `.authorizationFailed` before retrying.

Run `swift test` for local simulations. End-to-end verification requires a signed app, an eligible device, sandbox cards and a test server.
