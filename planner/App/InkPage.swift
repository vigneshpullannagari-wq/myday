import SwiftUI
import PencilKit

/// One stroke in the planner's own drawing format. The web planner draws the same strokes.
/// Positions are in a page 1000 wide. p holds x, y and thickness (0 to 100) for each point.
struct WebStroke: Codable, Equatable {
    var c: String
    var w: Double
    var p: [Double]
    var a: Double?
    var i: String?
}

enum InkConvert {
    /// White ink is drawn dark on light paper, and saved as white so it follows the paper.
    @MainActor static var dark: String?
    static func r1(_ x: CGFloat) -> Double { (Double(x) * 10).rounded() / 10 }

    @MainActor static func toWeb(_ d: PKDrawing) -> [WebStroke] {
        var out: [WebStroke] = []
        for s in d.strokes where s.path.count > 0 {
            let ranges: [ClosedRange<CGFloat>] = s.mask == nil ? [0...CGFloat(s.path.count - 1)] : s.maskedPathRanges
            let marker = s.ink.inkType == .marker
            for r in ranges {
                var pts = Array(s.path.interpolatedPoints(in: r, by: .distance(6)))
                let last = s.path.interpolatedPoint(at: r.upperBound)
                if let e = pts.last, hypot(e.location.x - last.location.x, e.location.y - last.location.y) > 0.5 { pts.append(last) }
                if pts.isEmpty { pts = [last] }
                let sizes = pts.map { max(0.3, marker ? max($0.size.width, $0.size.height) : ($0.size.width + $0.size.height) / 2) }
                let avg = sizes.reduce(0, +) / CGFloat(sizes.count)
                var p: [Double] = []; p.reserveCapacity(pts.count * 3)
                for (k, q) in pts.enumerated() {
                    let l = q.location.applying(s.transform)
                    p += [r1(l.x), r1(l.y), Double(min(100, max(0, (sizes[k] / avg - 0.5) / 1.3 * 100))).rounded()]
                }
                var al: CGFloat = 1; let col = s.ink.color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)); col.getRed(nil, green: nil, blue: nil, alpha: &al)
                let op = marker ? 0.42 * Double(al) : Double(al)
                let shown = hex(col)
                out.append(WebStroke(c: shown == dark ? "#ffffff" : shown, w: r1(avg), p: p, a: op < 0.98 ? (op * 100).rounded() / 100 : nil, i: s.ink.inkType == .pen ? nil : s.ink.inkType.rawValue))
            }
        }
        return out
    }

    @MainActor static func toPencil(_ l: [WebStroke]) -> PKDrawing {
        PKDrawing(strokes: l.compactMap { s in
            guard s.p.count >= 3 else { return nil }
            let type = s.i.flatMap { PKInkingTool.InkType(rawValue: $0) } ?? .pen, marker = type == .marker
            var pts: [PKStrokePoint] = []
            for k in stride(from: 0, to: s.p.count - 2, by: 3) {
                let z = CGFloat(s.w * (0.5 + 1.3 * s.p[k + 2] / 100))
                pts.append(PKStrokePoint(location: CGPoint(x: s.p[k], y: s.p[k + 1]), timeOffset: Double(k) * 0.004, size: CGSize(width: z, height: z), opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2))
            }
            let alpha = marker ? min(1, (s.a ?? 0.42) / 0.42) : (s.a ?? 1)
            return PKStroke(ink: PKInk(type, color: color(s.c == "#ffffff" ? dark ?? s.c : s.c).withAlphaComponent(alpha)), path: PKStrokePath(controlPoints: pts, creationDate: Date()))
        })
    }
    static func hex(_ c: UIColor) -> String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0; c.getRed(&r, green: &g, blue: &b, alpha: nil)
        let n = { (x: CGFloat) in Int((min(1, max(0, x)) * 255).rounded()) }
        return String(format: "#%02x%02x%02x", n(r), n(g), n(b))
    }
    static func color(_ s: String) -> UIColor {
        var v: UInt64 = 0; Scanner(string: String(s.drop { $0 == "#" })).scanHexInt64(&v)
        return UIColor(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }
}

