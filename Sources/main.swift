import AppKit

final class Sprite: NSView {
    var pack: Pack?
    var tiles = [String: [Int: NSImage]]()
    var current: NSImage?
    var lift = 0.0
    var sleeping = false

    func load(_ name: String) {
        pack = nil
        tiles.removeAll()
        current = nil
        needsDisplay = true
        let dir = Bundle.main.resourceURL!.appendingPathComponent("Pets/\(name)")
        do {
            let p = try Pack.read(dir.appendingPathComponent("manifest.json"))
            for (key, g) in p.images {
                guard
                      let provider = CGDataProvider(url: dir.appendingPathComponent(g.file) as CFURL),
                      let sheet = CGImage(pngDataProviderSource: provider, decode: nil,
                                          shouldInterpolate: true, intent: .defaultIntent),
                      sheet.width % g.columns == 0, sheet.height % g.rows == 0 else { throw InvalidPack() }
                let w = sheet.width/g.columns, h = sheet.height/g.rows
                guard w == h else { throw InvalidPack() }
                for f in p.animations.values.joined() where f.image == key && tiles[key]?[f.index] == nil {
                    let rect = CGRect(x: f.index%g.columns*w, y: f.index/g.columns*h, width: w, height: h)
                    guard let tile = sheet.cropping(to: rect) else { throw InvalidPack() }
                    tiles[key, default: [:]][f.index] = NSImage(cgImage: tile, size: .zero)
                }
            }
            pack = p
        } catch { tiles.removeAll() }
    }

