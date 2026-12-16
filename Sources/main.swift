import AppKit
import Foundation
import PDFKit

let tools = Bundle.main.resourceURL!.appendingPathComponent("bin")
func run(_ tool: String, _ arguments: [String]) throws -> (Int32, Data, Data) {
    let task = Process()
    task.executableURL = tools.appendingPathComponent(tool)
    task.arguments = arguments
    let out = Pipe(), err = Pipe()
    task.standardOutput = out
    task.standardError = err
    try task.run()
    let output = out.fileHandleForReading.readDataToEndOfFile()
    let errors = err.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    return (task.terminationStatus, output, errors)
}
func pageCount(_ url: URL) throws -> Int {
    let (status, data, error) = try run("djvused", [url.path, "-e", "n"])
    guard status == 0, let count = Int((String(data: data, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)), count > 0 else {
        throw NSError(domain: "DjVu", code: 1, userInfo: [NSLocalizedDescriptionKey: String(data: error, encoding: .utf8) ?? "Impossibile leggere il documento."])
    }
    return count
}
func render(_ url: URL, page: Int, thumbnail: Bool = false) throws -> NSImage {
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".ppm")
    defer { try? FileManager.default.removeItem(at: temp) }
    let (status, _, error) = try run("ddjvu", ["-format=ppm", thumbnail ? "-size=220x300" : "-size=1800x2400", "-page=\(page)", url.path, temp.path])
    guard status == 0 else { throw NSError(domain: "DjVu", code: 2, userInfo: [NSLocalizedDescriptionKey: String(data: error, encoding: .utf8) ?? "Impossibile visualizzare la pagina."]) }
    let data = try Data(contentsOf: temp)
    // DjVuLibre emits a binary P6 PPM header followed by RGB pixels.
    var i = 0
    func token() -> String {
        while i < data.count && (data[i] == 10 || data[i] == 13 || data[i] == 32 || data[i] == 9) { i += 1 }
        let start = i
        while i < data.count && data[i] != 10 && data[i] != 13 && data[i] != 32 && data[i] != 9 { i += 1 }
        return String(data: data[start..<i], encoding: .ascii) ?? ""
    }
    guard token() == "P6", let width = Int(token()), let height = Int(token()), token() == "255", i < data.count else { throw NSError(domain: "DjVu", code: 3, userInfo: [NSLocalizedDescriptionKey: "Formato pagina non riconosciuto."]) }
    if data[i] == 13 && i + 1 < data.count && data[i+1] == 10 { i += 2 } else { i += 1 }
    guard width > 0, height > 0, width <= 20000, height <= 20000, data.count - i >= width * height * 3,
          let provider = CGDataProvider(data: data.subdata(in: i..<(i + width * height * 3)) as CFData),
          let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 24, bytesPerRow: width * 3, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { throw NSError(domain: "DjVu", code: 4, userInfo: [NSLocalizedDescriptionKey: "Pagina non valida."]) }
    return NSImage(cgImage: image, size: NSSize(width: width, height: height))
}

