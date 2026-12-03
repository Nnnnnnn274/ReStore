//
//  TabBarController.swift
//  AltStore
//
//  Created by Riley Testut on 9/19/19.
//  Copyright © 2019 Riley Testut. All rights reserved.
//

@preconcurrency import UIKit

extension TabBarController
{
    private enum Tab: Int, CaseIterable
    {
        case news
        case sources
        case browse
        case myApps
        case settings
    }
}

final class TabBarController: UITabBarController
{
    private var initialSegue: (identifier: String, sender: Any?)?
    
    private var _viewDidAppear = false
    
    private var sourcesViewController: SourcesViewController?
    #if os(iOS)
    private var homeRouter: ReStoreHomeRouter?
    private var queuedHomeRoute: ((ReStoreHomeRouter) -> Void)?
    #endif
    
    required init?(coder aDecoder: NSCoder)
    {
        super.init(coder: aDecoder)
        
        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.importApp(_:)), name: AppDelegate.importAppDeepLinkNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.presentSources(_:)), name: AppDelegate.addSourceDeepLinkNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(TabBarController.openErrorLog(_:)), name: ToastView.openErrorLogNotification, object: nil)
    }
    
    override func viewDidLoad() 
    {
        super.viewDidLoad()
        debugLog("[TabBarController] viewDidLoad()")
        
        let controllers = self.viewControllers ?? []
        if controllers.indices.contains(Tab.browse.rawValue) {
            controllers[Tab.browse.rawValue].tabBarItem.image = UIImage(systemName: "bag")
        }
        if controllers.indices.contains(Tab.sources.rawValue) {
            let navigation = controllers[Tab.sources.rawValue] as? UINavigationController
            self.sourcesViewController = navigation?.viewControllers.first as? SourcesViewController
        }
        #if os(iOS)
        let router = ReStoreHomeRouter(tab: self, toolControllers: controllers)
        homeRouter = router
        setViewControllers(router.screens, animated: false)
        view.tintColor = ReStoreBrand.cobalt
        selectedIndex = UserDefaults.standard.integer(forKey: "restore.selectedSection") == 1 ? 2 : 0
        delegate = self
        #endif
    }
    
    override func viewDidAppear(_ animated: Bool)
    {
        super.viewDidAppear(animated)
        debugLog("[TabBarController] viewDidAppear() — TabBarController is now visible")
        
        _viewDidAppear = true
        #if os(iOS)
        if let router = homeRouter, let queuedHomeRoute {
            self.queuedHomeRoute = nil
            queuedHomeRoute(router)
        }
        homeRouter?.ready()
        #endif

        if let (identifier, sender) = self.initialSegue
        {
            self.initialSegue = nil
            self.performSegue(withIdentifier: identifier, sender: sender)
        }
    }

    override func performSegue(withIdentifier identifier: String, sender: Any?)
    {
        guard _viewDidAppear else {
            self.initialSegue = (identifier, sender)
            return
        }
        
        super.performSegue(withIdentifier: identifier, sender: sender)
    }
}

extension TabBarController
{
    @objc func presentSources(_ sender: Any)
    {
        #if os(iOS)
        let url = (sender as? Notification)?.userInfo?[AppDelegate.addSourceDeepLinkURLKey] as? URL
        routeHome { $0.selectSources(url) }
        #else
        loadViewIfNeeded()
        if let presentedViewController = self.presentedViewController {
            presentedViewController.dismiss(animated: true) { self.presentSources(sender) }
            return
        }
        if let notification = sender as? Notification,
           let sourceURL = notification.userInfo?[AppDelegate.addSourceDeepLinkURLKey] as? URL {
            self.sourcesViewController?.deepLinkSourceURL = sourceURL
        }
        self.selectedIndex = Tab.sources.rawValue
        #endif
    }
}

private extension TabBarController
{
    @objc func importApp(_ notification: Notification)
    {
        #if os(iOS)
        if let url = notification.userInfo?[AppDelegate.importAppDeepLinkURLKey] as? URL {
            routeHome { $0.selectImport(url) }
        }
        #else
        loadViewIfNeeded()
        self.selectedIndex = Tab.myApps.rawValue
        #endif
    }

    @objc func openErrorLog(_ notification: Notification)
    {
        #if os(iOS)
        routeHome { $0.selectLog(notification) }
        #else
        loadViewIfNeeded()
        self.selectedIndex = Tab.settings.rawValue
        #endif
    }
}


#if os(iOS)
extension TabBarController: UITabBarControllerDelegate {
    private func routeHome(_ action: @escaping (ReStoreHomeRouter) -> Void) {
        if _viewDidAppear, let homeRouter {
            action(homeRouter)
        } else {
            queuedHomeRoute = action
        }
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
        UserDefaults.standard.set(tabBarController.selectedIndex == 2 ? 1 : 0, forKey: "restore.selectedSection")
    }
}
#endif
