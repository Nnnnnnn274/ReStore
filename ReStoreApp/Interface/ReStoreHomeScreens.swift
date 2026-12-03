#if os(iOS)
@preconcurrency import UIKit
import CoreData
import SwiftUI

@MainActor
private enum RestorePalette {
    static let ink = Color(uiColor: .label)
    static let canvas = Color(uiColor: .systemGroupedBackground)
    static let surface = Color(uiColor: .secondarySystemGroupedBackground)
    static let accent = Color(uiColor: ReStoreBrand.cobalt)
    static let action = Color(uiColor: ReStoreBrand.actionFill)
}

private struct RestorePage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                content
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(RestorePalette.canvas.ignoresSafeArea())
        .tint(RestorePalette.accent)
    }
}

private struct RestoreHero<Accessory: View>: View {
    let eyebrow: LocalizedStringKey
    let title: LocalizedStringKey
    let summary: LocalizedStringKey
    let symbol: String
    @ViewBuilder var accessory: Accessory

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: symbol).accessibilityHidden(true)
                Text(eyebrow).textCase(.uppercase)
            }
            .font(.caption.weight(.bold))
            .foregroundStyle(ReStoreBrand.mint)
            Text(title)
                .font(.largeTitle.weight(.heavy))
                .accessibilityAddTraits(.isHeader)
            Text(summary)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.86))
            accessory
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [ReStoreBrand.navy, ReStoreBrand.deepBlue],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
    }
}

private struct RestorePanel<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RestorePalette.surface, in: RoundedRectangle(cornerRadius: 18))
        }
    }
}

private struct RestoreIcon: View {
    let url: URL?
    let symbol: String

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11)
                .fill(Color(uiColor: ReStoreBrand.cobaltWash))
            if let url {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else { fallback }
                }
            } else { fallback }
        }
        .frame(width: 42, height: 42)
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .accessibilityHidden(true)
    }

    private var fallback: some View {
        Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(RestorePalette.accent)
    }
}

private struct RestoreRow: View {
    let title: String
    let subtitle: String?
    let icon: String
    var imageURL: URL? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        if let action {
            SwiftUI.Button(action: action) {
                content
            }
            .buttonStyle(.plain)
        } else {
            content
        }
    }

    private var content: some View {
        HStack(spacing: 12) {
            RestoreIcon(url: imageURL, symbol: icon)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline).foregroundStyle(RestorePalette.ink)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 4)
            if action != nil {
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 44)
        .padding(12)
        .contentShape(Rectangle())
    }
}

struct ReStoreAppsHome: View {
    @ObservedObject var router: ReStoreHomeRouter
    @SwiftUI.FetchRequest private var installed: FetchedResults<InstalledApp>
    @SwiftUI.FetchRequest private var updates: FetchedResults<InstalledApp>

