import SwiftUI
import MawjCore

struct SocialAccessSettingsView: View {
    @State private var access = SocialAccessStore.shared
    var body: some View {
        Form {
            Section {
                ForEach(SocialPlatform.allCases) { site in
                    let status = access.hasCookies(for: site) ? L10n.t("Cookies saved") : L10n.t("No cookies saved")
                    NavigationLink {
                        SocialSiteSettingsView(site: site, access: access)
                    } label: {
                        LabeledContent(site.name, value: status)
                    }
                    .accessibilityIdentifier("social-status-\(site.rawValue)")
                    .accessibilityLabel(site.name)
                    .accessibilityValue(status)
                }
            } footer: {
                Text(
                    L10n.t("Sign in on the website. Cookies stay securely on this device; sign-in does not guarantee access.")
                )
            }
        }
        .navigationTitle(L10n.t("Cookies")).navigationBarTitleDisplayMode(.inline)
    }
}

private struct SocialSiteSettingsView: View {
    let site: SocialPlatform
    @Bindable var access: SocialAccessStore
    @State private var signingIn = false
    @State private var removing = false
    @State private var clearing = false
    @State private var error: String?
    private var connected: Bool { access.hasCookies(for: site) }

    var body: some View {
        Form {
            Section {
                LabeledContent(
                    L10n.t("Saved cookies"),
                    value: connected ? L10n.format("%d cookies saved", access.cookieCounts[site, default: 0]) : L10n.t("No cookies saved"))
                Button {
                    signingIn = true
                } label: {
                    Label(
                        connected ? L10n.t("Reconnect on website") : L10n.t("Sign in on website"),
                        systemImage: "person.crop.circle.badge.checkmark")
                }.disabled(clearing)
                if let loadError = access.errors[site] {
                    Text(loadError).font(.footnote).foregroundStyle(.secondary)
                }
                Button(L10n.t("Disconnect and clear browser login"), role: .destructive) { removing = true }
                    .disabled(clearing)
            } footer: {
                Text(L10n.t("Sign in on the official website, then tap Save session."))
            }
        }
        .navigationTitle(site.name).navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $signingIn) {
            SocialLoginView(site: site)
        }
        .confirmationDialog(
            L10n.format("Delete saved %@ cookies and in-app browser data?", site.name),
            isPresented: $removing, titleVisibility: .visible
        ) {
            Button(L10n.t("Disconnect"), role: .destructive) {
                Task {
                    clearing = true
                    defer { clearing = false }
                    do {
                        try access.removeCookies(for: site)
                        await SocialLoginBrowserProfile.clear(site)
                    } catch { self.error = error.localizedDescription }
                }
            }.accessibilityIdentifier("confirm-disconnect-social")
        }
        .alert(
            L10n.t("Could not update cookies"),
            isPresented: Binding(
                get: { error != nil }, set: { if !$0 { error = nil } }
            )
        ) {
            Button(L10n.t("OK"), role: .cancel) { error = nil }
        } message: {
            Text(error ?? "")
        }
    }
}