let translations: [String: [String]] = [
 "exportPDF": ["Esporta in PDF…", "Export as PDF…", "Exporter en PDF…", "Exportar a PDF…"],
 "exporting": ["Esportazione PDF", "Exporting PDF", "Exportation PDF", "Exportando PDF"],
 "exportDone": ["PDF esportato", "PDF exported", "PDF exporté", "PDF exportado"],
 "exportError": ["Impossibile esportare il PDF", "Could not export PDF", "Impossible d’exporter le PDF", "No se pudo exportar el PDF"],
 "open": ["Apri…", "Open…", "Ouvrir…", "Abrir…"], "page": ["Pagina", "Page", "Page", "Página"],
 "fit": ["Adatta", "Fit", "Adapter", "Ajustar"], "settings": ["Impostazioni", "Settings", "Réglages", "Ajustes"],
 "language": ["Lingua", "Language", "Langue", "Idioma"], "file": ["File", "File", "Fichier", "Archivo"],
 "navigation": ["Navigazione", "Navigation", "Navigation", "Navegación"], "previous": ["Pagina precedente", "Previous page", "Page précédente", "Página anterior"],
 "next": ["Pagina successiva", "Next page", "Page suivante", "Página siguiente"], "quit": ["Esci da Lettore DjVu", "Quit DjVu Reader", "Quitter le lecteur DjVu", "Salir del lector DjVu"],
 "showThumbnails": ["Mostra miniature", "Show thumbnails", "Afficher les vignettes", "Mostrar miniaturas"],
 "hideThumbnails": ["Nascondi miniature", "Hide thumbnails", "Masquer les vignettes", "Ocultar miniaturas"],
 "hide": ["Nascondi Lettore DjVu", "Hide DjVu Reader", "Masquer le lecteur DjVu", "Ocultar lector DjVu"],
 "search": ["Cerca…", "Find…", "Rechercher…", "Buscar…"], "searchNext": ["Risultato successivo", "Find next", "Résultat suivant", "Buscar siguiente"],
 "prompt": ["Parola o frase da cercare", "Word or phrase to find", "Mot ou phrase à rechercher", "Palabra o frase que buscar"],
 "cancel": ["Annulla", "Cancel", "Annuler", "Cancelar"], "searching": ["Ricerca in corso…", "Searching…", "Recherche en cours…", "Buscando…"],
 "noResults": ["Nessun risultato. Il documento potrebbe non contenere testo ricercabile.", "No results. The document may not contain searchable text.", "Aucun résultat. Le document ne contient peut-être pas de texte interrogeable.", "Sin resultados. Es posible que el documento no contenga texto donde buscar."],
 "noText": ["Il documento non contiene testo ricercabile.", "The document contains no searchable text.", "Le document ne contient pas de texte interrogeable.", "El documento no contiene texto donde buscar."],
 "loading": ["Caricamento…", "Loading…", "Chargement…", "Cargando…"], "unavailable": ["Pagina non disponibile", "Page unavailable", "Page indisponible", "Página no disponible"],
 "opening": ["Apertura del documento…", "Opening document…", "Ouverture du document…", "Abriendo documento…"], "openError": ["Apertura non riuscita", "Could not open document", "Échec de l’ouverture", "No se pudo abrir el documento"],
 "welcome": ["Apri un documento DjVu per iniziare", "Open a DjVu document to begin", "Ouvrez un document DjVu pour commencer", "Abre un documento DjVu para comenzar"],
 "of": ["di", "of", "sur", "de"]
]
func tr(_ key: String) -> String { let index = UserDefaults.standard.integer(forKey: "language"); return translations[key]?[max(0, min(3, index))] ?? key }

// Read the actual dimensions so portrait, landscape, and mixed-size documents
// retain their proportions before their images have been decoded.
func pageSizes(_ url: URL, count: Int) throws -> [NSSize] {
    let script = (1...count).map { "select \($0); size" }.joined(separator: "; ")
    let (result, output, error) = try run("djvused", [url.path, "-e", script])
    guard result == 0 else { throw NSError(domain: "DjVu", code: 5, userInfo: [NSLocalizedDescriptionKey: String(data: error, encoding: .utf8) ?? "Impossibile leggere le dimensioni delle pagine."]) }
    let lines = (String(data: output, encoding: .utf8) ?? "").split(separator: "\n")
    let sizes: [NSSize] = lines.compactMap { line in
        let parts = line.split(separator: " ")
        guard parts.count == 2, let w = Double(parts[0].dropFirst("width=".count)), let h = Double(parts[1].dropFirst("height=".count)), w > 0, h > 0 else { return nil }
        return NSSize(width: w, height: h)
    }
    guard sizes.count == count else { throw NSError(domain: "DjVu", code: 6, userInfo: [NSLocalizedDescriptionKey: "Impossibile leggere tutte le pagine del documento."]) }
    return sizes
}

