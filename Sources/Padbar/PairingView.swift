import PadbarKit
import SwiftUI

struct PairingView: View {
    @ObservedObject var model: AppModel
    @State private var code = ""
    @State private var address = ""
    @FocusState private var typing: Bool

    private var rejected: Bool { model.errorMessage == PadbarError.wrongCode.localizedDescription }

    var body: some View {
        Group {
            switch model.pairingStep {
            case .idle: chooser
            case .connecting(let name): connecting(name)
            case .enterCode(let name): codeEntry(name)
            }
        }
        .onChange(of: model.pairingStep) { _ in code = "" }
    }

    private var chooser: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Choose your TV").font(.system(size: 16, weight: .bold))
            Text(model.unpaired.isEmpty ? "Searching the network…" : "Found on your network")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            ForEach(model.unpaired) { tv in
                Button {
                    model.pair(with: tv)
                } label: {
                    HStack {
                        Text(tv.name)
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                }
                .buttonStyle(GlassButtonStyle(shape: RoundedRectangle(cornerRadius: 14, style: .continuous)))
            }
            Text("Or enter its address")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.top, 24)
            HStack {
                TextField("IP address", text: $address)
                    .textFieldStyle(.plain)
                    .onSubmit { model.pair(address: address) }
                Button {
                    model.pair(address: address)
                } label: {
                    Text("Pair").padding(.horizontal, 14).frame(height: 26)
                }
                .buttonStyle(.glassPrimary)
                .disabled(address.isEmpty)
            }
            .padding(.leading, 12)
            .padding(4)
            .background(Capsule().fill(Color.primary.opacity(0.07)))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func connecting(_ name: String) -> some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Connecting to \(name)…").font(.system(size: 15, weight: .bold))
            Text("A code will appear on the TV").font(.system(size: 11)).foregroundStyle(.secondary)
            cancel.padding(.top, 12)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }

    private func codeEntry(_ name: String) -> some View {
        VStack(spacing: 12) {
            Text("Pair with \(name)").font(.system(size: 16, weight: .bold))
            Text(rejected ? "That code does not match. Try again." : "Type the code shown on your TV")
                .font(.system(size: 11))
                .foregroundStyle(rejected ? Color.red : Color.secondary)
            codeBoxes.padding(.vertical, 14)
            Button {
                model.submit(code: code)
            } label: {
                Text("Pair").frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.glassPrimary)
            .disabled(code.count != 6)
            cancel
            Text("Needed once. The key stays in your Keychain.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    /// Six boxes drawn over an invisible field, which does the typing.
    private var codeBoxes: some View {
        ZStack {
            TextField("Code", text: $code)
                .textFieldStyle(.plain)
                .focused($typing)
                .opacity(0.02)
                .onSubmit { model.submit(code: code) }
                .onChange(of: code) { value in
                    let cleaned = String(value.uppercased().filter(\.isHexDigit).prefix(6))
                    if cleaned != value { code = cleaned }
                    if !cleaned.isEmpty && cleaned.count < 6 { model.errorMessage = nil }
                }
            HStack(spacing: 8) {
                ForEach(0..<6, id: \.self) { index in
                    let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
                    Text(character(index))
                        .font(.system(size: 20, weight: .semibold))
                        .frame(width: 36, height: 46)
                        .background(shape.fill(Color.primary.opacity(0.08)))
                        .overlay(shape.strokeBorder(border(index), lineWidth: index == code.count ? 2 : 1))
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { typing = true }
            .accessibilityHidden(true)
        }
        .onAppear { typing = true }
    }

    private var cancel: some View {
        Button("Cancel") { model.cancelPairing() }
            .buttonStyle(.plain)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
    }

    private func character(_ index: Int) -> String {
        index < code.count ? String(Array(code)[index]) : ""
    }

    private func border(_ index: Int) -> Color {
        if rejected { return .red }
        return index == code.count ? Theme.iris : .clear
    }
}