    init(router: ReStoreHomeRouter) {
        self.router = router
        _installed = SwiftUI.FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \InstalledApp.expirationDate, ascending: true),
                                                    NSSortDescriptor(keyPath: \InstalledApp.name, ascending: true)])
        let request = InstalledApp.supportedUpdatesFetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \InstalledApp.name, ascending: true)]
        _updates = SwiftUI.FetchRequest(fetchRequest: request)
    }

    private var active: [InstalledApp] { installed.filter(\.isActive) }
    private var archived: [InstalledApp] { installed.filter { !$0.isActive } }

    var body: some View {
        RestorePage {
            RestoreHero(eyebrow: "ReStore / Workspace", title: "Your apps",
                        summary: "Import packages, renew signatures, and see what needs your attention.",
                        symbol: "square.stack.3d.up") {
                HStack {
                    SwiftUI.Button { router.importPackage() } label: {
                        Label("Import IPA", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(ReStoreBrand.mint)
                    .foregroundStyle(ReStoreBrand.navy)
                    .disabled(router.operation != nil)
                }
            }

            if let operation = router.operation {
                VStack(alignment: .leading, spacing: 8) {
                    if router.progress > 0 {
                        ProgressView(value: router.progress) { Text(operation) }
                    } else {
                        ProgressView(operation)
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RestorePalette.surface, in: RoundedRectangle(cornerRadius: 16))
            }

            if !updates.isEmpty {
                RestorePanel(title: "Updates") {
                    ForEach(updates, id: \.objectID) { app in
                        RestoreRow(title: app.name, subtitle: NSLocalizedString("Update available", comment: ""),
                                   icon: "arrow.down.circle", imageURL: app.storeApp?.iconURL) {
                            if let store = app.storeApp { router.detail(store) }
                        }
                        .disabled(router.operation != nil)
                    }
                }
            }

            RestorePanel(title: "Signatures") {
                if active.isEmpty {
                    RestoreRow(title: NSLocalizedString("No active apps", comment: ""),
                               subtitle: NSLocalizedString("Import an IPA or find an app in Explore.", comment: ""),
                               icon: "tray")
                } else {
                    SwiftUI.Button { router.refresh() } label: {
                        Label("Refresh All Apps", systemImage: "arrow.clockwise")
                            .font(.headline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                    .disabled(router.operation != nil)
                    Divider().padding(.leading, 14)
                    ForEach(active, id: \.objectID) { app in
                        signatureRow(app)
                        if app.objectID != active.last?.objectID { Divider().padding(.leading, 66) }
                    }
                }
            }

            if !archived.isEmpty {
                RestorePanel(title: "Inactive") {
                    ForEach(archived, id: \.objectID) { app in
                        RestoreRow(title: app.name, subtitle: app.version, icon: "archivebox",
                                   imageURL: app.storeApp?.iconURL) { router.open(.apps) }
                    }
                }
            }

            RestorePanel(title: "Tools") {
                RestoreRow(title: NSLocalizedString("Manage Apps", comment: ""),
                           subtitle: NSLocalizedString("Backups, activation, App IDs, and more.", comment: ""),
                           icon: "slider.horizontal.3") { router.open(.apps) }
            }
        }
        .accessibilityIdentifier("restore.workspace.apps")
    }

    private func signatureRow(_ app: InstalledApp) -> some View {
        let expiry = app.expirationDate
        let date = expiry.formatted(date: .abbreviated, time: .omitted)
        let expired = expiry <= Date()
        return HStack(spacing: 0) {
            RestoreRow(title: app.name,
                       subtitle: String(format: NSLocalizedString(expired ? "Expired on %@" : "Expires %@", comment: ""), date),
                       icon: expired ? "exclamationmark.circle" : "app", imageURL: app.storeApp?.iconURL)
            SwiftUI.Button { router.refresh(app) } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.headline)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.borderless)
            .padding(.trailing, 6)
            .accessibilityLabel(Text("Refresh \(app.name)"))
            .disabled(router.operation != nil)
        }
    }
}

struct ReStoreExploreHome: View {
    @ObservedObject var router: ReStoreHomeRouter
    @Environment(\.openURL) private var openURL
    @SwiftUI.FetchRequest private var catalog: FetchedResults<StoreApp>
    @SwiftUI.FetchRequest private var updates: FetchedResults<NewsItem>
    @SwiftUI.FetchRequest(sortDescriptors: [NSSortDescriptor(keyPath: \Source.name, ascending: true)])
    private var sources: FetchedResults<Source>
    @State private var query = ""
    @State private var section = Section.apps
    @State private var refreshError: String?
    @State private var visibleCount = 40

    private enum Section: String, CaseIterable {
        case apps = "Apps", sources = "Sources", news = "News"
    }

    init(router: ReStoreHomeRouter) {
        self.router = router
        let request = StoreApp.fetchRequest() as NSFetchRequest<StoreApp>
        request.predicate = StoreApp.visibleAppsPredicate
        request.sortDescriptors = [NSSortDescriptor(keyPath: \StoreApp.name, ascending: true)]
        _catalog = SwiftUI.FetchRequest(fetchRequest: request)
        _updates = SwiftUI.FetchRequest(fetchRequest: NewsItem.sortedFetchRequest(for: nil))
    }

    private var matchingApps: [StoreApp] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return Array(catalog) }
        return catalog.filter { app in
            [app.name, app.developerName, app.subtitle ?? "", app.bundleIdentifier]
                .contains(where: { $0.localizedCaseInsensitiveContains(trimmed) })
        }
    }

    var body: some View {
        RestorePage {
            RestoreHero(eyebrow: "ReStore / Catalog", title: "Find something new",
                        summary: "Browse the apps and posts from the sources you follow.",
                        symbol: "safari") { EmptyView() }
            Picker("Explore", selection: $section) {
                ForEach(Section.allCases, id: \.self) { item in
                    Text(LocalizedStringKey(item.rawValue)).tag(item)
                }
            }
            .pickerStyle(.segmented)
            switch section {
            case .apps: appsSection
            case .sources: sourcesSection
            case .news: newsSection
            }
        }
        .refreshable {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                AppManager.shared.updateAllSources { result in
                    DispatchQueue.main.async {
                        if case .failure(let error) = result { refreshError = error.localizedDescription }
                        continuation.resume()
                    }
                }
            }
        }
        .alert("Couldn’t update sources", isPresented: Binding(
            get: { refreshError != nil },
            set: { if !$0 { refreshError = nil } }
        )) {
            SwiftUI.Button("OK", role: .cancel) { refreshError = nil }
        } message: { Text(refreshError ?? "") }
        .accessibilityIdentifier("restore.workspace.explore")
    }

    private var appsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField("Search apps and developers", text: $query)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            .padding(14)
            .background(RestorePalette.surface, in: RoundedRectangle(cornerRadius: 14))
            RestorePanel(title: "Catalog") {
                if matchingApps.isEmpty {
                    RestoreRow(title: NSLocalizedString("No apps found", comment: ""),
                               subtitle: NSLocalizedString("Try another search or check your sources.", comment: ""),
                               icon: "magnifyingglass")
                }
                ForEach(matchingApps.prefix(visibleCount), id: \.objectID) { app in
                    RestoreRow(title: app.name, subtitle: app.subtitle ?? app.developerName,
                               icon: "app", imageURL: app.iconURL) { router.detail(app) }
                }
                if matchingApps.count > visibleCount {
                    SwiftUI.Button("Show More") { visibleCount += 40 }.padding(14)
                }
            }
            RestorePanel(title: "More ways to browse") {
                RestoreRow(title: NSLocalizedString("Featured Apps & Categories", comment: ""), subtitle: nil,
                           icon: "square.grid.2x2") { router.open(.catalog) }
            }
        }
        .onChange(of: query) { _ in visibleCount = 40 }
    }

    private var sourcesSection: some View {
        RestorePanel(title: "Your sources") {
            ForEach(sources, id: \.objectID) { source in
                RestoreRow(title: source.name, subtitle: source.subtitle ?? source.sourceURL.host,
                           icon: "link", imageURL: source.effectiveIconURL) { router.detail(source) }
            }
            RestoreRow(title: NSLocalizedString("Manage Sources", comment: ""),
                       subtitle: NSLocalizedString("Add a source, review errors, or remove a source.", comment: ""),
                       icon: "plus.circle") { router.open(.sources) }
        }
    }

    private var newsSection: some View {
        RestorePanel(title: "Latest posts") {
            if updates.isEmpty {
                RestoreRow(title: NSLocalizedString("No news yet", comment: ""), subtitle: nil, icon: "newspaper")
            }
            ForEach(updates.prefix(25), id: \.objectID) { post in
                let route: (() -> Void)? = {
                    if let url = post.externalURL { return { _ = openURL(url) } }
                    if let app = post.storeApp { return { router.detail(app) } }
                    return nil
                }()
                RestoreRow(title: post.title, subtitle: post.caption,
                           icon: "newspaper", imageURL: post.imageURL, action: route)
            }
            RestoreRow(title: NSLocalizedString("Full News Feed", comment: ""), subtitle: nil,
                       icon: "text.below.photo") { router.open(.news) }
        }
    }
}