// A single lightweight canvas represents every page; only visible images are
// decoded and retained in bounded caches, even for very long books.
final class PagesView: NSView {
    weak var reader: Reader?
    let thumbnails: Bool
    var frames: [NSRect] = []
    init(thumbnails: Bool) { self.thumbnails = thumbnails; super.init(frame: .zero) }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        guard let reader = reader else { return }
        (thumbnails ? NSColor.controlBackgroundColor : NSColor.windowBackgroundColor).setFill(); dirtyRect.fill()
        for (index, rect) in frames.enumerated() where rect.intersects(dirtyRect) {
            let number = index + 1
            if thumbnails && number == reader.page { NSColor.selectedControlColor.withAlphaComponent(0.35).setFill(); rect.insetBy(dx: -6, dy: -6).fill() }
            NSColor.white.setFill(); rect.fill()
            if let image = reader.cached(number, thumbnails: thumbnails) {
                image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            } else {
                let message = reader.failed(number, thumbnails: thumbnails) ? tr("unavailable") : tr("loading")
                let attr: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: thumbnails ? 9 : 13), .foregroundColor: NSColor.gray]
                (message as NSString).draw(at: NSPoint(x: rect.minX + 8, y: rect.minY + 8), withAttributes: attr)
            }
            if thumbnails {
                let label = "\(number)" as NSString
                let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.labelColor]
                let size = label.size(withAttributes: attrs)
                label.draw(at: NSPoint(x: rect.midX - size.width / 2, y: rect.maxY + 4), withAttributes: attrs)
            }
        }
    }
    override func mouseDown(with event: NSEvent) {
        guard thumbnails else { return }
        let point = convert(event.locationInWindow, from: nil)
        if let index = frames.firstIndex(where: { $0.insetBy(dx: -8, dy: -8).contains(point) }) { reader?.go(to: index + 1) }
    }
}

final class Reader: NSObject, NSApplicationDelegate, NSTextFieldDelegate, NSWindowDelegate {
    var window: NSWindow!
    let openButton = NSButton(), fitButton = NSButton(), pageLabel = NSTextField(labelWithString: "")
    let searchField = NSSearchField(), searchButton = NSButton(), resultButton = NSButton()
    let sidebarButton = NSButton()
    var sidebarWidth: NSLayoutConstraint!
    var searchGeneration = 0, searchResults: [Int] = [], searchIndex = 0
    var exporting = false

