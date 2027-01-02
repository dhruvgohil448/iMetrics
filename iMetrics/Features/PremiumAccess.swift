import AuthenticationServices
import StoreKit
import SwiftUI

enum PublisherLinks {
    private static let values: [String: String] = {
        guard let path = Bundle.main.url(forResource: "AccountService", withExtension: "plist"),
              let data = try? Data(contentsOf: path) else { return [:] }
        return (try? PropertyListDecoder().decode([String: String].self, from: data)) ?? [:]
    }()

    static func url(_ key: String) -> URL? {
        guard let value = values[key], let url = URL(string: value), url.scheme == "https",
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil else { return nil }
        return url
    }
}

// Never forward an Apple authorization code to a redirect destination.
private final class AccountTransport: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

@MainActor
final class PremiumAccess: ObservableObject {
    static let productID = "imetrics.premium.lifetime"
    @Published private(set) var product: Product?
    @Published private(set) var purchased = false
    @Published private(set) var founder = false
    @Published private(set) var appleUser: String?
    @Published private(set) var busy = false
    @Published var message: String?
    var unlocked: Bool { purchased || founder }

    static var endpoint: URL? {
        #if DEBUG && !IMETRICS_MANAGED
        return nil
        #else
        return PublisherLinks.url("Endpoint")
        #endif
    }

    private var revision = 0
    private var accountRevision = 0

    func observe() async {
        for await update in StoreKit.Transaction.updates {
            guard !Task.isCancelled else { return }
            if case .verified(let transaction) = update, transaction.productID == Self.productID {
                if transaction.revocationDate != nil {
                    revision += 1
                    purchased = false
                } else {
                    await refresh()
                }
                await transaction.finish()
            }
        }
    }

    func refresh() async {
        revision += 1
        let current = revision
        var valid = false
        for await item in StoreKit.Transaction.currentEntitlements {
            if case .verified(let transaction) = item, transaction.productID == Self.productID,
               transaction.productType == .nonConsumable, transaction.revocationDate == nil {
                valid = true
            }
        }
        if current == revision { purchased = valid }
    }

    func loadOffer() async {
        do {
            product = try await Product.products(for: [Self.productID]).first { $0.type == .nonConsumable }
        } catch { product = nil }
    }

    func purchase() async {
        guard !busy, !unlocked, let product else { return }
        busy = true
        defer { busy = false }
        message = nil
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                guard transaction.productID == Self.productID, transaction.revocationDate == nil else {
                    message = "Purchase unavailable. Try restoring purchases."
                    return
                }
                await refresh()
                await transaction.finish()
                if !purchased { message = "Access is still pending. Try restoring purchases." }
            case .success(.unverified(_, _)): message = "Apple could not verify this purchase."
            case .pending: message = "Waiting for purchase approval."
            case .userCancelled: break
            @unknown default: message = "Purchase unavailable."
            }
        } catch { message = "Purchase could not be completed. Try again later." }
    }

    func restore() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refresh()
            message = purchased ? "Purchase restored." : "No premium purchase found for this App Store account."
        } catch { message = "Could not restore purchases. Try again later." }
    }

    func checkCredential() async {
        guard let user = appleUser else { return }
        do {
            let state = try await ASAuthorizationAppleIDProvider().credentialState(forUserID: user)
            if appleUser == user && state != .authorized { signOut() }
        } catch {
            // A temporary connection failure is not evidence of revocation.
        }
    }

    func signOut() {
        accountRevision += 1
        appleUser = nil
        founder = false
        message = nil
    }

    private struct Request: Encodable { let code: String; let delete: Bool }
    private struct Reply: Decodable { let founder: Bool; let deleted: Bool }

    func authenticate(_ result: Result<ASAuthorization, Error>, deleting: Bool) async {
        guard !busy, let url = Self.endpoint else { return }
        let currentAccount = accountRevision
        guard case .success(let authorization) = result,
              let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let data = credential.authorizationCode, let code = String(data: data, encoding: .utf8),
              !code.isEmpty else {
            message = "Apple authorization did not finish."
            return
        }
        guard !deleting || credential.user == appleUser else {
            message = "Use the same Apple account to confirm deletion."
            return
        }
        busy = true
        defer { busy = false }
        do {
            let session = URLSession(configuration: .ephemeral, delegate: AccountTransport(), delegateQueue: nil)
            defer { session.finishTasksAndInvalidate() }
            // Wake a suspended staging service without sending the single-use code.
            message = "Connecting to the account service…"
            let readiness = url.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("ready")
            let (_, status) = try await session.data(for: URLRequest(url: readiness, timeoutInterval: 90))
            guard (status as? HTTPURLResponse)?.statusCode == 204 else { throw URLError(.badServerResponse) }
            guard currentAccount == accountRevision else { return }
            message = deleting ? "Deleting account…" : "Checking early access…"
            var request = URLRequest(url: url, timeoutInterval: 30)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(Request(code: code, delete: deleting))
            let (body, response) = try await session.data(for: request)
            guard response.url == url, (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            guard currentAccount == accountRevision else { return }
            let reply = try JSONDecoder().decode(Reply.self, from: body)
            guard reply.deleted == deleting else { throw URLError(.badServerResponse) }
            if deleting {
                signOut()
                message = "iMetrics account deleted."
            } else {
                appleUser = credential.user
                founder = reply.founder
                message = founder ? "Early access unlocked." : "The first 100 free places have been claimed."
            }
        } catch {
            guard currentAccount == accountRevision else { return }
            message = deleting ? "Deletion couldn’t be confirmed. Check your connection and try again." :
                "Couldn’t confirm your account status. Try again before purchasing."
        }
    }
}

