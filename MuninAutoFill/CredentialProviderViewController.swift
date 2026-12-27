import AuthenticationServices
import SwiftUI

/// The AutoFill credential provider.
///
/// The system presents it when the user chooses the app for a login or
/// one-time code field, or taps one of the app's keyboard suggestions. The
/// interface is ``AutoFillView``, hosted as a child view controller. It
/// unlocks with Face ID or Touch ID, loads the vault, and returns the chosen
/// password or code to complete the request.
final class CredentialProviderViewController: ASCredentialProviderViewController {
    /// The API client, created once for the extension and passed to each model.
    private let api: any MuninAPI = MuninService(tokenProvider: .shared)

    /// Creates a plain container view for the SwiftUI interface.
    override func loadView() {
        #if os(macOS)
        view = NSView()
        preferredContentSize = NSSize(width: 440, height: 560)
        #else
        view = UIView()
        #endif
    }

    /// Shows the password list, with matches for the service first.
    override func prepareCredentialList(for serviceIdentifiers: [ASCredentialServiceIdentifier]) {
        show(AutoFillModel(mode: .passwords, serviceIdentifiers: serviceIdentifiers, api: api, handler: self))
    }

    /// Shows the site's passkeys and the password list, for a login field on a
    /// site that also accepts passkeys.
    override func prepareCredentialList(
        for serviceIdentifiers: [ASCredentialServiceIdentifier],
        requestParameters: ASPasskeyCredentialRequestParameters
    ) {
        let request = AutoFillModel.PasskeySignInRequest(
            relyingParty: requestParameters.relyingPartyIdentifier,
            clientDataHash: requestParameters.clientDataHash,
            allowedCredentials: requestParameters.allowedCredentials
        )
        show(AutoFillModel(mode: .passwordsAndPasskeys(request), serviceIdentifiers: serviceIdentifiers, api: api, handler: self))
    }

    /// Creates a passkey for a site, after unlocking. Munin's passkeys use
    /// ES256, so a site that doesn't accept it is turned down.
    override func prepareInterface(forPasskeyRegistration registrationRequest: any ASCredentialRequest) {
        guard let request = registrationRequest as? ASPasskeyCredentialRequest,
              let identity = request.credentialIdentity as? ASPasskeyCredentialIdentity,
              request.supportedAlgorithms.contains(.ES256) else {
            extensionContext.cancelRequest(withError: Self.error(.failed))
            return
        }
        let registration = AutoFillModel.PasskeyRegistrationRequest(
            relyingParty: identity.relyingPartyIdentifier,
            userName: identity.userName,
            userHandle: identity.userHandle,
            clientDataHash: request.clientDataHash
        )
        show(AutoFillModel(mode: .passkeyRegistration(registration), serviceIdentifiers: [], api: api, handler: self))
    }

    /// Shows the one-time code list, with matches for the service first.
    override func prepareOneTimeCodeCredentialList(for serviceIdentifiers: [ASCredentialServiceIdentifier]) {
        show(AutoFillModel(mode: .oneTimeCodes, serviceIdentifiers: serviceIdentifiers, api: api, handler: self))
    }

    /// Requests user interaction, because the vault must be unlocked with
    /// Face ID or Touch ID before a credential can be provided.
    override func provideCredentialWithoutUserInteraction(for credentialRequest: any ASCredentialRequest) {
        extensionContext.cancelRequest(withError: Self.error(.userInteractionRequired))
    }

    /// Shows the interface for a selected keyboard suggestion, which unlocks
    /// the vault and fills that item, or signs in with that passkey, immediately.
    override func prepareInterfaceToProvideCredential(for credentialRequest: any ASCredentialRequest) {
        if let request = credentialRequest as? ASPasskeyCredentialRequest {
            guard let identity = request.credentialIdentity as? ASPasskeyCredentialIdentity,
                  let id = identity.recordIdentifier.flatMap(UUID.init(uuidString:)) else {
                extensionContext.cancelRequest(withError: Self.error(.credentialIdentityNotFound))
                return
            }
            let signIn = AutoFillModel.PasskeySignInRequest(
                relyingParty: identity.relyingPartyIdentifier,
                clientDataHash: request.clientDataHash,
                allowedCredentials: [identity.credentialID]
            )
            show(AutoFillModel(mode: .passwordsAndPasskeys(signIn), serviceIdentifiers: [], requestedItemID: id, api: api, handler: self))
            return
        }
        guard let identity = credentialRequest.credentialIdentity as? ASPasswordCredentialIdentity,
              let id = identity.recordIdentifier.flatMap(UUID.init(uuidString:)) else {
            extensionContext.cancelRequest(withError: Self.error(.credentialIdentityNotFound))
            return
        }
        show(AutoFillModel(mode: .passwords, serviceIdentifiers: [identity.serviceIdentifier], requestedItemID: id, api: api, handler: self))
    }
}

// MARK: - AutoFillHandler
extension CredentialProviderViewController: AutoFillHandler {
    /// Completes the request with a password credential.
    ///
    /// - Parameters:
    ///   - user: The username to fill.
    ///   - password: The password to fill.
    func fill(user: String, password: String) {
        extensionContext.completeRequest(withSelectedCredential: ASPasswordCredential(user: user, password: password), completionHandler: nil)
    }

    /// Completes the request with a one-time code.
    ///
    /// - Parameter code: The one-time code to fill.
    func fill(code: String) {
        extensionContext.completeOneTimeCodeRequest(using: ASOneTimeCodeCredential(code: code), completionHandler: nil)
    }

    /// Completes a passkey registration.
    ///
    /// - Parameter credential: The new passkey's credential and attestation object.
    func complete(_ credential: ASPasskeyRegistrationCredential) {
        extensionContext.completeRegistrationRequest(using: credential, completionHandler: nil)
    }

    /// Completes a passkey sign-in.
    ///
    /// - Parameter credential: The signed assertion.
    func complete(_ credential: ASPasskeyAssertionCredential) {
        extensionContext.completeAssertionRequest(using: credential, completionHandler: nil)
    }

    /// Cancels the request because the user dismissed the interface.
    func cancel() {
        extensionContext.cancelRequest(withError: Self.error(.userCanceled))
    }
}

private extension CredentialProviderViewController {
    /// Embeds the SwiftUI interface for the model, filling the view.
    ///
    /// - Parameter model: The model that drives the interface.
    func show(_ model: AutoFillModel) {
        let root = AutoFillView(model: model)
        #if os(macOS)
        let host = NSHostingController(rootView: root)
        #else
        let host = UIHostingController(rootView: root)
        #endif
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        #if os(iOS)
        host.didMove(toParent: self)
        #endif
    }

    /// Creates an AutoFill extension error.
    ///
    /// - Parameter code: The error code.
    /// - Returns: An error in the AutoFill extension error domain.
    static func error(_ code: ASExtensionError.Code) -> NSError {
        NSError(domain: ASExtensionErrorDomain, code: code.rawValue)
    }
}
