// touchbar — affiche un message sur la Touch Bar du Mac.
//
// Usage :
//   touchbar "Bonjour !"            affiche jusqu'à fermeture (✕ sur la Touch Bar, tap sur le message, ou Ctrl-C)
//   touchbar -t 10 "Pause café"     affiche pendant 10 secondes
//   touchbar -c red "Attention"     couleur du texte (white, red, green, blue, yellow, orange, purple, pink)
//   echo "salut" | touchbar         lit le message sur l'entrée standard
//   touchbar -- "-c"                tout ce qui suit -- est du texte, même s'il ressemble à une option
//
// Utilise l'API privée (non documentée) d'Apple pour afficher une Touch Bar « système »,
// visible quelle que soit l'application au premier plan.

import AppKit

// MARK: - Arguments

func usage() -> Never {
    let text = """
    Usage : touchbar [-t secondes] [-c couleur] [-s taille] "message"
            echo "message" | touchbar [options]

      -t, --time   durée d'affichage en secondes (défaut : jusqu'à fermeture)
      -c, --color  couleur : white, red, green, blue, yellow, orange, purple, pink
      -s, --size   taille de police (défaut : 17)
      -h, --help   affiche cette aide
      --           tout ce qui suit est du texte (ex. : touchbar -- "-c")

    Fermer : bouton ✕ sur la Touch Bar, tap sur le message, ou Ctrl-C.
    """
    print(text)
    exit(0)
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("touchbar : \(message)\n".utf8))
    exit(1)
}

let colors: [String: NSColor] = [
    "white": .white, "blanc": .white,
    "red": .systemRed, "rouge": .systemRed,
    "green": .systemGreen, "vert": .systemGreen,
    "blue": .systemBlue, "bleu": .systemBlue,
    "yellow": .systemYellow, "jaune": .systemYellow,
    "orange": .systemOrange,
    "purple": .systemPurple, "violet": .systemPurple,
    "pink": .systemPink, "rose": .systemPink,
]

var duration: TimeInterval?
var color: NSColor = .white
var fontSize: CGFloat = 17
var words: [String] = []

var args = CommandLine.arguments.dropFirst().makeIterator()
while let arg = args.next() {
    switch arg {
    case "--":
        // Tout ce qui suit est du texte, même si ça ressemble à une option.
        while let rest = args.next() { words.append(rest) }
    case "-h", "--help":
        usage()
    case "-t", "--time":
        guard let v = args.next(), let d = TimeInterval(v), d > 0 else { fail("-t attend un nombre de secondes") }
        duration = d
    case "-c", "--color":
        guard let v = args.next(), let c = colors[v.lowercased()] else {
            fail("couleur inconnue (choix : white, red, green, blue, yellow, orange, purple, pink)")
        }
        color = c
    case "-s", "--size":
        guard let v = args.next(), let s = Double(v), s > 0 else { fail("-s attend une taille") }
        fontSize = CGFloat(s)
    default:
        words.append(arg)
    }
}

var message = words.joined(separator: " ")
if message.isEmpty && isatty(STDIN_FILENO) == 0 {
    let data = FileHandle.standardInput.readDataToEndOfFile()
    message = String(decoding: data, as: UTF8.self)
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .replacingOccurrences(of: "\n", with: "  ·  ")
}
if message.isEmpty { usage() }

// MARK: - API privée DFRFoundation

let dfr = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_LAZY)

func dfrSymbol<T>(_ name: String, as: T.Type) -> T? {
    guard let dfr, let sym = dlsym(dfr, name) else { return nil }
    return unsafeBitCast(sym, to: T.self)
}

typealias ShowsCloseBoxFn = @convention(c) (Bool) -> Void
let showsCloseBox = dfrSymbol("DFRSystemModalShowsCloseBoxWhenFrontMost", as: ShowsCloseBoxFn.self)

func callClassMethod(_ names: [String], _ a: Any?, _ b: Any? = nil) -> Bool {
    let target: AnyObject = NSTouchBar.self
    for name in names {
        let sel = NSSelectorFromString(name)
        if target.responds(to: sel) {
            _ = target.perform(sel, with: a, with: b)
            return true
        }
    }
    return false
}

