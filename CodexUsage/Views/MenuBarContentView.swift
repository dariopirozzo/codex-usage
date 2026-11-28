import SwiftUI
import AppKit

struct MenuBarContentView: View {
    @ObservedObject var model: UsageViewModel
    @State private var showingResets = false
    @State private var panelWindow = PanelWindowReference()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            if showingResets {
                resetsList
            } else {
            VStack(spacing: 16) {
                UsageWindowView(title: "5 horas", window: model.snapshot?.fiveHour ?? model.snapshot?.primary)
                Divider()
                UsageWindowView(title: "Semanal", window: model.snapshot?.weekly ?? model.snapshot?.secondary)
            }
            .padding(16)
            }
            Divider()
            footer
        }
        .frame(width: 300)
        .background(PanelWindowAccessor(reference: panelWindow))
        .onAppear { model.refresh() }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text("Codex Usage")
                .font(.system(size: 14, weight: .semibold))
                .fixedSize()
            Spacer(minLength: 0)
            HStack(spacing: 2) {
                Button { model.refresh() } label: {
                    ZStack {
                        Image(systemName: "arrow.clockwise")
                            .opacity(model.isRefreshing ? 0 : 1)
                        if model.isRefreshing {
                            ProgressView().controlSize(.mini)
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
                }
                .disabled(model.isRefreshing || model.consumingCreditID != nil)
                .help("Actualizar (⌘R)")
                .accessibilityLabel(model.isRefreshing ? "Actualizando" : "Actualizar")
                .keyboardShortcut("r")

                Menu {
                    Toggle("Iniciar con macOS", isOn: Binding(
                        get: { model.launchAtLogin },
                        set: { _ in model.toggleLaunchAtLogin() }
                    ))
                    Divider()
                    Button("Salir de Codex Usage") {
                        model.stop()
                        NSApplication.shared.terminate(nil)
                    }
                    .keyboardShortcut("q")
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Opciones")
                .accessibilityLabel("Opciones")

                Button {
                    panelWindow.window?.orderOut(nil)
                } label: {
                    Image(systemName: "xmark")
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .padding(.leading, 4)
                .help("Cerrar panel (Esc)")
                .accessibilityLabel("Cerrar panel")
                .keyboardShortcut(.cancelAction)
            }
            .font(.system(size: 12, weight: .medium))
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var resetsList: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { showingResets = false } label: {
                Label("Volver al uso", systemImage: "chevron.left")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            Text("Reinicios disponibles")
                .font(.system(size: 13, weight: .semibold))
            if let summary = model.snapshot?.resetCredits {
                if let credits = summary.credits, !credits.isEmpty {
                    ScrollView {
                        VStack(spacing: 12) {
                            ForEach(credits) { credit in
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(credit.title).font(.system(size: 12, weight: .medium))
                                        Text(credit.expiresAt.map {
                                            "Vence: " + $0.formatted(.dateTime.day().month().year().hour().minute())
                                        } ?? "Sin vencimiento")
                                        .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                    Button(model.consumingCreditID == credit.id ? "Usando…" : "Usar") {
                                        model.useResetCredit(credit)
                                    }
                                    .disabled(!model.canUse(credit))
                                    .accessibilityLabel("Usar " + credit.title)
                                }
                                Divider()
                            }
                        }
                    }
                    .frame(maxHeight: 230)
                    if credits.count < summary.availableCount {
                        Text("Mostrando \(credits.count) de \(summary.availableCount) reinicios.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    Text(summary.availableCount == 0 ? "No tenés reinicios disponibles." : "El detalle no está disponible. Volvé a actualizar.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text("No se pudo obtener el saldo de reinicios.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let message = model.resetMessage {
                Text(message).font(.caption).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Button { showingResets.toggle() } label: {
                    Text(model.snapshot?.resetCredits.map {
                        "\($0.availableCount) " + ($0.availableCount == 1 ? "reinicio disponible" : "reinicios disponibles")
                    } ?? "Reinicios: —")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
                .help(showingResets ? "Volver al uso" : "Ver reinicios disponibles")
                Spacer(minLength: 0)
                Text(model.isRefreshing ? "Actualizando…" : model.snapshot.map { DateFormatting.updated($0.fetchedAt) } ?? "Sin actualizar")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            if let error = model.errorMessage {
                Text(error + (model.snapshot == nil ? "" : " · datos anteriores"))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.caption)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}

// Keep a weak reference to this panel so closing it never targets another window.
private final class PanelWindowReference {
    weak var window: NSWindow?
}

private struct PanelWindowAccessor: NSViewRepresentable {
    let reference: PanelWindowReference

    func makeNSView(context: Context) -> WindowView {
        WindowView(reference: reference)
    }

    func updateNSView(_ nsView: WindowView, context: Context) {}

    final class WindowView: NSView {
        let reference: PanelWindowReference

        init(reference: PanelWindowReference) {
            self.reference = reference
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            reference.window = window
        }
    }
}