struct PremiumView: View {
    @ObservedObject var access: PremiumAccess
    @State private var deleting = false
    @State private var confirmPurchase = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        List {
            Section {
                Text("Export a formatted PDF of your buyer notes. Local checklists and text sharing stay free.")
                if access.unlocked {
                    Label(access.purchased ? "Purchased" : "Early access", systemImage: "doc.richtext")
                }
                if let message = access.message { Text(message) }
                if access.busy { ProgressView() }
            } header: { Text("Premium PDF export") }
            if PremiumAccess.endpoint != nil {
                Section("Optional account") {
                    if access.appleUser == nil {
                        Text("The first 100 accounts get Premium free. Sign in before buying to check eligibility. Sign in again after relaunch to restore free access.")
                        appleButton(false)
                    } else {
                        Label("Signed in with Apple", systemImage: "person.crop.circle")
                        Button("Sign out") { access.signOut() }
                        Button("Delete account", role: .destructive) { deleting = true }
                    }
                }
            }
            if PremiumAccess.endpoint == nil && !access.unlocked {
                Section("Access") {
                    Text("New purchases and Apple sign-in are unavailable in this build. You can still share text for free or restore an existing purchase.")
                }
            }
            Section("App Store") {
                if !access.unlocked && PremiumAccess.endpoint != nil {
                    if let product = access.product {
                        Button("Buy once · " + product.displayPrice) {
                            if access.appleUser == nil { confirmPurchase = true }
                            else { Task { await access.purchase() } }
                        }
                        .confirmationDialog("Check for free access first?", isPresented: $confirmPurchase, titleVisibility: .visible) {
                            Button("Buy once · " + product.displayPrice) { Task { await access.purchase() } }
                            Button("Go back", role: .cancel) {}
                        } message: {
                            Text("The first 100 registered accounts get PDF export free. Go back to sign in with Apple, or continue with a one-time purchase.")
                        }
                    } else {
                        Text("Price unavailable. Check your App Store connection.")
                        Button("Reload price") { Task { await access.loadOffer() } }
                    }
                }
                Button("Restore purchases") { Task { await access.restore() } }
            }
            NavigationLink("Privacy") { PrivacyNotice() }
        }
        .disabled(access.busy)
        .onReceive(NotificationCenter.default.publisher(for: ASAuthorizationAppleIDProvider.credentialRevokedNotification)) { _ in
            access.signOut()
        }
        .navigationTitle("Premium")
        .task {
            await access.checkCredential()
            await access.refresh()
            if PremiumAccess.endpoint != nil && !access.unlocked { await access.loadOffer() }
        }
        .sheet(isPresented: $deleting) {
            ScrollView {
                VStack(spacing: 20) {
                    Text("Delete your iMetrics account?").font(.title2.bold())
                    Text("Confirm with Apple to remove your account and any free early access permanently. Your App Store purchase and shared copies are unaffected.")
                    appleButton(true)
                    Button("Cancel") { deleting = false }.frame(minHeight: 44)
                }.padding()
            }.presentationDetents([.medium, .large])
        }
    }

    private func appleButton(_ delete: Bool) -> some View {
        SignInWithAppleButton(delete ? .continue : .signIn) { request in
            request.requestedScopes = []
        } onCompletion: { result in
            deleting = false
            Task { await access.authenticate(result, deleting: delete) }
        }
        .signInWithAppleButtonStyle(scheme == .dark ? .white : .black)
        .frame(height: 50)
    }
}
