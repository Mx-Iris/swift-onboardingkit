import AppKit
import Testing
import OnBoardingKit

/// A container sized to its content, so that nothing on the page scrolls. Windows and sheets are made but never put
/// on screen; `viewWillDraw()` stands in for the template's first draw where a test lays the page out itself.
@MainActor
@Suite("Template container fitting")
struct TemplateContainerFittingTests {
    private static let sheetWidth: CGFloat = 482

    /// Six rows of two or three lines: taller than the framework's sheet, as RuntimeViewer's "What's New" is.
    private static func makeLongPage() -> OBTemplatePage {
        let features = (1...6).map { index in
            OBTemplatePartBulletList.Item(
                "Feature \(index)",
                description: "Search the interfaces of every indexed image, find types with their hierarchy, and find members.",
                systemImage: "magnifyingglass"
            )
        }
        return OBTemplatePage(title: "What's New in Atlas", features: features)
    }

    private static func makeShortPage() -> OBTemplatePage {
        OBTemplatePage(title: "What's New in Atlas") {
            OBTemplatePartBulletList.Item("Offline Maps", description: "Use a region without a connection.", systemImage: "arrow.down.circle")
        }
    }

    private static func assemble(_ page: OBTemplatePage) -> OBTemplateContainerViewController {
        OBTemplateContainerViewController(page: page, primaryButton: .init("Continue") { _ in })
    }

    /// A window as an app shows a page in a window of its own: a title bar with nothing in it, over the content.
    private static func makeWindow(for controller: OBTemplateContainerViewController) -> NSWindow {
        let window = NSWindow(contentViewController: controller)
        window.styleMask = [.titled, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        return window
    }

    private static func makeParentWindow() -> (NSWindow, NSViewController) {
        let parentWindowSize = NSSize(width: 1000, height: 650)
        let parentWindow = NSWindow(
            contentRect: NSRect(origin: .zero, size: parentWindowSize),
            styleMask: [.titled],
            backing: .buffered,
            defer: true
        )
        parentWindow.isReleasedWhenClosed = false
        let parentViewController = NSViewController()
        parentViewController.view = NSView(frame: NSRect(origin: .zero, size: parentWindowSize))
        parentWindow.contentViewController = parentViewController
        return (parentWindow, parentViewController)
    }

    /// The template's scroll view once the page is drawn: how much of its content shows, and how tall the content is.
    private static func scrollMetrics(of controller: OBTemplateContainerViewController) throws -> (visibleHeight: CGFloat, contentHeight: CGFloat, showsScroller: Bool) {
        let templateView = try #require(controller.templateView)
        let window = try #require(controller.view.window)
        templateView.viewWillDraw()
        window.layoutIfNeeded()
        let scrollView = try #require(templateView.subviews.lazy.compactMap { $0 as? NSScrollView }.first)
        let documentView = try #require(scrollView.documentView)
        let insets = scrollView.contentView.contentInsets
        let visibleHeight = scrollView.contentView.bounds.height - insets.top - insets.bottom
        let showsScroller = scrollView.hasVerticalScroller && scrollView.verticalScroller?.isHidden == false
        return (visibleHeight, documentView.frame.height, showsScroller)
    }

    @Test("At the framework's sheet size a long page scrolls")
    func longPageScrollsAtSheetSize() throws {
        let controller = Self.assemble(Self.makeLongPage())
        let window = Self.makeWindow(for: controller)
        defer { window.close() }

        window.layoutIfNeeded()

        let metrics = try Self.scrollMetrics(of: controller)
        #expect(metrics.contentHeight > metrics.visibleHeight)
    }

    @Test("A page fitted in its window shows all of its content, with no scroller")
    func pageFittedInWindowShowsAllContent() throws {
        let controller = Self.assemble(Self.makeLongPage())
        let window = Self.makeWindow(for: controller)
        defer { window.close() }

        let fittedSize = controller.sizeToFitContent()
        window.layoutIfNeeded()

        let metrics = try Self.scrollMetrics(of: controller)
        #expect(fittedSize.width == Self.sheetWidth)
        #expect(fittedSize.height > OBTemplateContainerViewController.sheetSize().height)
        #expect(window.contentRect(forFrameRect: window.frame).size == fittedSize)
        #expect(metrics.visibleHeight >= metrics.contentHeight)
        #expect(!metrics.showsScroller)
    }

    /// Built in no window at all, the template laid its content out about 280 points wide and kept that width in the
    /// sheet, 279 × 1407 points.
    @Test("A page fitted before it is presented as a sheet shows all of its content at the page's width")
    func pageFittedBeforeSheetShowsAllContent() throws {
        let (parentWindow, parentViewController) = Self.makeParentWindow()
        defer { parentWindow.close() }
        let controller = Self.assemble(Self.makeLongPage())

        let fittedSize = controller.sizeToFitContent()
        #expect(controller.view.window == nil)
        parentViewController.presentAsSheet(controller)
        defer { parentViewController.dismiss(controller) }
        let sheetWindow = try #require(controller.view.window)
        sheetWindow.layoutIfNeeded()

        let metrics = try Self.scrollMetrics(of: controller)
        #expect(fittedSize.width == Self.sheetWidth)
        #expect(sheetWindow.contentRect(forFrameRect: sheetWindow.frame).size == fittedSize)
        #expect(metrics.visibleHeight >= metrics.contentHeight)
        #expect(!metrics.showsScroller)
    }

    @Test("A short page shrinks to its content")
    func shortPageShrinks() throws {
        let controller = Self.assemble(Self.makeShortPage())
        let window = Self.makeWindow(for: controller)
        defer { window.close() }

        let fittedSize = controller.sizeToFitContent()
        window.layoutIfNeeded()

        let metrics = try Self.scrollMetrics(of: controller)
        #expect(fittedSize.height < OBTemplateContainerViewController.sheetSize().height)
        #expect(metrics.visibleHeight >= metrics.contentHeight)
    }

    @Test("A page taller than the maximum height stops at it, and scrolls")
    func pageStopsAtMaximumHeight() throws {
        let controller = Self.assemble(Self.makeLongPage())
        let window = Self.makeWindow(for: controller)
        defer { window.close() }
        let maximumHeight: CGFloat = 500

        let fittedSize = controller.sizeToFitContent(maximumHeight: maximumHeight)
        window.layoutIfNeeded()

        let metrics = try Self.scrollMetrics(of: controller)
        #expect(fittedSize == NSSize(width: Self.sheetWidth, height: maximumHeight))
        #expect(metrics.contentHeight > metrics.visibleHeight)
    }
}
