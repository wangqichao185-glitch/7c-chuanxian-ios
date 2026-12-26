import SwiftUI
import UIKit

let brandGreen = Color(red: 0.04, green: 0.42, blue: 0.28)
let brandDarkGreen = Color(red: 0.04, green: 0.24, blue: 0.18)

/// 订单状态四步：待穿线 → 穿线中 → 可取拍 → 已取走
struct StatusStepsView: View {
    var status: String

    private let steps = ["pending", "stringing", "done", "picked_up"]
    private let titles = ["待穿线", "穿线中", "可取拍", "已取走"]

    var body: some View {
        if status == "cancelled" {
            Label("订单已取消", systemImage: "xmark.circle.fill")
                .foregroundStyle(.red)
                .font(.headline)
        } else {
            let current = steps.firstIndex(of: status) ?? 0
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, _ in
                    VStack(spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(index <= current ? brandGreen : Color.gray.opacity(0.3))
                                .frame(width: 30, height: 30)
                            if index < current {
                                Image(systemName: "checkmark")
                                    .font(.caption.bold())
                                    .foregroundStyle(.white)
                            } else {
                                Text("\(index + 1)")
                                    .font(.caption.bold())
                                    .foregroundStyle(.white)
                            }
                        }
                        Text(titles[index])
                            .font(.caption)
                            .foregroundStyle(index <= current ? .primary : .secondary)
                    }
                    .frame(maxWidth: .infinity)
                    if index < steps.count - 1 {
                        Rectangle()
                            .fill(index < current ? brandGreen : Color.gray.opacity(0.3))
                            .frame(height: 3)
                            .padding(.top, 14)
                    }
                }
            }
        }
    }
}

/// 收款码 +「我已付款」标记。实体穿线服务付款，扫微信/支付宝个人收款码，
/// 付完点按钮通知店主，店主手动确认到账（与网站同一套流程）。
struct PayView: View {
    var code: String
    var amountCents: Int
    var payStatus: String
    var payMethod: String
    /// 标记已付款成功后的回调（用来刷新进度）
    var onMarkedPaid: (() -> Void)? = nil

    @State private var localStatus: String = ""
    @State private var localMethod: String = ""
    @State private var isMarking = false
    @State private var errorText: String? = nil

    private var effectiveStatus: String { localStatus.isEmpty ? payStatus : localStatus }
    private var effectiveMethod: String { localMethod.isEmpty ? payMethod : localMethod }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if effectiveStatus == "paid" {
                Label("已付款 \(yuanText(amountCents))", systemImage: "checkmark.seal.fill")
                    .font(.headline)
                    .foregroundStyle(brandGreen)
            } else if effectiveStatus == "pending_confirm" {
                Label(
                    "已提交付款（\(effectiveMethod == "alipay" ? "支付宝" : "微信") \(yuanText(amountCents))），等店主确认到账",
                    systemImage: "clock.fill"
                )
                .font(.subheadline.bold())
                .foregroundStyle(.orange)
            } else {
                Text("扫码付款 \(yuanText(amountCents))")
                    .font(.headline)
                Text("用微信或支付宝扫下面的收款码，金额填上面这个数。付完点对应的「已付款」按钮，店主确认到账后状态会更新。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(alignment: .top, spacing: 16) {
                    payColumn(
                        title: "微信收款码",
                        imageURL: APIClient.shared.wechatPayImageURL,
                        buttonTitle: "微信已付款",
                        method: "wechat"
                    )
                    payColumn(
                        title: "支付宝收款码",
                        imageURL: APIClient.shared.alipayPayImageURL,
                        buttonTitle: "支付宝已付款",
                        method: "alipay"
                    )
                }

                if let errorText {
                    Text(errorText)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private func payColumn(title: String, imageURL: URL, buttonTitle: String, method: String) -> some View {
        VStack(spacing: 8) {
            AsyncImage(url: imageURL) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFit()
                case .failure:
                    VStack(spacing: 6) {
                        Image(systemName: "qrcode")
                            .font(.largeTitle)
                        Text("收款码加载失败\n请联系店主")
                            .font(.caption2)
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(.secondary)
                default:
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 150)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.gray.opacity(0.25), lineWidth: 1)
            )

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)

            Button {
                markPaid(method: method)
            } label: {
                if isMarking {
                    ProgressView()
                } else {
                    Text(buttonTitle)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(brandGreen)
            .disabled(isMarking)
        }
        .frame(maxWidth: .infinity)
    }

    private func markPaid(method: String) {
        isMarking = true
        errorText = nil
        Task {
            do {
                try await APIClient.shared.markPaid(code: code, method: method)
                localStatus = "pending_confirm"
                localMethod = method
                onMarkedPaid?()
            } catch {
                errorText = error.localizedDescription
            }
            isMarking = false
        }
    }
}

/// 复制到剪贴板的小工具
func copyToPasteboard(_ text: String) {
    UIPasteboard.general.string = text
}