    func render(_ chase: Chase, _ now: Double) {
        let t = now-chase.since
        let f = pack?.frame(chase.pose,t)
        let image = f.flatMap { tiles[$0.image]?[$0.index] }
        let bounce = chase.pose == .click ? sin(.pi*min(1,t/(pack?.duration(.click) ?? 0.3))) : 0
        let asleep = chase.pose == .sleep
        if current !== image || lift != bounce || sleeping != asleep {
            current = image
            lift = bounce
            sleeping = asleep
            needsDisplay = true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        bounds.fill(using: .copy)
        let s = bounds.width
        if let image = current, let a = pack?.anchor {
            image.draw(in: CGRect(x: (0.5-a[0]*0.84)*s, y: (0.1+(a[1]-1)*0.84+lift*0.08)*s,
                                  width: s*0.84, height: s*0.84))
        } else {
            NSColor.systemOrange.setFill()
            NSBezierPath(ovalIn: CGRect(x: s*0.33,y: s*(0.3+lift*0.2),width: s*0.34,
                                        height: s*(sleeping ? 0.13 : 0.34))).fill()
        }
    }
}

final class Controller: NSObject, NSApplicationDelegate {
    let panel = NSPanel(contentRect: NSRect(x: 0,y: 0,width: 80,height: 80),
                        styleMask: [.borderless,.nonactivatingPanel], backing: .buffered, defer: false)
    let sprite = Sprite()
    var item: NSStatusItem!
    var timer: Timer?
    var chase = Chase()
    var last = 0.0
    var pressed = false
    var hidden = false, paused = false
    let pets = ["Cana", "Pika", "Hali", "Elba", "Java", "Brownie", "Simba", "Dubai"]
    var pet = "Cana", size = 80.0, speed = 10.0
    let smoke = CommandLine.arguments.contains("--smoke-test")

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle,.stationary]
        panel.contentView = sprite
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "PawCursor")
        sprite.load(pet)
        refresh()
        NotificationCenter.default.addObserver(self, selector: #selector(refresh),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        if smoke {
            DispatchQueue.main.asyncAfter(deadline: .now()+0.6) { [self] in
                precondition(panel.isVisible && panel.ignoresMouseEvents && chase.point != nil)
                func choose(_ name: String) {
                    self.selectItem(self.item.menu!.item(withTitle: name)!)
                }
                precondition(pet == "Cana")
                for name in pets {
                    choose(name)
                    precondition(pet == name && sprite.current != nil && sprite.tiles["base"]?.count == 16)
                    for pose in Pose.allCases {
                        var sample = Chase()
                        sample.pose = pose
                        sprite.render(sample, 0)
                        let index = sprite.pack!.frame(pose, 0).index
                        precondition(sprite.current === sprite.tiles["base"]?[index])
                    }
                }
                for (name, width) in sizes {
                    choose(name)
                    precondition(sprite.bounds.width == width && panel.frame.width == width)
                }
                choose("Pause")
                precondition(paused && timer == nil)
                choose("Hide")
                precondition(!panel.isVisible && timer == nil)
                choose("Show")
                precondition(panel.isVisible && paused && timer == nil)
                choose("Resume")
                precondition(!paused && timer != nil)
                print("PawCursor smoke passed")
                NSApp.terminate(nil)
            }
        }
    }

    @objc func refresh() {
        timer?.invalidate()
        timer = nil
        let menu = NSMenu()
        func add(_ title: String, _ checked: Bool = false) {
            let entry = menu.addItem(withTitle: title, action: #selector(selectItem(_:)), keyEquivalent: "")
            entry.target = self
            entry.state = checked ? .on : .off
        }
        menu.addItem(withTitle: pet + (sprite.pack == nil ? " · Placeholder" : ""), action: nil, keyEquivalent: "")
        add(hidden ? "Show" : "Hide")
        add(paused ? "Resume" : "Pause")
        for group in [pets,["Small","Medium","Large"],["Slow","Normal","Fast"]] {
            menu.addItem(.separator())
            for name in group { add(name, name == pet || sizes[name] == size || speeds[name] == speed) }
        }
        menu.addItem(.separator())
        add("Quit PawCursor")
        item.menu = menu
        if hidden { panel.orderOut(nil); return }
        pressed = NSEvent.pressedMouseButtons != 0
        last = ProcessInfo.processInfo.systemUptime
        if !paused { chase = Chase() }
        tick()
    }

    let sizes = ["Small":56.0,"Medium":80.0,"Large":120.0]
    let speeds = ["Slow":5.0,"Normal":10.0,"Fast":18.0]
    @objc func selectItem(_ entry: NSMenuItem) {
        let title = entry.title
        switch title {
        case "Quit PawCursor": NSApp.terminate(nil); return
        case "Show","Hide": hidden.toggle()
        case "Pause","Resume": paused.toggle()
        case _ where pets.contains(title): pet = title; sprite.load(pet)
        default: size = sizes[title] ?? size; speed = speeds[title] ?? speed
        }
        refresh()
    }

    @objc func tick() {
        let m = NSEvent.mouseLocation
        let now = ProcessInfo.processInfo.systemUptime
        let down = NSEvent.pressedMouseButtons != 0
        let location = paused ? chase.point ?? m : m
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(location) }) ?? NSScreen.main {
            if !paused || chase.point == nil {
                chase.tick(mouse: m, bounds: screen.frame, size: size, speed: speed,
                           now: now, dt: now-last, click: down && !pressed, pack: sprite.pack)
            }
            let p = chase.point!, b = screen.frame
            let rect = CGRect(x: min(max(p.x-size/2,b.minX),b.maxX-size),
                              y: min(max(p.y-size/2,b.minY),b.maxY-size),width: size,height: size)
            if rect != panel.frame { panel.setFrame(rect, display: false) }
            sprite.render(chase,paused ? last : now)
            if !panel.isVisible { panel.orderFrontRegardless() }
        } else { panel.orderOut(nil) }
        last = now
        pressed = down
        if paused { return }
        let interval = now-chase.active > 1 ? 1.0/15 : 1.0/60
        let next = Timer(timeInterval: interval,target: self,selector: #selector(tick),userInfo: nil,repeats: false)
        RunLoop.main.add(next,forMode: .common)
        timer = next
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let controller = Controller()
app.delegate = controller
app.run()