func presentSystemModal(_ bar: NSTouchBar) -> Bool {
    callClassMethod(["presentSystemModalTouchBar:systemTrayItemIdentifier:",
                     "presentSystemModalFunctionBar:systemTrayItemIdentifier:"], bar, nil)
}

func dismissSystemModal(_ bar: NSTouchBar) {
    _ = callClassMethod(["dismissSystemModalTouchBar:", "dismissSystemModalFunctionBar:"], bar)
}

// MARK: - Vue du message (étiquette alignée à gauche, ou défilante si trop longue)
//
// Important : ne pas activer `wantsLayer` (ni sur cette vue, ni sur ses sous-vues).
// Sur macOS 27, le contenu des vues à calque n'est pas transmis à la Touch Bar :
// seul le ✕ apparaît.

final class MessageView: NSView {
    private let labels: [NSTextField]
    private var offset: CGFloat = 0
    private var timer: Timer?
    private let gap: CGFloat = 80
    var onTap: (() -> Void)?

    init(text: String, color: NSColor, size: CGFloat) {
        labels = (0..<2).map { _ in
            let label = NSTextField(labelWithString: text)
            label.textColor = color
            label.font = NSFont.systemFont(ofSize: size, weight: .semibold)
            label.lineBreakMode = .byClipping
            return label
        }
        super.init(frame: .zero)
        labels.forEach(addSubview)
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    // Pas de largeur intrinsèque : la Touch Bar donne à la vue toute la place restante
    // à côté du ✕ (~621 pt).
    override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: 30) }

    private var textSize: NSSize { labels[0].fittingSize }
    private var needsScroll: Bool { textSize.width > bounds.width }

    private func tick() {
        guard needsScroll else { return }
        offset += 1.2
        if offset >= textSize.width + gap { offset = 0 }
        needsLayout = true
    }

    override func layout() {
        super.layout()
        let size = textSize
        let y = (bounds.height - size.height) / 2
        if needsScroll {
            labels[0].frame = NSRect(x: 8 - offset, y: y, width: size.width, height: size.height)
            labels[1].frame = NSRect(x: 8 - offset + size.width + gap, y: y, width: size.width, height: size.height)
            labels[1].isHidden = false
        } else {
            labels[0].frame = NSRect(x: 0, y: y, width: size.width, height: size.height)
            labels[1].isHidden = true
        }
    }

    // Les touchers sur les étiquettes reviennent à cette vue (fermeture au tap).
    override func hitTest(_ point: NSPoint) -> NSView? {
        frame.contains(point) ? self : nil
    }

    override func touchesBegan(with event: NSEvent) { onTap?() }
    override func mouseDown(with event: NSEvent) { onTap?() }
}

// MARK: - Application

let itemID = NSTouchBarItem.Identifier("local.touchbar.message")

final class AppDelegate: NSObject, NSApplicationDelegate, NSTouchBarDelegate {
    let bar = NSTouchBar()

    func applicationDidFinishLaunching(_ notification: Notification) {
        bar.delegate = self
        bar.defaultItemIdentifiers = [itemID]

        showsCloseBox?(true)
        guard presentSystemModal(bar) else {
            fail("impossible d'afficher sur la Touch Bar (API indisponible sur ce système ?)")
        }

        if let duration {
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) { self.quit() }
        }
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard identifier == itemID else { return nil }
        let item = NSCustomTouchBarItem(identifier: identifier)
        let view = MessageView(text: message, color: color, size: fontSize)
        view.allowedTouchTypes = [.direct]
        view.onTap = { [weak self] in self?.quit() }
        item.view = view
        return item
    }

    func quit() {
        dismissSystemModal(bar)
        // Laisse le temps au TouchBarServer de retirer l'affichage.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { exit(0) }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate

// Ctrl-C / kill : nettoyer la Touch Bar avant de quitter.
var signalSources: [DispatchSourceSignal] = []
for sig in [SIGINT, SIGTERM, SIGHUP] {
    signal(sig, SIG_IGN)
    let src = DispatchSource.makeSignalSource(signal: sig, queue: .main)
    src.setEventHandler { delegate.quit() }
    src.resume()
    signalSources.append(src)
}

// Si l'utilisateur ferme via le ✕, le système retire la barre : on quitte aussi.
var wasVisible = false
Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
    if delegate.bar.isVisible { wasVisible = true }
    else if wasVisible { delegate.quit() }
}

app.run()
