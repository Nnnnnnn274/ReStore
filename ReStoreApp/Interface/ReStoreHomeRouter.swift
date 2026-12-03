#if os(iOS)
@preconcurrency import UIKit
import CoreData
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class ReStoreHomeRouter: NSObject, ObservableObject, UIDocumentPickerDelegate {
    enum Tool: Int {
        case news, sources, catalog, apps, settings
    }

    private weak var tab: UITabBarController?
    private let toolControllers: [UIViewController]
    private var pendingRoute: (() -> Void)?
    private var progressObservation: NSKeyValueObservation?
    @Published private(set) var operation: String?
    @Published private(set) var progress: Double = 0

    init(tab: UITabBarController, toolControllers: [UIViewController]) {
        self.tab = tab
        self.toolControllers = toolControllers
        super.init()
        // The replacement shell owns these routes, even when a specialist screen
        // has already been loaded. Avoid two controllers responding to one link.
        if toolControllers.indices.contains(Tool.apps.rawValue),
           let apps = (toolControllers[Tool.apps.rawValue] as? UINavigationController)?.viewControllers.first {
            NotificationCenter.default.removeObserver(apps, name: AppDelegate.importAppDeepLinkNotification, object: nil)
        }
        if toolControllers.indices.contains(Tool.settings.rawValue),
           let settings = (toolControllers[Tool.settings.rawValue] as? UINavigationController)?.viewControllers.first {
            NotificationCenter.default.removeObserver(settings, name: ToastView.openErrorLogNotification, object: nil)
        }
    }

    var screens: [UIViewController] {
        let home = ReStoreAppsHome(router: self)
        let explore = ReStoreExploreHome(router: self)
        let settings = ReStoreSettingsHome(router: self)
        return [
            navigation(home, title: "Apps", icon: "square.stack.3d.up"),
            navigation(explore, title: "Explore", icon: "safari"),
            containerScreen,
            navigation(settings, title: "Settings", icon: "gearshape")
        ]
    }

    private func navigation<Content: View>(_ screen: Content, title: String, icon: String) -> UINavigationController {
        let host = UIHostingController(rootView: screen.environment(\.managedObjectContext, DatabaseManager.shared.viewContext))
        host.title = NSLocalizedString(title, comment: "ReStore destination")
        let nav = UINavigationController(rootViewController: host)
        nav.navigationBar.prefersLargeTitles = false
        nav.tabBarItem = UITabBarItem(title: host.title, image: UIImage(systemName: icon), tag: 0)
        return nav
    }

    private var containerScreen: UIViewController {
        let host = UIHostingController(rootView: ReStoreContainerScreen())
        host.tabBarItem = UITabBarItem(title: NSLocalizedString("ReContainer", comment: ""),
                                        image: UIImage(systemName: "square.grid.2x2"), tag: 2)
        return host
    }

    private var navigation: UINavigationController? {
        tab?.selectedViewController as? UINavigationController
    }

    private var presenter: UIViewController? {
        navigation?.visibleViewController ?? tab?.selectedViewController
    }

    func ready() {
        let route = pendingRoute
        pendingRoute = nil
        route?()
    }

    private func route(_ work: @escaping () -> Void) {
        guard let tab, tab.viewIfLoaded?.window != nil else {
            pendingRoute = work
            return
        }
        if let modal = tab.presentedViewController ?? presenter?.presentedViewController {
            modal.dismiss(animated: true, completion: work)
        } else {
            work()
        }
    }

    func selectImport(_ url: URL) {
        route { [weak self] in
            self?.tab?.selectedIndex = 0
            self?.navigation?.popToRootViewController(animated: false)
            self?.confirmImport(url)
        }
    }

    func selectSources(_ url: URL?) {
        route { [weak self] in
            self?.tab?.selectedIndex = 1
            if let url { self?.open(.sources, sourceURL: url) }
        }
    }

    func selectLog(_: Notification) {
        route { [weak self] in
            self?.tab?.selectedIndex = 3
            self?.open(.settings, completion: { root in
                guard root is SettingsViewController else { return }
                root.performSegue(withIdentifier: "showErrorLog", sender: nil)
            })
        }
    }

    func open(_ tool: Tool, sourceURL: URL? = nil, completion: ((UIViewController) -> Void)? = nil) {
        guard toolControllers.indices.contains(tool.rawValue),
              let controller = toolControllers[tool.rawValue] as? UINavigationController,
              let root = controller.viewControllers.first,
              controller.presentingViewController == nil,
              let presenter else { return }
        controller.popToRootViewController(animated: false)
        if let sourceURL, let sources = root as? SourcesViewController {
            sources.deepLinkSourceURL = sourceURL
        }
        let done = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(closeTool))
        let previous = root.navigationItem.rightBarButtonItems?.filter { $0.action != #selector(closeTool) } ?? []
        root.navigationItem.rightBarButtonItems = [done] + previous
        controller.modalPresentationStyle = .formSheet
        presenter.present(controller, animated: true) { completion?(root) }
    }

    @objc private func closeTool() {
        (tab?.presentedViewController ?? presenter?.presentedViewController)?.dismiss(animated: true)
    }

    func detail(_ app: StoreApp) {
        let host = UIHostingController(rootView: ReStoreCatalogDetail(app: app, router: self))
        host.title = NSLocalizedString("App Details", comment: "")
        navigation?.pushViewController(host, animated: true)
    }

    func detail(_ source: Source) {
        let host = UIHostingController(rootView: ReStoreSourceDetail(source: source, router: self))
        host.title = NSLocalizedString("Source", comment: "")
        navigation?.pushViewController(host, animated: true)
    }

    func fullDetail(_ app: StoreApp) {
        navigation?.pushViewController(AppViewController.makeAppViewController(app: app), animated: true)
    }

    func showSigning() {
        guard let navigation else { return }
        let host = UIHostingController(rootView: SigningView(presentingViewController: navigation))
        host.title = NSLocalizedString("Signing", comment: "")
        navigation.pushViewController(host, animated: true)
    }

    func showPairing() {
        let host = UIHostingController(rootView: PairingFileManagementView())
        host.title = NSLocalizedString("Device Pairing", comment: "")
        navigation?.pushViewController(host, animated: true)
    }

    func showAnisette() {
        let host = UIHostingController(rootView: AnisetteServersView(
            selected: UserDefaults.standard.menuAnisetteURL,
            onResetAdiPb: { [weak self] in
                guard let presenter = self?.presenter else { return }
                ToastView(text: "Cleared adi.pb!", detailText: "Sign in again before installing.").show(in: presenter)
            }
        ))
        host.title = NSLocalizedString("Anisette Servers", comment: "")
        navigation?.pushViewController(host, animated: true)
    }

    func importPackage() {
        guard operation == nil else { return }
        switch UserDefaults.standard.appImportSourceMode {
        case .files:
            choosePackage()
        case .prompt, .url:
            let host = UIHostingController(rootView: ReStoreImportScreen(
                router: self, urlOnly: UserDefaults.standard.appImportSourceMode == .url
            ))
            host.title = NSLocalizedString("Import App", comment: "")
            navigation?.pushViewController(host, animated: true)
        }
    }

    func choosePackage() {
        let types = UTType.types(tag: "ipa", tagClass: .filenameExtension, conformingTo: nil)
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        picker.delegate = self
        presenter?.present(picker, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        if let url = urls.first { confirmImport(url) }
    }

    func confirmImport(_ url: URL) {
        guard operation == nil, let presenter else { return }
        InstallAppDialog.present(ipaURL: url, from: presenter) { [weak self] in self?.install(url) }
    }

    private func install(_ url: URL) {
        guard operation == nil, let presenter else { return }
        operation = NSLocalizedString("Installing package…", comment: "")
        watch(AppManager.shared.install(.url(url), presentingViewController: presenter) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success: self?.finish()
                case .failure(let error): self?.finish(errors: [error])
                }
            }
        }.progress)
    }

    func update(_ app: InstalledApp) {
        guard operation == nil, let presenter else { return }
        operation = NSLocalizedString("Installing update…", comment: "")
        watch(AppManager.shared.update(app, presentingViewController: presenter) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success: self?.finish()
                case .failure(let error): self?.finish(errors: [error])
                }
            }
        })
    }

    func refresh(_ app: InstalledApp? = nil) {
        guard operation == nil, let presenter else { return }
        let context = DatabaseManager.shared.viewContext
        let apps = app.map { [$0] } ?? InstalledApp.fetchAppsForRefreshingAll(in: context)
        guard !apps.isEmpty else { return }
        operation = NSLocalizedString("Refreshing signatures…", comment: "")
        let group = RefreshGroup(dbContext: DatabaseManager.shared.persistentContainer.newBackgroundContext())
        group.completionHandler = { [weak self] results in
            let errors = results.values.compactMap { result -> Error? in
                if case .failure(let error) = result { return error }
                return nil
            }
            DispatchQueue.main.async { self?.finish(errors: errors) }
        }
        watch(AppManager.shared.refresh(apps, presentingViewController: presenter, group: group).progress)
    }

    private func watch(_ taskProgress: Progress) {
        progressObservation = taskProgress.observe(\.fractionCompleted, options: [.initial, .new]) { [weak self] task, _ in
            let value = task.fractionCompleted
            DispatchQueue.main.async {
                guard let self, self.operation != nil else { return }
                self.progress = value
            }
        }
    }

    private func finish(errors: [Error] = []) {
        progressObservation = nil
        operation = nil
        progress = 0
        if let error = errors.first, !(error is CancellationError), let presenter {
            ToastView(error: error, opensLog: true).show(in: presenter)
        }
    }
}

private struct ReStoreContainerScreen: View {
    var body: some View {
        NavigationView {
            LiveContainerView()
        }
        .navigationViewStyle(.stack)
    }
}
#endif