struct ReStoreCatalogDetail: View {
    @ObservedObject var app: StoreApp
    @ObservedObject var router: ReStoreHomeRouter

    var body: some View {
        RestorePage {
            HStack(alignment: .top, spacing: 12) {
                RestoreIcon(url: app.iconURL, symbol: "app")
                VStack(alignment: .leading, spacing: 6) {
                    Text(app.name).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Text(app.developerName).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if let installed = app.installedApp, installed.hasUpdate {
                SwiftUI.Button { router.update(installed) } label: {
                    Label("Update App", systemImage: "arrow.down.circle")
                }
                .buttonStyle(.borderedProminent)
                .disabled(router.operation != nil)
            }
            if let operation = router.operation { ProgressView(operation) }
            RestoreRow(title: NSLocalizedString("Install Options & Permissions", comment: ""),
                       subtitle: NSLocalizedString("Versions, permissions, screenshots, and installation.", comment: ""),
                       icon: "checkmark.shield") { router.fullDetail(app) }
                .background(RestorePalette.surface, in: RoundedRectangle(cornerRadius: 16))
            RestorePanel(title: "About") {
                Text(app.localizedDescription)
                    .textSelection(.enabled)
                    .padding(14)
            }
        }
    }
}

struct ReStoreSourceDetail: View {
    @ObservedObject var source: Source
    @ObservedObject var router: ReStoreHomeRouter

    var body: some View {
        RestorePage {
            RestoreRow(title: source.name, subtitle: source.subtitle ?? source.sourceURL.host,
                       icon: "link", imageURL: source.effectiveIconURL)
                .background(RestorePalette.surface, in: RoundedRectangle(cornerRadius: 16))
            if let message = source.localizedDescription, !message.isEmpty {
                Text(message).foregroundStyle(.secondary).textSelection(.enabled)
            }
            if let error = source.error {
                Label(error.localizedDescription, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
            }
            RestorePanel(title: "Apps from this source") {
                ForEach(source.apps.filter { StoreApp.visibleAppsPredicate.evaluate(with: $0) }, id: \.objectID) { app in
                    RestoreRow(title: app.name, subtitle: app.subtitle ?? app.developerName,
                               icon: "app", imageURL: app.iconURL) { router.detail(app) }
                }
            }
        }
    }
}

struct ReStoreSettingsHome: View {
    @ObservedObject var router: ReStoreHomeRouter
    @AppStorage("restore.settings.home.showBuild") private var showBuild = false

    var body: some View {
        RestorePage {
            RestoreHero(eyebrow: "ReStore / Control Center", title: "Make it yours",
                        summary: "Set up device connections, signing, and the way ReStore works.",
                        symbol: "gearshape") { EmptyView() }
            RestorePanel(title: "Setup & signing") {
                RestoreRow(title: NSLocalizedString("Device Pairing", comment: ""),
                           subtitle: NSLocalizedString("Manage the pairing file on this device.", comment: ""),
                           icon: "iphone.and.arrow.forward") { router.showPairing() }
                Divider().padding(.leading, 66)
                RestoreRow(title: NSLocalizedString("Anisette Servers", comment: ""),
                           subtitle: NSLocalizedString("Choose a provider for Apple account authentication.", comment: ""),
                           icon: "server.rack") { router.showAnisette() }
                Divider().padding(.leading, 66)
                RestoreRow(title: NSLocalizedString("Signing Workspace", comment: ""),
                           subtitle: NSLocalizedString("Manage signing profiles and signed packages.", comment: ""),
                           icon: "signature") { router.showSigning() }
            }
            RestorePanel(title: "Preferences") {
                RestoreRow(title: NSLocalizedString("Account & Advanced Settings", comment: ""),
                           subtitle: NSLocalizedString("Apple account, background refresh, appearance, and diagnostics.", comment: ""),
                           icon: "person.crop.circle") { router.open(.settings) }
            }
            RestorePanel(title: "About ReStore") {
                DisclosureGroup(isExpanded: $showBuild) {
                    Text(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "")
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                } label: {
                    Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")")
                }
                .padding(14)
            }
        }
        .accessibilityIdentifier("restore.workspace.settings")
    }
}
struct ReStoreImportScreen: View {
    @ObservedObject var router: ReStoreHomeRouter
    let urlOnly: Bool
    @State private var address = ""

    private var packageURL: URL? {
        let value = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: value), let host = url.host, !host.isEmpty,
              let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else {
            return nil
        }
        return url
    }

    var body: some View {
        RestorePage {
            RestoreHero(eyebrow: "ReStore / Installer", title: "Bring an app in",
                        summary: "Choose an IPA or paste a direct link to one. You’ll confirm before ReStore installs it.",
                        symbol: "square.and.arrow.down") { EmptyView() }

            if !urlOnly {
                RestorePanel(title: "On this device") {
                    RestoreRow(title: NSLocalizedString("Choose from Files", comment: ""),
                               subtitle: NSLocalizedString("Select an IPA from your device or iCloud Drive.", comment: ""),
                               icon: "folder") { router.choosePackage() }
                }
                .disabled(router.operation != nil)
            }

            RestorePanel(title: "From a link") {
                TextField("https://example.com/app.ipa", text: $address)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityLabel("IPA download URL")
                    .padding(14)
                Divider().padding(.horizontal, 14)
                SwiftUI.Button {
                    if let packageURL { router.confirmImport(packageURL) }
                } label: {
                    Label("Review Install", systemImage: "arrow.right.circle")
                        .padding(14)
                }
                .disabled(packageURL == nil || router.operation != nil)
            }
            if let operation = router.operation {
                ProgressView(value: router.progress) { Text(operation) }
                    .padding(14)
            }
        }
        .accessibilityIdentifier("restore.workspace.import")
    }
}
#endif
