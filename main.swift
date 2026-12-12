// touchbar — affiche un message sur la Touch Bar du Mac.
//
// Usage :
//   touchbar "Bonjour !"            affiche jusqu'à fermeture (✕ sur la Touch Bar, tap sur le message, ou Ctrl-C)
//   touchbar -t 10 "Pause café"     affiche pendant 10 secondes
//   touchbar -c red "Attention"     couleur du texte (white, red, green, blue, yellow, orange, purple, pink)
//   echo "salut" | touchbar         lit le message sur l'entrée standard
//   touchbar -- "-c"                tout ce qui suit -- est du texte, même s'il ressemble à une option
//   touchbar -b "Réunion"           lance l'affichage en tâche de fond et rend la main tout de suite
//   touchbar -close                 retire le message affiché par un touchbar précédent
//
// Un nouveau touchbar retire d'abord le message d'un touchbar encore en cours.
//
// Utilise l'API privée (non documentée) d'Apple pour afficher une Touch Bar « système »,
// visible quelle que soit l'application au premier plan.

import AppKit

// MARK: - Arguments

func usage() -> Never {
    let text = """
    Usage : touchbar [-t secondes] [-c couleur] [-s taille] [-b] "message"
            echo "message" | touchbar [options]
            touchbar -close

      -t, --time   durée d'affichage en secondes (défaut : jusqu'à fermeture)
      -c, --color  couleur : white, red, green, blue, yellow, orange, purple, pink
      -s, --size   taille de police (défaut : 17)
      -b, --background
                   lance l'affichage en tâche de fond et rend la main tout de suite
      -close, --close
                   retire le message affiché par un touchbar précédent, puis quitte
      -h, --help   affiche cette aide
      --           tout ce qui suit est du texte (ex. : touchbar -- "-c")

    Un nouveau message remplace celui d'un touchbar encore en cours.
    Fermer : bouton ✕ sur la Touch Bar, tap sur le message, Ctrl-C, ou touchbar -close.
    """
    print(text)
    exit(0)
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("touchbar : \(message)\n".utf8))
    removePidFile()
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
var colorName = "white"
var background = false
var closeOnly = false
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
        colorName = v
    case "-s", "--size":
        guard let v = args.next(), let s = Double(v), s > 0 else { fail("-s attend une taille") }
        fontSize = CGFloat(s)
    case "-b", "-background", "--background":
        background = true
    case "-close", "--close":
        closeOnly = true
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

// MARK: - Instance précédente (fichier PID)
//
// Le PID du touchbar en cours est noté dans $TMPDIR/touchbar.pid, propre à l'utilisateur.

let pidFile = (NSTemporaryDirectory() as NSString).appendingPathComponent("touchbar.pid")

/// PID du touchbar précédent s'il tourne encore (et qu'il s'agit bien d'un touchbar).
func previousInstance() -> pid_t? {
    guard let text = try? String(contentsOfFile: pidFile, encoding: .utf8),
          let pid = pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines)),
          pid > 0, pid != getpid(), kill(pid, 0) == 0 else { return nil }
    // Vérifie que le PID n'a pas été réattribué à un autre programme.
    var path = [CChar](repeating: 0, count: 4096)
    guard proc_pidpath(pid, &path, UInt32(path.count)) > 0 else { return nil }
    let name = (String(cString: path) as NSString).lastPathComponent
    return name == "touchbar" ? pid : nil
}

/// Retire le message d'un touchbar précédent et attend qu'il soit terminé.
/// Renvoie `true` s'il y en avait un.
@discardableResult
func closePrevious() -> Bool {
    guard let pid = previousInstance() else { return false }
    kill(pid, SIGTERM)
    // Il retire sa barre puis quitte en ~0,1 s ; au-delà de 2 s, on force.
    for _ in 0..<100 {
        if kill(pid, 0) != 0 { return true }
        usleep(20_000)
    }
    kill(pid, SIGKILL)
    return true
}

func writePidFile() {
    try? "\(getpid())\n".write(toFile: pidFile, atomically: true, encoding: .utf8)
}

/// Supprime le fichier PID, seulement s'il est encore le nôtre.
func removePidFile() {
    if let text = try? String(contentsOfFile: pidFile, encoding: .utf8),
       text.trimmingCharacters(in: .whitespacesAndNewlines) == "\(getpid())" {
        try? FileManager.default.removeItem(atPath: pidFile)
    }
}

/// Exécute `body` en tenant un verrou exclusif ($TMPDIR/touchbar.lock).
/// Sans lui, deux touchbar lancés au même instant (cas courant avec les hooks)
/// lisent tous deux l'ancien PID, puis l'un écrase le PID de l'autre :
/// celui-là n'est plus jamais retiré et reste affiché.
func withLock(_ body: () -> Void) {
    let lockFile = (NSTemporaryDirectory() as NSString).appendingPathComponent("touchbar.lock")
    let fd = open(lockFile, O_CREAT | O_RDWR, 0o600)
    if fd >= 0 { flock(fd, LOCK_EX) }
    body()
    if fd >= 0 { flock(fd, LOCK_UN); close(fd) }
}

if closeOnly {
    withLock { closePrevious() }
    exit(0)
}

if message.isEmpty { usage() }

// MARK: - Tâche de fond
//
// On relance le programme lui-même, détaché du Terminal (nouvelle session, donc pas de
// SIGHUP à la fermeture de la fenêtre), avec le message en argument : l'entrée standard
// a déjà été lue ici.

if background {
    guard let exe = Bundle.main.executablePath else { fail("chemin du programme introuvable") }
    var childArgs = [exe, "-c", colorName, "-s", "\(Double(fontSize))"]
    if let duration { childArgs += ["-t", "\(duration)"] }
    childArgs += ["--", message]

    var attr: posix_spawnattr_t?
    posix_spawnattr_init(&attr)
    posix_spawnattr_setflags(&attr, Int16(POSIX_SPAWN_SETSID))
    var actions: posix_spawn_file_actions_t?
    posix_spawn_file_actions_init(&actions)
    posix_spawn_file_actions_addopen(&actions, STDIN_FILENO, "/dev/null", O_RDONLY, 0)
    posix_spawn_file_actions_addopen(&actions, STDOUT_FILENO, "/dev/null", O_WRONLY, 0)

    let cArgs = childArgs.map { strdup($0) } + [nil]
    var pid: pid_t = 0
    let rc = posix_spawn(&pid, exe, &actions, &attr, cArgs, environ)
    cArgs.forEach { free($0) }
    posix_spawn_file_actions_destroy(&actions)
    posix_spawnattr_destroy(&attr)
    if rc != 0 { fail("impossible de lancer en tâche de fond (\(String(cString: strerror(rc))))") }
    exit(0)
}

withLock {
    closePrevious()
    writePidFile()
}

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
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            removePidFile()
            exit(0)
        }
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