/// Paper drawn behind the ink: plain, dots, lines or squares.
final class Paper: UIView {
    var kind = "dots" { didSet { tile() } }
    var tint = "dark" { didSet { tile() } }
    static func fill(_ t: String) -> UIColor { InkConvert.color(t == "white" ? "#fbfbf8" : t == "cream" ? "#f5eddb" : "#0e111b") }
    static let kinds = [("dots", "Dots"), ("lines", "Lines"), ("grid", "Squares"), ("plain", "Plain")]
    private func tile() {
        let s: CGFloat = kind == "lines" || kind == "cornell" ? 36 : 30, night = tint == "dark"
        let f = UIGraphicsImageRendererFormat(); f.scale = 3; f.opaque = true
        let img = UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: f).image { c in
            Self.fill(tint).setFill(); c.fill(CGRect(x: 0, y: 0, width: s, height: s))
            (night ? UIColor(white: 1, alpha: kind == "dots" ? 0.24 : 0.12) : UIColor(red: 0.12, green: 0.16, blue: 0.27, alpha: kind == "dots" ? 0.3 : 0.16)).setFill()
            switch kind {
            case "dots": c.cgContext.fillEllipse(in: CGRect(x: s / 2 - 1, y: s / 2 - 1, width: 2, height: 2))
            case "lines", "cornell": c.fill(CGRect(x: 0, y: s - 0.8, width: s, height: 0.8))
            case "grid": c.fill(CGRect(x: 0, y: s - 0.7, width: s, height: 0.7)); c.fill(CGRect(x: s - 0.7, y: 0, width: 0.7, height: s))
            default: break
            }
        }
        backgroundColor = UIColor(patternImage: img)
    }
}

@MainActor
final class InkPage: UIViewController, PKCanvasViewDelegate, UITextFieldDelegate {
    /// back is a picture of the typed text, photos or PDF that sit under the handwriting.
    struct In: Codable { var id: String; var t: String; var ink: [WebStroke]; var bg: String; var pc: String?; var h: Double?; var back: String? }
    private var tall: CGFloat { CGFloat(note.h ?? 1414) }
    private var under: UIImage?
    private var note: In
    private let canvas = PKCanvasView(), paper = Paper(), picker: PKToolPicker, name = UITextField()
    private var wide: CGFloat = 0, dirty = false, send: DispatchWorkItem?
    private static var folder: URL { let u = Hub.folder.appendingPathComponent("ink", isDirectory: true); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u }
    private var file: URL { Self.folder.appendingPathComponent(note.id.filter { $0.isLetter || $0.isNumber } + "-" + (note.pc ?? "dark") + ".drawing") }
    private var twin: URL { file.deletingPathExtension().appendingPathExtension("json") }

    static func present(_ v: String) {
        guard let n = try? JSONDecoder().decode(In.self, from: Data(v.utf8)) else { print("PLANNER ink unreadable"); return }
        guard var top = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController else { return }
        while let p = top.presentedViewController { top = p }
        if top is UINavigationController { return }
        let nav = UINavigationController(rootViewController: InkPage(n)); nav.modalPresentationStyle = .fullScreen; nav.overrideUserInterfaceStyle = .dark
        top.present(nav, animated: true)
    }
    init(_ n: In) {
        note = n
        let light = n.pc == "white" || n.pc == "cream"
        InkConvert.dark = light ? (n.pc == "cream" ? "#231d12" : "#16181f") : nil
        if let b = n.back, let c = b.firstIndex(of: ","), let d = Data(base64Encoded: String(b[b.index(after: c)...])) { under = UIImage(data: d) }
        picker = PKToolPicker(toolItems: [
            PKToolPickerInkingItem(type: .pen, color: InkConvert.color(InkConvert.dark ?? "#ffffff"), width: 4), PKToolPickerInkingItem(type: .monoline, color: InkConvert.color("#7cc4ff"), width: 3),
            PKToolPickerInkingItem(type: .pencil, color: InkConvert.color("#c9cedb"), width: 5), PKToolPickerInkingItem(type: .marker, color: InkConvert.color("#ffd166"), width: 24),
            PKToolPickerEraserItem(type: .vector), PKToolPickerEraserItem(type: .bitmap), PKToolPickerLassoItem(), PKToolPickerRulerItem()])
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.035, green: 0.043, blue: 0.07, alpha: 1)
        canvas.frame = view.bounds; canvas.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        canvas.backgroundColor = .clear; canvas.isOpaque = false; canvas.overrideUserInterfaceStyle = .light // keeps white ink white on the dark page
        canvas.alwaysBounceVertical = true; canvas.contentInsetAdjustmentBehavior = .always
        paper.kind = note.bg; paper.tint = note.pc ?? "dark"; paper.layer.anchorPoint = .zero
        if let under { let v = UIImageView(image: under); v.frame = CGRect(x: 0, y: 0, width: 1000, height: tall); paper.addSubview(v) }
        canvas.insertSubview(paper, at: 0)
        view.addSubview(canvas)
        canvas.drawing = saved() ?? InkConvert.toPencil(note.ink)
        canvas.delegate = self