    let scroll = NSScrollView(), sidebar = NSScrollView()
    let pages = PagesView(thumbnails: false), thumbnails = PagesView(thumbnails: true)
    let pageField = NSTextField(string: "1"), totalLabel = NSTextField(labelWithString: "/ 0"), status = NSTextField(labelWithString: "Apri un documento DjVu per iniziare")
    let previous = NSButton(title: "‹", target: nil, action: nil), next = NSButton(title: "›", target: nil, action: nil)
    var document: URL?, sizes: [NSSize] = [], page = 1, generation = 0
    var zoom: CGFloat = 1
    let fullCache = NSCache<NSNumber, NSImage>(), thumbCache = NSCache<NSNumber, NSImage>()
    var pending = Set<String>(), failures = Set<String>()
    let queue = OperationQueue()
    var count: Int { sizes.count }
    func applicationDidFinishLaunching(_ notification: Notification) {
        queue.maxConcurrentOperationCount = 3; queue.qualityOfService = .userInitiated
        fullCache.countLimit = 8; thumbCache.countLimit = 80
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 780), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.minSize = NSSize(width: 720, height: 420); window.title = "Lettore DjVu"; window.center(); window.delegate = self
        openButton.target = self; openButton.action = #selector(openDocument)
        previous.target = self; previous.action = #selector(goPrevious); next.target = self; next.action = #selector(goNext)
        pageField.alignment = .center; pageField.delegate = self; pageField.target = self; pageField.action = #selector(jump); pageField.widthAnchor.constraint(equalToConstant: 55).isActive = true
        let minus = NSButton(title: "−", target: self, action: #selector(zoomOut)); let plus = NSButton(title: "+", target: self, action: #selector(zoomIn)); fitButton.target = self; fitButton.action = #selector(zoomFit)
        let bar = NSStackView(views: [previous, next, pageLabel, pageField, totalLabel, minus, plus, fitButton]); bar.orientation = .horizontal; bar.alignment = .centerY; bar.spacing = 10
        pages.reader = self; thumbnails.reader = self
        for view in [scroll, sidebar] { view.hasVerticalScroller = true; view.autohidesScrollers = true; view.drawsBackground = true; view.contentView.postsBoundsChangedNotifications = true; NotificationCenter.default.addObserver(self, selector: #selector(scrolled(_:)), name: NSView.boundsDidChangeNotification, object: view.contentView) }
        scroll.hasHorizontalScroller = true; scroll.documentView = pages; sidebar.documentView = thumbnails
        sidebarWidth = sidebar.widthAnchor.constraint(equalToConstant: 165); sidebarWidth.isActive = true
        let content = NSStackView(views: [sidebar, scroll]); content.orientation = .horizontal; content.alignment = .centerY; content.spacing = 8
        sidebar.heightAnchor.constraint(equalTo: content.heightAnchor).isActive = true; scroll.heightAnchor.constraint(equalTo: content.heightAnchor).isActive = true
        scroll.setContentHuggingPriority(.defaultLow, for: .horizontal)
        searchField.widthAnchor.constraint(equalToConstant: 220).isActive = true
        searchField.target = self; searchField.action = #selector(startSearch)
        searchButton.target = self; searchButton.action = #selector(startSearch)
        resultButton.target = self; resultButton.action = #selector(nextResult)
        sidebarButton.image = NSImage(systemSymbolName: "sidebar.left", accessibilityDescription: tr("hideThumbnails"))
        sidebarButton.imagePosition = .imageOnly; sidebarButton.target = self; sidebarButton.action = #selector(toggleSidebar)
        sidebarButton.setAccessibilityLabel(tr("hideThumbnails"))
        let spacer = NSView(); spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let topBar = NSStackView(views: [sidebarButton, openButton, spacer, searchField, searchButton, resultButton]); topBar.orientation = .horizontal; topBar.alignment = .centerY; topBar.spacing = 8
        let stack = NSStackView(views: [topBar, bar, content, status]); stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 10; stack.edgeInsets = NSEdgeInsets(top: 12, left: 12, bottom: 10, right: 12); stack.translatesAutoresizingMaskIntoConstraints = false
        window.contentView!.addSubview(stack)
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo: window.contentView!.leadingAnchor), stack.trailingAnchor.constraint(equalTo: window.contentView!.trailingAnchor), stack.topAnchor.constraint(equalTo: window.contentView!.topAnchor), stack.bottomAnchor.constraint(equalTo: window.contentView!.bottomAnchor), topBar.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -24), content.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -24), content.heightAnchor.constraint(greaterThanOrEqualToConstant: 100)])
        content.setContentHuggingPriority(.defaultLow, for: .vertical); status.textColor = .secondaryLabelColor
        applyLanguage(); updateControls(); window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
    }
    func makeMenu() {
        let main = NSMenu(); let app = NSMenuItem(); main.addItem(app); let appMenu = NSMenu(); app.submenu = appMenu
        let hide = appMenu.addItem(withTitle: tr("hide"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        hide.target = NSApp
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: tr("quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let file = NSMenuItem(); main.addItem(file); let menu = NSMenu(title: tr("file")); file.submenu = menu
        menu.addItem(withTitle: tr("open"), action: #selector(openDocument), keyEquivalent: "o")
        let export = menu.addItem(withTitle: tr("exportPDF"), action: #selector(exportPDF), keyEquivalent: "")
        export.target = self; export.isEnabled = document != nil && !exporting
        let nav = NSMenuItem(); main.addItem(nav); let navMenu = NSMenu(title: tr("navigation")); nav.submenu = navMenu
        navMenu.addItem(withTitle: tr("previous"), action: #selector(goPrevious), keyEquivalent: "["); navMenu.addItem(withTitle: tr("next"), action: #selector(goNext), keyEquivalent: "]")
        let settings = NSMenuItem(); main.addItem(settings); let settingsMenu = NSMenu(title: tr("settings")); settings.submenu = settingsMenu
        let languageItem = NSMenuItem(title: tr("language"), action: nil, keyEquivalent: ""); settingsMenu.addItem(languageItem)
        let languages = NSMenu(title: tr("language")); languageItem.submenu = languages
        for (index, name) in ["Italiano", "English", "Français", "Español"].enumerated() { let item = NSMenuItem(title: name, action: #selector(changeLanguage(_:)), keyEquivalent: ""); item.target = self; item.tag = index; item.state = UserDefaults.standard.integer(forKey: "language") == index ? .on : .off; languages.addItem(item) }
        let find = NSMenuItem(); main.addItem(find); let findMenu = NSMenu(title: tr("search")); find.submenu = findMenu
        findMenu.addItem(withTitle: tr("search"), action: #selector(focusSearch), keyEquivalent: "f")
        findMenu.addItem(withTitle: tr("searchNext"), action: #selector(nextResult), keyEquivalent: "g")
        NSApp.mainMenu = main
    }
    func application(_ sender: NSApplication, openFile filename: String) -> Bool { open(URL(fileURLWithPath: filename)); return true }
    @objc func openDocument() { let panel = NSOpenPanel(); panel.allowedContentTypes = [.init(filenameExtension: "djvu")!, .init(filenameExtension: "djv")!]; panel.allowsMultipleSelection = false; if panel.runModal() == .OK, let url = panel.url { open(url) } }
    func open(_ url: URL) {
        generation += 1; let id = generation; status.stringValue = tr("opening"); searchGeneration += 1; searchResults = []; resultButton.isEnabled = false
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do { let n = try pageCount(url); let dimensions = try pageSizes(url, count: n)
                DispatchQueue.main.async { guard let self = self, self.generation == id else { return }; self.queue.cancelAllOperations(); self.pending.removeAll(); self.failures.removeAll(); self.fullCache.removeAllObjects(); self.thumbCache.removeAllObjects(); self.document = url; self.sizes = dimensions; self.page = 1; self.zoom = 1; self.window.title = url.lastPathComponent; self.makeMenu(); self.layoutPages(); self.go(to: 1) }
            } catch { DispatchQueue.main.async { guard let self = self, self.generation == id else { return }; self.queue.cancelAllOperations(); self.pending.removeAll(); self.status.stringValue = tr("openError"); self.refreshVisible(); self.alert(error) } }
        }
    }
    @objc func exportPDF() {
        guard let source = document, !exporting else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]; panel.nameFieldStringValue = source.deletingPathExtension().lastPathComponent + ".pdf"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard let self = self, response == .OK, let destination = panel.url else { return }
            self.exporting = true; self.makeMenu()
            let dimensions = self.sizes, documentID = self.generation
            self.status.stringValue = tr("exporting") + "…"
            DispatchQueue.global(qos: .userInitiated).async {
                let temporary = destination.deletingLastPathComponent().appendingPathComponent(".lettore-\(UUID().uuidString).pdf")
                defer { try? FileManager.default.removeItem(at: temporary) }
                do {
                    var firstBox = CGRect(x: 0, y: 0, width: 612, height: 792)
                    guard let context = CGContext(temporary as CFURL, mediaBox: &firstBox, nil) else { throw NSError(domain: "PDF", code: 1) }
                    for (index, size) in dimensions.enumerated() {
                        try autoreleasepool {
                            let image = try render(source, page: index + 1)
                            var proposed = CGRect(origin: .zero, size: image.size)
                            guard let cg = image.cgImage(forProposedRect: &proposed, context: nil, hints: nil) else { throw NSError(domain: "PDF", code: 2) }
                            var box = CGRect(x: 0, y: 0, width: 612, height: 612 * size.height / size.width)
                            let boxData = Data(bytes: &box, count: MemoryLayout<CGRect>.size)
                            context.beginPDFPage([kCGPDFContextMediaBox as String: boxData] as CFDictionary)
                            context.draw(cg, in: box); context.endPDFPage()
                        }
                        if index % 10 == 0 { DispatchQueue.main.async { if self.generation == documentID { self.status.stringValue = "\(tr("exporting")): \(index + 1) / \(dimensions.count)" } } }
                    }
                    context.closePDF()
                    guard let pdf = PDFDocument(url: temporary), pdf.pageCount == dimensions.count else { throw NSError(domain: "PDF", code: 3) }
                    if FileManager.default.fileExists(atPath: destination.path) { _ = try FileManager.default.replaceItemAt(destination, withItemAt: temporary) }
                    else { try FileManager.default.moveItem(at: temporary, to: destination) }
                    DispatchQueue.main.async { self.exporting = false; self.makeMenu(); self.status.stringValue = tr("exportDone") }
                } catch {
                    DispatchQueue.main.async { self.exporting = false; self.makeMenu(); self.status.stringValue = tr("exportError"); let alert = NSAlert(error: error); alert.messageText = tr("exportError"); alert.runModal() }
                }
            }
        }
    }
    func cached(_ number: Int, thumbnails: Bool) -> NSImage? { (thumbnails ? thumbCache : fullCache).object(forKey: NSNumber(value: number)) }
    func key(_ number: Int, thumbnails: Bool) -> String { "\(thumbnails ? "t" : "p")\(number)" }
    func failed(_ number: Int, thumbnails: Bool) -> Bool { failures.contains(key(number, thumbnails: thumbnails)) }
    func request(_ number: Int, thumbnails isThumbnail: Bool) {
        guard let url = document else { return }
        let k = key(number, thumbnails: isThumbnail)
        guard cached(number, thumbnails: isThumbnail) == nil, !pending.contains(k), !failures.contains(k) else { return }
        pending.insert(k); let id = generation
        queue.addOperation { [weak self] in
            let result = Result { try render(url, page: number, thumbnail: isThumbnail) }
            DispatchQueue.main.async { guard let self = self, self.generation == id else { return }; self.pending.remove(k)
                switch result { case .success(let image): (isThumbnail ? self.thumbCache : self.fullCache).setObject(image, forKey: NSNumber(value: number))
                case .failure: self.failures.insert(k) }
                let view = isThumbnail ? self.thumbnails : self.pages
                if number <= view.frames.count { view.setNeedsDisplay(view.frames[number - 1].insetBy(dx: -10, dy: -25)) }
            }
        }
    }
    func layoutPages() {
        guard !sizes.isEmpty else { return }
        func layout(_ view: PagesView, in scrollView: NSScrollView, isThumbnail: Bool) {
            let viewportWidth = max(100, scrollView.contentSize.width)
            let width = isThumbnail ? max(50, viewportWidth - 35) : max(100, viewportWidth - 24) * zoom
            let canvasWidth = max(viewportWidth, width + 24); var y: CGFloat = 12
            view.frames = sizes.map { size in let height = width * size.height / size.width; let rect = NSRect(x: (canvasWidth - width) / 2, y: y, width: width, height: height); y += height + (isThumbnail ? 30 : 14); return rect }
            view.setFrameSize(NSSize(width: canvasWidth, height: max(y, scrollView.contentSize.height))); view.needsDisplay = true
        }
        layout(pages, in: scroll, isThumbnail: false); layout(thumbnails, in: sidebar, isThumbnail: true); refreshVisible()
    }
    @objc func scrolled(_ notification: Notification) { refreshVisible() }
    func refreshVisible() {
        guard !sizes.isEmpty else { return }
        let visible = scroll.documentVisibleRect
        for (i, rect) in pages.frames.enumerated() where rect.intersects(visible.insetBy(dx: 0, dy: -200)) { request(i + 1, thumbnails: false) }
        let visibleThumbs = sidebar.documentVisibleRect
        for (i, rect) in thumbnails.frames.enumerated() where rect.intersects(visibleThumbs.insetBy(dx: 0, dy: -60)) { request(i + 1, thumbnails: true) }
        let position = visible.minY + min(visible.height * 0.3, 150)
        if let i = pages.frames.firstIndex(where: { $0.maxY > position }) { let newPage = i + 1; if newPage != page { page = newPage; updateControls(); thumbnails.needsDisplay = true } }
    }
    func go(to number: Int) {
        guard number >= 1, number <= count, pages.frames.count == count else { return }
        page = number; let rect = pages.frames[number - 1]
        scroll.contentView.scroll(to: NSPoint(x: scroll.contentView.bounds.minX, y: min(max(0, rect.minY - 12), max(0, pages.frame.height - scroll.contentSize.height)))); scroll.reflectScrolledClipView(scroll.contentView)
        let thumb = thumbnails.frames[number - 1]; if !sidebar.documentVisibleRect.intersects(thumb) { sidebar.contentView.scroll(to: NSPoint(x: 0, y: min(max(0, thumb.minY - 12), max(0, thumbnails.frame.height - sidebar.contentSize.height)))); sidebar.reflectScrolledClipView(sidebar.contentView) }
        updateControls(); thumbnails.needsDisplay = true; refreshVisible()
    }
    func windowDidResize(_ notification: Notification) { guard count > 0 else { return }; let current = page; layoutPages(); go(to: current) }
    func updateControls() { pageField.stringValue = "\(page)"; totalLabel.stringValue = "/ \(count)"; previous.isEnabled = document != nil && page > 1; next.isEnabled = document != nil && page < count; pageField.isEnabled = document != nil; if document != nil { status.stringValue = "\(tr("page")) \(page) \(tr("of")) \(count)" } }
    @objc func goPrevious() { go(to: page - 1) }
    @objc func goNext() { go(to: page + 1) }
    @objc func jump() { if let n = Int(pageField.stringValue), n >= 1, n <= count { go(to: n) } else { updateControls(); NSSound.beep() } }
    func setZoom(_ value: CGFloat) { let current = page; zoom = min(4, max(0.25, value)); layoutPages(); go(to: current) }
    @objc func zoomIn() { setZoom(zoom * 1.25) }
    @objc func zoomOut() { setZoom(zoom / 1.25) }
    @objc func zoomFit() { setZoom(1) }
    @objc func toggleSidebar() {
        let current = page
        sidebarWidth.isActive = sidebar.isHidden
        sidebar.isHidden.toggle()
        let label = tr(sidebar.isHidden ? "showThumbnails" : "hideThumbnails")
        sidebarButton.toolTip = label; sidebarButton.setAccessibilityLabel(label)
        window.contentView?.layoutSubtreeIfNeeded()
        layoutPages(); if count > 0 { go(to: current) }
    }
    func applyLanguage() {
        let label = tr(sidebar.isHidden ? "showThumbnails" : "hideThumbnails")
        sidebarButton.toolTip = label; sidebarButton.setAccessibilityLabel(label)
        openButton.title = tr("open"); fitButton.title = tr("fit"); pageLabel.stringValue = tr("page")
        searchField.placeholderString = tr("prompt"); searchButton.title = tr("search"); resultButton.title = tr("searchNext"); resultButton.isEnabled = !searchResults.isEmpty
        if document == nil { status.stringValue = tr("welcome") } else { updateControls() }
        makeMenu(); pages.needsDisplay = true; thumbnails.needsDisplay = true
    }
    @objc func changeLanguage(_ sender: NSMenuItem) { UserDefaults.standard.set(sender.tag, forKey: "language"); applyLanguage() }
    @objc func focusSearch() { window.makeFirstResponder(searchField) }
    @objc func startSearch() {
        guard let url = document else { NSSound.beep(); return }
        let query = searchField.stringValue.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard !query.isEmpty else { NSSound.beep(); return }
        searchGeneration += 1; let id = searchGeneration, docID = generation, total = count
        searchResults = []; resultButton.isEnabled = false; status.stringValue = tr("searching")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var matches: [Int] = [], hasText = false
            for number in 1...total {
                guard let self = self else { return }
                let valid = DispatchQueue.main.sync { self.searchGeneration == id && self.generation == docID }
                if !valid { return }
                guard let (code, output, _) = try? run("djvused", [url.path, "-u", "-e", "select \(number); print-pure-txt"]), code == 0 else { continue }
                let text = (String(data: output, encoding: .utf8) ?? "").split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
                if !text.isEmpty { hasText = true }
                if text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil { matches.append(number) }
            }
            DispatchQueue.main.async { guard let self = self, self.searchGeneration == id, self.generation == docID else { return }
                self.searchResults = matches; self.searchIndex = 0; self.resultButton.isEnabled = !matches.isEmpty
                if let first = matches.first { self.go(to: first); self.status.stringValue = "1 / \(matches.count) — \(tr("page")) \(first)" }
                else { self.status.stringValue = hasText ? tr("noResults") : tr("noText") }
            }
        }
    }
    @objc func nextResult() { guard !searchResults.isEmpty else { NSSound.beep(); return }; searchIndex = (searchIndex + 1) % searchResults.count; let target = searchResults[searchIndex]; go(to: target); status.stringValue = "\(searchIndex + 1) / \(searchResults.count) — \(tr("page")) \(target)" }
    func alert(_ error: Error) { let a = NSAlert(error: error); a.runModal() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
let app = NSApplication.shared
let delegate = Reader(); app.delegate = delegate; app.setActivationPolicy(.regular); app.run()
