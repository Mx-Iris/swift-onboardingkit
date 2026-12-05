import AppKit
import COnBoardingKit

extension OBTemplateContainerViewController {
    /// Makes the page as tall as its content, so that nothing on it scrolls: sets `preferredContentSize` to the
    /// height the template's content needs at the page's width, and keeps the width. A window made from the controller,
    /// or the sheet it is presented as, follows.
    ///
    /// The template lays its content out in a scroll view that fills the page, above the button tray, and the
    /// framework's own sheet size (``sheetSize(forParentWindowSize:)``) leaves a page with more than about four rows
    /// scrolling. This measures that content and adds what covers its edges where the page shows:
    ///
    /// - In a window, the window's title bar as well as the button tray. Call it once the window has its final style
    ///   (a full-size content view puts the content under the title bar), and before the window is on screen.
    /// - Outside any window, the button tray only, as a sheet has it. Call it before presenting the page as a sheet.
    ///
    /// ```swift
    /// let controller = OBTemplateContainerViewController(page: page, primaryButton: .init("Continue") { $0.dismiss(nil) })
    /// controller.sizeToFitContent(maximumHeight: window.screen?.visibleFrame.height ?? .greatestFiniteMagnitude)
    /// window.contentViewController?.presentAsSheet(controller)
    /// ```
    ///
    /// The template builds its subviews the first time it is about to draw; this builds them now if it has not drawn
    /// yet, and its first draw keeps them. Outside a window it lends the page a borderless window that is never on
    /// screen while it does: a template that builds its subviews in no window at all lays them out about 280 points
    /// wide and keeps that width once it is in a sheet.
    ///
    /// - Parameter maximumHeight: The tallest the page may be, such as the height of the screen it shows on. A page
    ///   whose content needs more stops at this height, and its content scrolls.
    /// - Returns: The new `preferredContentSize`. Unchanged when the controller has no template view.
    @discardableResult
    public func sizeToFitContent(maximumHeight: CGFloat = .greatestFiniteMagnitude) -> NSSize {
        guard let templateView else { return preferredContentSize }

        let window: NSWindow
        let measuringWindow: NSWindow?
        if let existingWindow = view.window {
            window = existingWindow
            measuringWindow = nil
        } else {
            // A sheet's content has nothing over its top edge, and neither has a borderless window's.
            let borderlessWindow = NSWindow(
                contentRect: NSRect(origin: .zero, size: preferredContentSize),
                styleMask: [.borderless],
                backing: .buffered,
                defer: true
            )
            borderlessWindow.isReleasedWhenClosed = false
            borderlessWindow.contentViewController = self
            window = borderlessWindow
            measuringWindow = borderlessWindow
        }
        defer { measuringWindow?.contentViewController = nil }

        window.layoutIfNeeded()
        if templateView.subviews.isEmpty {
            templateView.viewWillDraw()
            window.layoutIfNeeded()
        }

        guard let scrollView = templateView.subviews.lazy.compactMap({ $0 as? NSScrollView }).first,
              let documentView = scrollView.documentView
        else { return preferredContentSize }
        // The clip view's insets are what covers the content: the title bar at the top (in a window with a full-size
        // content view), the button tray at the bottom. The document keeps its own height in a taller scroll view.
        let insets = scrollView.contentView.contentInsets
        let contentHeight = (documentView.frame.height + insets.top + insets.bottom).rounded(.up)
        preferredContentSize = NSSize(width: preferredContentSize.width, height: min(contentHeight, maximumHeight))
        return preferredContentSize
    }
}