        name.text = note.t; name.placeholder = "Title"; name.font = .systemFont(ofSize: 19, weight: .semibold); name.textAlignment = .center; name.returnKeyType = .done; name.delegate = self
        name.addAction(UIAction { [weak self] _ in self?.changed() }, for: .editingChanged)
        name.widthAnchor.constraint(equalToConstant: 340).isActive = true
        navigationItem.titleView = name
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "Done", primaryAction: UIAction { [weak self] _ in self?.finish() })
        let papers = UIMenu(title: "Paper", options: .singleSelection, children: Paper.kinds.map { k in UIAction(title: k.1, state: k.0 == note.bg ? .on : .off) { [weak self] _ in self?.note.bg = k.0; self?.paper.kind = k.0; self?.changed() } })
        let share = UIBarButtonItem(title: "Share as PDF", image: UIImage(systemName: "square.and.arrow.up"), primaryAction: UIAction { [weak self] _ in self?.sharePDF() })
        let redo = UIBarButtonItem(title: "Redo", image: UIImage(systemName: "arrow.uturn.forward"), primaryAction: UIAction { [weak self] _ in self?.canvas.undoManager?.redo() })
        let undo = UIBarButtonItem(title: "Undo", image: UIImage(systemName: "arrow.uturn.backward"), primaryAction: UIAction { [weak self] _ in self?.canvas.undoManager?.undo() })
        navigationItem.rightBarButtonItems = [share, UIBarButtonItem(title: "Paper", image: UIImage(systemName: "doc.plaintext"), menu: papers), redo, undo]
        NotificationCenter.default.addObserver(self, selector: #selector(away), name: UIApplication.willResignActiveNotification, object: nil)
    }
    override func viewDidAppear(_ a: Bool) {
        super.viewDidAppear(a)
        picker.colorUserInterfaceStyle = .light; picker.overrideUserInterfaceStyle = .dark
        picker.addObserver(canvas); picker.setVisible(true, forFirstResponder: canvas); canvas.becomeFirstResponder()
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let w = canvas.bounds.width; guard w > 0, abs(w - wide) > 1 else { return }
        let first = wide == 0; wide = w
        let z = w / 1000; canvas.minimumZoomScale = z; canvas.maximumZoomScale = z * 4; canvas.zoomScale = z
        size(); if first { canvas.contentOffset = CGPoint(x: 0, y: -canvas.adjustedContentInset.top) }
    }
    /// The page is always 1000 wide, and as tall as it is in the note.
    private func size() {
        let z = canvas.zoomScale, b = canvas.drawing.bounds, h = max(tall, (b.isNull || b.isInfinite ? 0 : b.maxY) + 40)
        canvas.contentSize = CGSize(width: 1000 * z, height: h * z)
        paper.transform = .identity; paper.bounds = CGRect(x: 0, y: 0, width: 1000, height: h); paper.layer.position = .zero; paper.transform = CGAffineTransform(scaleX: z, y: z)
        canvas.sendSubviewToBack(paper)
    }
    func scrollViewDidZoom(_ s: UIScrollView) { size() }
    func canvasViewDrawingDidChange(_ c: PKCanvasView) { size(); changed() }
    func textFieldShouldReturn(_ t: UITextField) -> Bool { t.resignFirstResponder(); canvas.becomeFirstResponder(); return true }

    /// The exact iPad drawing is used again only while the synced strokes still match it.
    private func saved() -> PKDrawing? {
        guard let j = try? Data(contentsOf: twin), let w = try? JSONDecoder().decode([WebStroke].self, from: j), w == note.ink, let d = try? Data(contentsOf: file) else { return nil }
        return try? PKDrawing(data: d)
    }
    private func changed() {
        dirty = true; send?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.save() }; send = w; DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: w)
    }
    @objc private func away() { save() }
    private func save() {
        guard dirty else { return }; dirty = false; send?.cancel()
        let ink = InkConvert.toWeb(canvas.drawing); note.ink = ink; note.t = name.text ?? ""
        guard let j = try? JSONEncoder().encode(ink), let s = String(data: j, encoding: .utf8) else { return }
        try? canvas.drawing.dataRepresentation().write(to: file, options: .atomic); try? j.write(to: twin, options: .atomic)
        Hub.shared.run("NAT.inkDone(\(Hub.js(note.id)),\(s),\(Hub.js(note.t)),\(Hub.js(note.bg)))")
    }
    private func finish() { save(); picker.setVisible(false, forFirstResponder: canvas); NotificationCenter.default.removeObserver(self); dismiss(animated: true) }

    private func sharePDF() {
        let d = canvas.drawing, b = d.bounds, page = CGRect(x: 0, y: 0, width: 1000, height: max(tall, b.isNull || b.isInfinite ? 0 : b.maxY + 40))
        let title = (name.text?.isEmpty == false ? name.text! : "Page").filter { $0.isLetter || $0.isNumber || $0 == " " }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(title + ".pdf"), tint = note.pc ?? "dark"
        let data = UIGraphicsPDFRenderer(bounds: page).pdfData { c in
            c.beginPage(); Paper.fill(tint).setFill(); c.fill(page)
            under?.draw(in: CGRect(x: 0, y: 0, width: 1000, height: tall))
            UITraitCollection(userInterfaceStyle: .light).performAsCurrent { d.image(from: page, scale: 2).draw(in: page) }
        }
        guard (try? data.write(to: url)) != nil else { return }
        let a = UIActivityViewController(activityItems: [url], applicationActivities: nil); a.popoverPresentationController?.barButtonItem = navigationItem.rightBarButtonItems?.first; present(a, animated: true)
    }

    /// Test builds: a drawing must survive web to iPad and back.
    static func selfTest() {
        InkConvert.dark = nil
        var wave: [Double] = []
        for k in 0..<30 { let x = Double(k) * 10; wave.append(200 + x); wave.append(300 + 60 * sin(x / 30)); wave.append(45) }
        let pen = WebStroke(c: "#ffb067", w: 4, p: wave, a: nil, i: nil)
        let mark = WebStroke(c: "#ffd166", w: 24, p: [200, 500, 38, 350, 500, 38, 500, 500, 38], a: 0.42, i: PKInkingTool.InkType.marker.rawValue)
        let back: [WebStroke] = InkConvert.toWeb(InkConvert.toPencil([pen, mark]))
        let again: [WebStroke] = InkConvert.toWeb(InkConvert.toPencil(back))
        var drift = back.count == again.count ? 0.0 : 999.0
        for (x, y) in zip(back, again) { let i = x.p.count - 3, j = y.p.count - 3; drift = max(drift, abs(x.p[i] - y.p[j]) + abs(x.p[i + 1] - y.p[j + 1])) }
        for s in back { print("PLANNER inktest", s.c, "width", s.w, "kind", s.i ?? "pen", "alpha", s.a ?? 1, "points", s.p.count / 3, "ends", Array(s.p.suffix(3))) }
        print("PLANNER inktest strokes", back.count, "drift", drift)
        if let j = try? JSONEncoder().encode(back) { Hub.shared.run("DB.put('note',{id:'inktest',t:'Projectile motion',b:'',d:today(),nb:'nb_phys',sub:'Physics HL',bg:'grid',np:1,eu:Date.now()});DB.put('pg',{id:'inktest.1',n:'inktest',i:1,s:NX.shard('inktest.1'),tb:[{k:'h1',r:[['Key ideas',0]]},{k:'ul',r:[['Horizontal speed never changes',0]]}],ink:(\(String(decoding: j, as: UTF8.self))).map(NX.pack)});setTimeout(()=>NAT.ink('inktest.1'),1500)") }
    }
}
