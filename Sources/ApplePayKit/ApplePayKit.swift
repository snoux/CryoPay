/// ApplePayKit 提供对 PassKit Apple Pay 支付流程的轻量封装。
///
/// 使用 `ApplePayClient` 创建支付请求并展示系统支付面板。支付令牌必须发送到商户服务端或
/// 支付服务商完成扣款，ApplePayKit 不会在客户端直接处理或保存支付令牌。
/// `ApplePayKitSwiftUI` 和 `ApplePayKitUIKit` 模块提供可选的官方样式按钮；
/// 只引入本核心模块时，接入方也可以使用自己的支付入口。
public enum ApplePayKit {}
