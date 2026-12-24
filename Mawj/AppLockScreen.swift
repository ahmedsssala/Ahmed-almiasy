import SwiftUI
import MawjCore

/// Full-screen lock shown by the privacy shield, with PIN, biometric and recovery unlocking.
struct AppLockScreen: View {
    @Bindable var lock: AppLockController

    var body: some View {
        NavigationStack {
            Group {
                if let authorization = lock.recoveryAuthorization {
                    AppPINSetupForm(lock: lock, authorization: authorization, completed: {})
                        .navigationTitle(L10n.t("Reset Mawj PIN")).navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button(L10n.t("Cancel")) { lock.cancelRecovery() }.disabled(lock.isBusy)
                            }
                        }
                } else {
                    LockedPane(lock: lock)
                        .navigationTitle(L10n.t("Mawj")).navigationBarTitleDisplayMode(.inline)
                }
            }
            .background(Color(uiColor: .systemBackground))
        }
        .tint(Color.mawjAccent).scrollIndicators(.hidden)
        .mawjLocalization()
        .task { await lock.unlockWithBiometrics(automatically: true) }
    }
}

/// The PIN prompt shown while Mawj is locked.
private struct LockedPane: View {
    @Bindable var lock: AppLockController
    @State private var pin = ""
    @State private var failedAttempts = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: "lock.fill").font(.system(size: 40)).foregroundStyle(.orange)
                    .accessibilityHidden(true)
                Text(L10n.t("Mawj is locked")).font(.title2.weight(.semibold))
                Text(L10n.t("Enter your six-digit PIN to continue.")).font(.subheadline).foregroundStyle(.secondary)
                if !lock.storageUnavailable {
                    AppPINField(title: L10n.t("Mawj PIN"), text: $pin)
                        .textFieldStyle(.roundedBorder).accessibilityIdentifier("app-lock-pin")
                    Button(action: unlock) {
                        Text(L10n.t("Unlock")).opacity(lock.isBusy ? 0 : 1)
                            .frame(maxWidth: .infinity)
                            .overlay {
                                if lock.isBusy { ProgressView().tint(.white) }
                            }
                    }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .disabled(!AppLockController.validPIN(pin) || lock.isBusy)
                    .accessibilityLabel(lock.isBusy ? L10n.t("Authenticating") : L10n.t("Unlock"))
                    .accessibilityIdentifier("app-lock-unlock")
                    if lock.biometricsEnabled, let name = lock.biometricName {
                        Button(L10n.format("Unlock with %@", name)) {
                            Task { await lock.unlockWithBiometrics() }
                        }.disabled(lock.isBusy)
                    }
                } else {
                    Button(L10n.t("Retry secure storage")) { lock.reload() }.disabled(lock.isBusy)
                }
                if let message = lock.message {
                    Text(message).font(.footnote).foregroundStyle(.secondary)
                }
                AppLockRetryLabel(deadline: lock.retryAfter)
                Button(L10n.t("Forgot PIN?")) { Task { await lock.authorizeRecovery() } }
                    .disabled(lock.isBusy || !lock.canRecover)
            }
            .padding(28).frame(maxWidth: 380).frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: lock.revision) { _, _ in pin = "" }
        .sensoryFeedback(.error, trigger: failedAttempts)
    }

    private func unlock() {
        let value = pin
        pin = ""
        Task {
            let unlocked = await lock.unlock(pin: value)
            if !unlocked { failedAttempts += 1 }
        }
    }
}

struct AppLockRetryLabel: View {
    let deadline: Date?
    var body: some View {
        if let deadline {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                if deadline > context.date {
                    Text(L10n.format("Try your PIN again in %d seconds", Int(ceil(deadline.timeIntervalSince(context.date)))))
                        .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                }
            }
        }
    }
}
