import AppKit

let phoneWidth: CGFloat = 402
let phoneHeight: CGFloat = 874
var canvasWidth = phoneWidth
var canvasHeight = phoneHeight

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        red: CGFloat((hex >> 16) & 0xff) / 255,
        green: CGFloat((hex >> 8) & 0xff) / 255,
        blue: CGFloat(hex & 0xff) / 255,
        alpha: alpha
    )
}

let canvas = color(0xF8F7FA)
let paper = color(0xFEFDFF)
let ink = color(0x1B191F)
let secondary = color(0x66616E)
let faint = color(0xE8E6EC)
let warm = color(0xF2BAAF)
let orchid = color(0xDE67A6)
let violet = color(0x8061D9)
let blush = color(0xFFEBF0)
let lavender = color(0xF0E8FC)
let sage = color(0xDDE8D7)

func rect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGRect {
    CGRect(x: x, y: canvasHeight - y - height, width: width, height: height)
}

func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
    NSPoint(x: x, y: canvasHeight - y)
}

func roundedPath(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: rect(x, y, width, height), xRadius: radius, yRadius: radius)
}

func fill(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat = 0, _ fillColor: NSColor) {
    roundedPath(x, y, width, height, radius).setFill(fillColor)
}

extension NSBezierPath {
    func setFill(_ fillColor: NSColor) {
        fillColor.setFill()
        fill()
    }

    func setStroke(_ strokeColor: NSColor, _ lineWidth: CGFloat = 1) {
        strokeColor.setStroke()
        self.lineWidth = lineWidth
        stroke()
    }
}

func shadowedCard(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat = 22, _ fillColor: NSColor = paper) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.055)
    shadow.shadowBlurRadius = 14
    shadow.shadowOffset = NSSize(width: 0, height: -5)
    shadow.set()
    roundedPath(x, y, width, height, radius).setFill(fillColor)
    NSGraphicsContext.restoreGraphicsState()
    roundedPath(x, y + 0.5, width, height - 1, radius).setStroke(NSColor.white.withAlphaComponent(0.9), 0.8)
}

func gradientCard(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat = 24, colors: [NSColor] = [color(0xFCE9E6), color(0xECE5FA)]) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = violet.withAlphaComponent(0.07)
    shadow.shadowBlurRadius = 14
    shadow.shadowOffset = NSSize(width: 0, height: -5)
    shadow.set()
    let path = roundedPath(x, y, width, height, radius)
    NSGradient(colors: colors)!.draw(in: path, angle: -32)
    NSGraphicsContext.restoreGraphicsState()
    path.setStroke(NSColor.white.withAlphaComponent(0.85), 0.8)
}

func ellipse(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ fillColor: NSColor) {
    let path = NSBezierPath(ovalIn: rect(x, y, width, height))
    path.setFill(fillColor)
}

@discardableResult
func text(
    _ value: String,
    _ x: CGFloat,
    _ y: CGFloat,
    _ size: CGFloat,
    _ weight: NSFont.Weight = .regular,
    _ textColor: NSColor = ink,
    width: CGFloat? = nil,
    height: CGFloat? = nil,
    alignment: NSTextAlignment = .left,
    kern: CGFloat = 0,
    lineSpacing: CGFloat = 0
) -> CGSize {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = alignment
    paragraph.lineBreakMode = .byWordWrapping
    paragraph.lineSpacing = lineSpacing
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: textColor,
        .paragraphStyle: paragraph,
        .kern: kern
    ]
    let resolvedWidth = width ?? max(1, canvasWidth - x)
    let resolvedHeight = height ?? size * 1.5
    value.draw(
        with: rect(x, y, resolvedWidth, resolvedHeight),
        options: [.usesLineFragmentOrigin, .usesFontLeading],
        attributes: attributes
    )
    return value.size(withAttributes: attributes)
}

func icon(_ name: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ iconColor: NSColor = ink, weight: NSFont.Weight = .regular) {
    let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: weight)
    guard let source = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(configuration) else { return }
    let tinted = NSImage(size: source.size)
    tinted.lockFocus()
    source.draw(in: NSRect(origin: .zero, size: source.size))
    iconColor.setFill()
    NSRect(origin: .zero, size: source.size).fill(using: .sourceAtop)
    tinted.unlockFocus()
    tinted.draw(in: rect(x, y, size, size), from: .zero, operation: .sourceOver, fraction: 1)
}

func circleIcon(_ name: String, _ x: CGFloat, _ y: CGFloat, _ diameter: CGFloat = 34, background: NSColor = paper, foreground: NSColor = ink, iconSize: CGFloat = 15) {
    ellipse(x, y, diameter, diameter, background)
    icon(name, x + (diameter - iconSize) / 2, y + (diameter - iconSize) / 2, iconSize, foreground, weight: .medium)
}

func pill(_ title: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat = 25, background: NSColor = faint, foreground: NSColor = ink, size: CGFloat = 10, symbol: String? = nil) {
    fill(x, y, width, height, height / 2, background)
    if let symbol {
        icon(symbol, x + 10, y + (height - 11) / 2, 11, foreground, weight: .semibold)
        text(title, x + 25, y + 4, size, .semibold, foreground, width: width - 30, height: height - 5)
    } else {
        text(title, x + 5, y + 4, size, .semibold, foreground, width: width - 10, height: height - 5, alignment: .center)
    }
}

func statusBar() {
    text("9:41", 25, 15, 13, .semibold, width: 45, height: 20)
    icon("cellularbars", 330, 18, 14, ink, weight: .semibold)
    icon("wifi", 351, 18, 14, ink, weight: .semibold)
    icon("battery.100", 372, 18, 15, ink, weight: .medium)
    fill(151, 10, 100, 30, 15, .black)
}

func homeIndicator() {
    fill(131, 858, 140, 5, 2.5, ink.withAlphaComponent(0.9))
}

func topBar(back: Bool = false, search: Bool = false, notifications: Bool = true, avatar: Bool = true, more: Bool = false) {
    if back {
        icon("chevron.left", 20, 65, 19, ink, weight: .semibold)
    }
    if more {
        circleIcon("ellipsis", 348, 58, 34, background: paper, iconSize: 16)
        return
    }
    if avatar {
        ellipse(348, 58, 34, 34, blush)
        text("М", 348, 66, 12, .semibold, width: 34, height: 18, alignment: .center)
    }
    if notifications {
        circleIcon("bell", 306, 58, 34, background: paper, iconSize: 15)
        ellipse(330, 58, 7, 7, orchid)
    }
    if search {
        icon("magnifyingglass", 272, 66, 17, ink, weight: .medium)
    }
}

func tabBar(_ selected: Int) {
    shadowedCard(12, 786, 378, 76, 28, NSColor.white.withAlphaComponent(0.96))
    let labels = ["Главная", "Полка", "Бренды", "Любимое"]
    let symbols = ["house", "square.grid.2x2", "rosette", "heart"]
    let centers: [CGFloat] = [50, 151, 251, 352]
    for index in labels.indices {
        let isSelected = index == selected
        if isSelected {
            fill(centers[index] - 42, 797, 84, 53, 23, ink)
        }
        icon(symbols[index], centers[index] - 8, 805, 16, isSelected ? .white : secondary, weight: .medium)
        text(labels[index], centers[index] - 43, 829, 9.5, isSelected ? .semibold : .medium, isSelected ? .white : secondary, width: 86, height: 15, alignment: .center)
    }
    homeIndicator()
}

func appBackground() {
    fill(0, 0, canvasWidth, canvasHeight, 0, canvas)
    let full = roundedPath(0, 0, canvasWidth, canvasHeight, 0)
    NSGradient(colors: [warm.withAlphaComponent(0.12), warm.withAlphaComponent(0)])!.draw(in: full, relativeCenterPosition: NSPoint(x: 0.94, y: 0.06))
    NSGradient(colors: [violet.withAlphaComponent(0.035), violet.withAlphaComponent(0)])!.draw(in: full, relativeCenterPosition: NSPoint(x: 0.04, y: 0.96))
}

func plusButton(_ y: CGFloat = 121) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.14)
    shadow.shadowBlurRadius = 8
    shadow.shadowOffset = NSSize(width: 0, height: -3)
    shadow.set()
    ellipse(338, y, 44, 44, ink)
    NSGraphicsContext.restoreGraphicsState()
    icon("plus", 351, y + 13, 18, .white, weight: .semibold)
}

enum ProductKind {
    case serum
    case toner
    case cream
    case tube
    case lipstick
    case compact
}

func product(_ kind: ProductKind, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, tint: NSColor = sage, label: String = "celimax") {
    ellipse(x + width * 0.13, y + height * 0.88, width * 0.74, height * 0.08, NSColor.black.withAlphaComponent(0.09))
    switch kind {
    case .serum:
        fill(x + width * 0.34, y + height * 0.04, width * 0.32, height * 0.21, width * 0.06, color(0x252421))
        fill(x + width * 0.41, y + height * 0.22, width * 0.18, height * 0.09, width * 0.03, color(0xC6C0B6))
        let body = roundedPath(x + width * 0.2, y + height * 0.27, width * 0.6, height * 0.63, width * 0.12)
        NSGradient(colors: [color(0xFCFCF6), tint, tint.withAlphaComponent(0.85)])!.draw(in: body, angle: 0)
        body.setStroke(NSColor.white.withAlphaComponent(0.85), 1)
        fill(x + width * 0.25, y + height * 0.48, width * 0.5, height * 0.25, 2, NSColor.white.withAlphaComponent(0.84))
        text(label, x + width * 0.26, y + height * 0.51, max(4.5, width * 0.075), .medium, ink, width: width * 0.48, height: height * 0.08, alignment: .center)
        text("NONI", x + width * 0.26, y + height * 0.61, max(4, width * 0.06), .regular, secondary, width: width * 0.48, height: height * 0.07, alignment: .center, kern: 0.6)
        fill(x + width * 0.26, y + height * 0.31, width * 0.07, height * 0.48, width * 0.03, NSColor.white.withAlphaComponent(0.35))
    case .toner:
        fill(x + width * 0.32, y + height * 0.04, width * 0.36, height * 0.16, width * 0.04, color(0xE8E3DA))
        let body = roundedPath(x + width * 0.23, y + height * 0.16, width * 0.54, height * 0.74, width * 0.1)
        NSGradient(colors: [NSColor.white.withAlphaComponent(0.95), tint, tint.withAlphaComponent(0.9)])!.draw(in: body, angle: 0)
        body.setStroke(NSColor.white.withAlphaComponent(0.9), 1)
        text(label, x + width * 0.26, y + height * 0.43, max(4.5, width * 0.07), .medium, ink, width: width * 0.48, height: height * 0.08, alignment: .center)
        text("TONER", x + width * 0.26, y + height * 0.53, max(4, width * 0.055), .regular, secondary, width: width * 0.48, height: height * 0.07, alignment: .center, kern: 0.5)
        fill(x + width * 0.28, y + height * 0.22, width * 0.06, height * 0.57, width * 0.03, NSColor.white.withAlphaComponent(0.4))
    case .cream:
        fill(x + width * 0.13, y + height * 0.27, width * 0.74, height * 0.18, width * 0.07, color(0xE8E5E2))
        let body = roundedPath(x + width * 0.16, y + height * 0.41, width * 0.68, height * 0.47, width * 0.12)
        NSGradient(colors: [NSColor.white, color(0xF5F3F0), tint.withAlphaComponent(0.55)])!.draw(in: body, angle: 0)
        body.setStroke(NSColor.white.withAlphaComponent(0.85), 1)
        text(label, x + width * 0.2, y + height * 0.53, max(4.5, width * 0.065), .medium, ink, width: width * 0.6, height: height * 0.09, alignment: .center)
        text("MOISTURE", x + width * 0.2, y + height * 0.64, max(3.5, width * 0.045), .regular, secondary, width: width * 0.6, height: height * 0.07, alignment: .center, kern: 0.3)
    case .tube:
        let body = roundedPath(x + width * 0.22, y + height * 0.09, width * 0.56, height * 0.7, width * 0.1)
        NSGradient(colors: [NSColor.white, tint.withAlphaComponent(0.75), tint])!.draw(in: body, angle: 0)
        body.setStroke(NSColor.white.withAlphaComponent(0.8), 1)
        fill(x + width * 0.28, y + height * 0.77, width * 0.44, height * 0.13, width * 0.035, color(0xF0EEE9))
        text(label, x + width * 0.27, y + height * 0.35, max(4.5, width * 0.065), .medium, ink, width: width * 0.46, height: height * 0.08, alignment: .center)
        text("CARE", x + width * 0.27, y + height * 0.46, max(4, width * 0.05), .regular, secondary, width: width * 0.46, height: height * 0.07, alignment: .center, kern: 0.4)
    case .lipstick:
        fill(x + width * 0.36, y + height * 0.07, width * 0.28, height * 0.3, width * 0.05, color(0xB85C66))
        fill(x + width * 0.32, y + height * 0.32, width * 0.36, height * 0.17, width * 0.03, color(0xC9AE80))
        let body = roundedPath(x + width * 0.27, y + height * 0.46, width * 0.46, height * 0.43, width * 0.05)
        NSGradient(colors: [color(0x33312F), color(0x111111)])!.draw(in: body, angle: 0)
        text(label, x + width * 0.29, y + height * 0.61, max(4, width * 0.06), .medium, .white, width: width * 0.42, height: height * 0.08, alignment: .center)
    case .compact:
        let body = roundedPath(x + width * 0.1, y + height * 0.25, width * 0.8, height * 0.58, width * 0.12)
        NSGradient(colors: [color(0xF7E5E5), tint, color(0xC998A5)])!.draw(in: body, angle: -35)
        body.setStroke(NSColor.white.withAlphaComponent(0.85), 1)
        ellipse(x + width * 0.3, y + height * 0.38, width * 0.4, width * 0.4, NSColor.white.withAlphaComponent(0.32))
        text(label, x + width * 0.18, y + height * 0.51, max(4.5, width * 0.065), .medium, ink, width: width * 0.64, height: height * 0.08, alignment: .center)
    }
}

func productBubble(_ kind: ProductKind, _ x: CGFloat, _ y: CGFloat, _ diameter: CGFloat, tint: NSColor = sage, label: String = "celimax") {
    ellipse(x, y, diameter, diameter, NSColor.white.withAlphaComponent(0.8))
    product(kind, x + diameter * 0.22, y + diameter * 0.11, diameter * 0.56, diameter * 0.76, tint: tint, label: label)
}

func searchField(_ value: String = "", _ y: CGFloat) {
    fill(20, y, 362, 46, 19, NSColor.white.withAlphaComponent(0.8))
    roundedPath(20, y, 362, 46, 19).setStroke(NSColor.white, 0.8)
    icon("magnifyingglass", 36, y + 14, 17, secondary, weight: .medium)
    text(value.isEmpty ? "Найти бренд" : value, 63, y + 13, 13, .medium, value.isEmpty ? secondary : ink, width: 270, height: 22)
    if !value.isEmpty {
        circleIcon("xmark.circle.fill", 340, y + 11, 24, background: .clear, foreground: secondary, iconSize: 16)
    }
}

func rowSeparator(_ y: CGFloat, start: CGFloat = 58, end: CGFloat = 360) {
    fill(start, y, end - start, 0.65, 0, faint)
}

func shelfRow(_ title: String, _ symbol: String, _ count: String, _ y: CGFloat) {
    icon(symbol, 23, y + 20, 18, ink, weight: .regular)
    text(title, 59, y + 17, 15, .semibold, width: 245, height: 25)
    text(count, 320, y + 18, 11, .medium, secondary, width: 25, height: 22, alignment: .right)
    icon("chevron.right", 359, y + 21, 11, secondary, weight: .semibold)
    rowSeparator(y + 61)
}

func brandRow(_ name: String, _ count: String, _ y: CGFloat, kinds: [ProductKind], tints: [NSColor] = [sage, blush, lavender]) {
    for index in kinds.prefix(3).indices {
        let x = 22 + CGFloat(index) * 23
        productBubble(kinds[index], x, y + 8, 38, tint: tints[index % tints.count], label: name)
    }
    text(name, 112, y + 10, 15, .semibold, width: 220, height: 24)
    text(count, 112, y + 35, 11, .medium, secondary, width: 200, height: 20)
    icon("chevron.right", 355, y + 23, 11, secondary, weight: .semibold)
    rowSeparator(y + 65, start: 112, end: 350)
}

func productCard(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, kind: ProductKind, tint: NSColor, brand: String, name: String, state: String, favorite: Bool = false, gift: Bool = false, label: String? = nil) {
    shadowedCard(x, y, width, height, 22)
    fill(x + 9, y + 9, width - 18, 119, 17, tint.withAlphaComponent(0.28))
    product(kind, x + width * 0.25, y + 15, width * 0.5, 108, tint: tint, label: label ?? brand)
    if gift {
        circleIcon("gift.fill", x + 13, y + 13, 27, background: NSColor.white.withAlphaComponent(0.88), foreground: violet, iconSize: 13)
    }
    if favorite {
        icon("heart.fill", x + width - 31, y + 17, 15, orchid, weight: .medium)
    }
    text(name, x + 13, y + 140, 13, .semibold, width: width - 26, height: 20)
    text(brand, x + 13, y + 162, 10.5, .medium, secondary, width: width - 26, height: 18)
    pill(state, x + 13, y + 187, min(width - 26, max(76, CGFloat(state.count) * 6.1 + 22)), 23, background: state == "Ждёт теста" ? lavender : faint, foreground: state == "Ждёт теста" ? violet : ink, size: 9)
}

func homeScreen(freeExpiry: Bool = false) -> NSImage {
    makeScreen(selectedTab: 0) {
        text("СРЕДА, 9 ДЕКАБРЯ", 22, 69, 10.5, .semibold, secondary, width: 220, height: 18, kern: 0.8)
        topBar(notifications: true, avatar: true)
        text("Добрый день, Мария", 22, 112, 25, .semibold, width: 340, height: 36)
        gradientCard(20, 158, 362, 174)
        if freeExpiry {
            circleIcon("lock.fill", 38, 178, 42, background: NSColor.white.withAlphaComponent(0.65), foreground: violet, iconSize: 18)
            pill("PRO", 309, 176, 53, 25, background: NSColor.white.withAlphaComponent(0.7), foreground: violet, size: 9.5)
            text("Сроки и напоминания", 38, 233, 21, .bold, width: 300, height: 30)
            text("Спокойно следите за каждым экземпляром", 38, 267, 11.5, .medium, secondary, width: 295, height: 20)
            pill("Узнать о Pro", 38, 294, 111, 28, background: ink, foreground: .white, size: 10.5)
        } else {
            text("БЛИЖАЙШИЕ СРОКИ", 38, 177, 9.5, .bold, secondary, width: 190, height: 18, kern: 0.8)
            text("2 средства", 38, 201, 28, .bold, width: 195, height: 38)
            text("Срок годности скоро закончится", 38, 242, 11, .medium, secondary, width: 180, height: 34)
            pill("Посмотреть", 38, 286, 108, 30, background: ink, foreground: .white, size: 10.5)
            productBubble(.serum, 239, 178, 92, tint: sage)
            productBubble(.cream, 287, 235, 72, tint: blush, label: "Clinique")
        }
        shadowedCard(20, 348, 362, 137, 24)
        circleIcon("calendar", 38, 365, 40, background: lavender, foreground: violet, iconSize: 17)
        text("Записи на сегодня", 92, 370, 16, .semibold, width: 230, height: 25)
        icon("chevron.right", 348, 376, 11, secondary, weight: .semibold)
        text("Тестирую сыворотку celimax", 38, 421, 12, .medium, width: 305, height: 21)
        text("Добавить запись", 38, 452, 10.5, .semibold, violet, width: 130, height: 20)
        shadowedCard(20, 501, 362, 119, 24)
        text("Ближайший план", 38, 518, 14, .semibold, width: 200, height: 22)
        icon("chevron.right", 348, 522, 11, secondary, weight: .semibold)
        fill(38, 551, 49, 51, 15, lavender)
        text("12", 38, 557, 20, .bold, width: 49, height: 25, alignment: .center)
        text("ДЕК", 38, 581, 8.5, .bold, violet, width: 49, height: 15, alignment: .center, kern: 0.5)
        text("Съёмка для rhode", 101, 555, 13, .semibold, width: 220, height: 22)
        text("Публикация · контент готов", 101, 580, 10.5, .medium, secondary, width: 225, height: 20)
        gradientCard(20, 636, 362, 119, 24, colors: [color(0xF7F1F3), color(0xEEEAF8)])
        productBubble(.toner, 38, 653, 76, tint: sage)
        productBubble(.lipstick, 83, 664, 64, tint: blush, label: "Dior")
        text("Моя косметичка", 153, 660, 20, .bold, width: 180, height: 29)
        text("36 средств · 8 брендов", 153, 695, 11, .medium, secondary, width: 160, height: 20)
        text("Открыть", 153, 722, 10.5, .semibold, violet, width: 80, height: 18)
        circleIcon("chevron.right", 335, 674, 30, background: NSColor.white.withAlphaComponent(0.75), foreground: ink, iconSize: 12)
    }
}

func shelfScreen() -> NSImage {
    makeScreen(selectedTab: 1) {
        topBar(search: true)
        text("Моя\nполка", 22, 111, 36, .bold, width: 260, height: 87, lineSpacing: -2)
        plusButton()
        text("36 средств", 273, 184, 10.5, .medium, secondary, width: 90, height: 18, alignment: .right)
        text("Разделы", 22, 221, 11, .semibold, secondary, width: 180, height: 20)
        text("6 категорий", 256, 221, 10.5, .semibold, width: 106, height: 20, alignment: .right)
        let rows = [
            ("Уход для лица", "face.smiling", "14"),
            ("Макияж для лица", "paintpalette", "9"),
            ("Уход для тела", "figure.stand", "6"),
            ("Макияж для тела", "sparkles", "2"),
            ("Уход для волос", "comb", "4"),
            ("Макияж для волос", "wand.and.stars", "1")
        ]
        for (index, row) in rows.enumerated() {
            shelfRow(row.0, row.1, row.2, 248 + CGFloat(index) * 62)
        }
        gradientCard(20, 637, 362, 119, 24)
        icon("square.grid.2x2", 38, 654, 17, violet, weight: .medium)
        pill("Показать", 292, 651, 72, 27, background: NSColor.white.withAlphaComponent(0.75), foreground: ink, size: 9.5)
        text("Все средства", 38, 683, 20, .bold, width: 240, height: 29)
        text("Вся коллекция одним списком", 38, 716, 10.5, .medium, secondary, width: 205, height: 20)
        productBubble(.serum, 257, 700, 46, tint: sage)
        productBubble(.cream, 292, 700, 46, tint: blush, label: "Clinique")
        productBubble(.lipstick, 327, 700, 46, tint: blush, label: "Dior")
    }
}

func brandsScreen() -> NSImage {
    makeScreen(selectedTab: 2) {
        topBar()
        text("Бренды", 22, 113, 36, .bold, width: 270, height: 47)
        text("8 брендов · собрано из ваших средств", 22, 161, 10.5, .medium, secondary, width: 320, height: 20)
        searchField("", 194)
        text("A", 22, 254, 10, .bold, secondary, width: 20, height: 18)
        brandRow("Aesop", "2 средства", 275, kinds: [.tube, .cream], tints: [color(0xD9CBB6), color(0xE8DFC9)])
        text("B", 22, 345, 10, .bold, secondary, width: 20, height: 18)
        brandRow("Beauty of Joseon", "3 средства", 366, kinds: [.serum, .cream, .toner], tints: [color(0xE9DFCA), blush, sage])
        text("C", 22, 436, 10, .bold, secondary, width: 20, height: 18)
        brandRow("CeraVe", "2 средства", 457, kinds: [.tube, .cream], tints: [color(0xD8E6F1), color(0xD8E6F1)])
        brandRow("celimax", "3 средства", 524, kinds: [.serum, .toner, .serum])
        text("D", 22, 594, 10, .bold, secondary, width: 20, height: 18)
        brandRow("Dior", "2 средства", 615, kinds: [.lipstick, .compact], tints: [blush, color(0xE4C8D0)])
        text("R", 22, 685, 10, .bold, secondary, width: 20, height: 18)
        brandRow("rhode", "2 средства", 706, kinds: [.tube, .lipstick], tints: [color(0xE6DDD4), blush])
        let letters = ["A", "B", "C", "D", "R"]
        for (index, letter) in letters.enumerated() {
            text(letter, 374, 333 + CGFloat(index) * 27, 9.5, .semibold, violet, width: 12, height: 18, alignment: .center)
        }
    }
}

func brandSearchScreen() -> NSImage {
    makeScreen(selectedTab: 2) {
        topBar()
        text("Бренды", 22, 113, 36, .bold, width: 270, height: 47)
        text("Поиск по вашей коллекции", 22, 161, 10.5, .medium, secondary, width: 320, height: 20)
        searchField("celimax", 194)
        text("1 БРЕНД НАЙДЕН", 22, 263, 9.5, .bold, secondary, width: 220, height: 18, kern: 0.7)
        shadowedCard(20, 294, 362, 122, 23)
        productBubble(.serum, 37, 315, 72, tint: sage)
        productBubble(.toner, 86, 320, 62, tint: sage)
        text("celimax", 165, 317, 21, .bold, width: 170, height: 30)
        text("3 средства · 1 подарок", 165, 352, 11, .medium, secondary, width: 170, height: 20)
        text("Открыть бренд", 165, 380, 10.5, .semibold, violet, width: 130, height: 20)
        circleIcon("chevron.right", 337, 340, 28, background: lavender, foreground: violet, iconSize: 11)
        text("Названия можно вводить в любом регистре:", 22, 447, 11, .medium, secondary, width: 340, height: 20)
        text("celimax, Celimax или CELIMAX", 22, 474, 14, .semibold, width: 340, height: 25)
    }
}

func brandDetailScreen() -> NSImage {
    makeScreen(selectedTab: 2) {
        topBar(back: true)
        text("celimax", 22, 112, 36, .bold, width: 260, height: 47)
        text("3 средства", 22, 160, 11, .medium, secondary, width: 200, height: 20)
        gradientCard(20, 194, 362, 139, 24, colors: [color(0xEEF1E7), color(0xF4EAF2)])
        text("CELIMAX", 38, 212, 9, .bold, secondary, width: 140, height: 18, kern: 1.2)
        text("Уход, который\nлегко найти", 38, 241, 20, .bold, width: 180, height: 54, lineSpacing: 0)
        pill("1 подарок", 38, 298, 82, 25, background: NSColor.white.withAlphaComponent(0.72), foreground: violet, size: 9.5, symbol: "gift.fill")
        product(.serum, 225, 207, 66, 113, tint: sage)
        product(.toner, 288, 213, 58, 106, tint: color(0xE6E9D7))
        text("Все средства", 22, 356, 14, .semibold, width: 200, height: 23)
        text("3 независимые карточки", 187, 358, 10, .medium, secondary, width: 176, height: 20, alignment: .right)
        productCard(20, 389, 177, 220, kind: .serum, tint: sage, brand: "celimax", name: "Noni Ampoule", state: "Использую", gift: true)
        productCard(205, 389, 177, 220, kind: .serum, tint: sage, brand: "celimax", name: "Noni Ampoule", state: "Ждёт теста")
        shadowedCard(20, 624, 362, 105, 22)
        productBubble(.toner, 34, 638, 77, tint: color(0xE6E9D7))
        text("Noni Toner", 127, 642, 14, .semibold, width: 190, height: 23)
        text("Запас · не вскрыт", 127, 670, 10.5, .medium, secondary, width: 190, height: 20)
        pill("Свой срок", 127, 696, 76, 23, background: faint, foreground: ink, size: 9)
        icon("chevron.right", 348, 670, 11, secondary, weight: .semibold)
        icon("shippingbox", 24, 749, 14, secondary, weight: .medium)
        text("Получения и сотрудничества", 48, 746, 11, .semibold, secondary, width: 250, height: 20)
        icon("chevron.right", 354, 751, 10, secondary, weight: .semibold)
    }
}

func favoritesScreen() -> NSImage {
    makeScreen(selectedTab: 3) {
        topBar(search: true)
        text("Избранное", 22, 113, 35, .bold, width: 300, height: 47)
        text("12 любимых средств", 22, 162, 11, .medium, secondary, width: 240, height: 20)
        productCard(20, 205, 177, 220, kind: .serum, tint: sage, brand: "celimax", name: "Noni Ampoule", state: "Использую", favorite: true)
        productCard(205, 205, 177, 220, kind: .lipstick, tint: blush, brand: "Dior", name: "Lip Glow", state: "Любимое", favorite: true)
        productCard(20, 447, 177, 220, kind: .cream, tint: color(0xE4DCEC), brand: "Clinique", name: "Moisture Surge", state: "Использую", favorite: true)
        productCard(205, 447, 177, 220, kind: .tube, tint: color(0xE6DDD4), brand: "rhode", name: "Peptide Lip", state: "Любимое", favorite: true)
        text("Только средства, к которым хочется возвращаться", 42, 703, 11, .medium, secondary, width: 318, height: 38, alignment: .center, lineSpacing: 2)
    }
}

func productDetailScreen() -> NSImage {
    makeScreen(selectedTab: nil) {
        topBar(back: true, notifications: false, avatar: false, more: true)
        gradientCard(20, 105, 362, 250, 28, colors: [color(0xF0F3E8), color(0xF2E7F0)])
        pill("ПОДАРОК", 38, 123, 91, 27, background: NSColor.white.withAlphaComponent(0.8), foreground: violet, size: 9, symbol: "gift.fill")
        circleIcon("heart", 330, 122, 32, background: NSColor.white.withAlphaComponent(0.72), foreground: orchid, iconSize: 15)
        product(.serum, 139, 129, 124, 207, tint: sage)
        text("CELIMAX", 22, 376, 10, .bold, violet, width: 200, height: 19, kern: 1.1)
        text("Noni Energy Ampoule", 22, 403, 27, .bold, width: 360, height: 38)
        pill("Использую", 22, 450, 91, 26, background: lavender, foreground: violet, size: 10)
        shadowedCard(20, 491, 362, 60, 20)
        circleIcon("gift", 34, 504, 34, background: lavender, foreground: violet, iconSize: 15)
        text("Подарок от бренда", 80, 502, 12.5, .semibold, width: 240, height: 22)
        text("Без обязательств по сотрудничеству", 80, 526, 10, .medium, secondary, width: 255, height: 19)
        shadowedCard(20, 565, 362, 119, 22)
        text("Сроки этого экземпляра", 36, 580, 13, .semibold, width: 260, height: 22)
        icon("calendar", 323, 581, 16, violet, weight: .medium)
        text("ВСКРЫТА", 36, 616, 8.5, .bold, secondary, width: 120, height: 16, kern: 0.6)
        text("1 декабря 2026", 36, 638, 12, .semibold, width: 145, height: 22)
        text("ГОДНА ДО", 211, 616, 8.5, .bold, secondary, width: 120, height: 16, kern: 0.6)
        text("1 июня 2027", 211, 638, 12, .semibold, width: 145, height: 22)
        shadowedCard(20, 698, 362, 69, 20)
        productBubble(.serum, 32, 707, 50, tint: sage)
        text("Другой такой же экземпляр", 94, 708, 12, .semibold, width: 235, height: 21)
        text("Не вскрыт · даты и заметки свои", 94, 733, 9.5, .medium, secondary, width: 235, height: 18)
        icon("chevron.right", 348, 726, 11, secondary, weight: .semibold)
        fill(20, 786, 362, 45, 22.5, ink)
        icon("square.on.square", 94, 800, 16, .white, weight: .medium)
        text("Дублировать карточку", 119, 798, 12, .semibold, .white, width: 205, height: 22)
    }
}

func proCategoriesScreen() -> NSImage {
    makeScreen(selectedTab: 1) {
        topBar(search: true)
        text("Моя полка", 22, 113, 35, .bold, width: 260, height: 47)
        pill("PRO", 305, 120, 58, 26, background: lavender, foreground: violet, size: 10)
        text("Разделы настроены под вас", 22, 162, 11, .medium, secondary, width: 280, height: 20)
        text("МОИ РАЗДЕЛЫ", 22, 211, 9.5, .bold, secondary, width: 190, height: 18, kern: 0.8)
        shelfRow("Парфюм", "sparkles", "5", 238)
        shelfRow("Процедуры", "calendar.badge.clock", "3", 300)
        shelfRow("Дорожная косметичка", "suitcase", "8", 362)
        icon("plus", 24, 446, 16, violet, weight: .semibold)
        text("Новый раздел", 59, 441, 13, .semibold, violet, width: 220, height: 25)
        text("СТАНДАРТНЫЕ", 22, 500, 9.5, .bold, secondary, width: 190, height: 18, kern: 0.8)
        shelfRow("Уход для лица", "face.smiling", "14", 527)
        shelfRow("Макияж для лица", "paintpalette", "9", 589)
        shelfRow("Все стандартные разделы", "square.grid.2x2", "6", 651)
        fill(20, 727, 362, 39, 16, lavender.withAlphaComponent(0.7))
        icon("checkmark.circle", 34, 738, 14, violet, weight: .medium)
        text("Без Pro свои разделы останутся для просмотра", 57, 737, 9.5, .medium, violet, width: 305, height: 19)
    }
}

func badgeStack(_ x: CGFloat, _ y: CGFloat, review: Bool = true, custom: String? = nil) {
    let symbols = ["sparkles", "heart.fill", "gift.fill", "video.fill"]
    let colors = [violet, orchid, violet, ink]
    for index in 0..<(review ? 4 : 3) {
        circleIcon(symbols[index], x, y + CGFloat(index) * 38, 29, background: NSColor.white.withAlphaComponent(0.88), foreground: colors[index], iconSize: 13)
    }
    if let custom {
        circleIcon(custom, x, y + (review ? 152 : 114), 29, background: lavender, foreground: violet, iconSize: 13)
    }
}

func metricRow(_ title: String, _ value: Int, _ y: CGFloat, negative: Bool = false) {
    text(title, 38, y, 12, .medium, width: 205, height: 22)
    for index in 1...5 {
        let isFilled = index <= value
        let dotColor = isFilled ? (negative ? orchid : violet) : faint
        ellipse(252 + CGFloat(index - 1) * 22, y + 4, 11, 11, dotColor)
    }
    text("\(value)", 363, y - 1, 10, .semibold, secondary, width: 15, height: 20, alignment: .right)
}

func formField(_ label: String, _ value: String, _ y: CGFloat, placeholder: Bool = false, chevron: Bool = false, height: CGFloat = 77) {
    text(label.uppercased(), 24, y, 9, .bold, secondary, width: 330, height: 17, kern: 0.6)
    fill(20, y + 23, 362, height - 23, 18, NSColor.white.withAlphaComponent(0.83))
    roundedPath(20, y + 23, 362, height - 23, 18).setStroke(NSColor.white, 0.8)
    text(value, 38, y + 39, 13, .medium, placeholder ? secondary : ink, width: 295, height: 23)
    if chevron {
        icon("chevron.right", 349, y + 43, 11, secondary, weight: .semibold)
    }
}

func toggle(_ x: CGFloat, _ y: CGFloat, _ isOn: Bool) {
    fill(x, y, 42, 25, 12.5, isOn ? violet : faint)
    ellipse(x + (isOn ? 19 : 3), y + 3, 19, 19, .white)
}

func directoryBrandRow(_ name: String, _ count: String, _ y: CGFloat) {
    text(name, 38, y + 12, 15, .semibold, width: 210, height: 24)
    text(count, 225, y + 14, 10.5, .medium, secondary, width: 100, height: 21, alignment: .right)
    icon("chevron.right", 349, y + 18, 11, secondary, weight: .semibold)
    rowSeparator(y + 54, start: 38, end: 348)
}

func productListRow(_ name: String, _ status: String, _ y: CGFloat, kind: ProductKind, badges: [String]) {
    productBubble(kind, 28, y + 10, 70, tint: sage)
    text(name, 114, y + 16, 14, .semibold, width: 180, height: 23)
    text(status, 114, y + 44, 10.5, .medium, secondary, width: 175, height: 20)
    for (index, symbol) in badges.enumerated() {
        icon(symbol, 340, y + 10 + CGFloat(index) * 23, 13, symbol == "heart.fill" ? orchid : violet, weight: .medium)
    }
    rowSeparator(y + 96, start: 114, end: 350)
}

func chartRow(_ name: String, _ brand: String, _ score: Double, _ y: CGFloat, maximum: Double = 5) {
    text(name, 38, y, 12, .semibold, width: 235, height: 21)
    text(brand, 38, y + 23, 9.5, .medium, secondary, width: 170, height: 18)
    text(String(format: "%.1f", score).replacingOccurrences(of: ".", with: ","), 308, y + 5, 13, .bold, ink, width: 48, height: 23, alignment: .right)
    fill(38, y + 51, 318, 8, 4, faint)
    fill(38, y + 51, 318 * CGFloat(score / maximum), 8, 4, violet)
}

func detailedProductScreen() -> NSImage {
    makeScreen(selectedTab: nil) {
        topBar(back: true, notifications: false, avatar: false, more: true)
        gradientCard(20, 105, 362, 218, 27, colors: [color(0xF0F3E8), color(0xF2E7F0)])
        product(.serum, 55, 119, 115, 190, tint: sage)
        badgeStack(329, 122, custom: "suitcase")
        text("CELIMAX", 22, 343, 9.5, .bold, violet, width: 200, height: 18, kern: 1.1)
        text("Noni Energy Ampoule", 22, 368, 26, .bold, width: 360, height: 36)
        pill("Тестирую", 22, 411, 87, 26, background: lavender, foreground: violet, size: 10)
        shadowedCard(20, 453, 362, 52, 19)
        icon("mappin", 37, 470, 16, violet, weight: .medium)
        text("Где лежит", 66, 461, 9, .medium, secondary, width: 100, height: 17)
        text("Ванная · верхняя полка", 66, 479, 11.5, .semibold, width: 260, height: 20)
        shadowedCard(20, 517, 362, 85, 20)
        text("Мой комментарий", 36, 531, 10, .semibold, secondary, width: 220, height: 19)
        text("После недели кожа спокойнее, не липнет.", 36, 558, 11.5, .medium, width: 310, height: 34)
        shadowedCard(20, 614, 362, 151, 22)
        text("Показатели · шкала 1–5", 36, 628, 10, .semibold, secondary, width: 240, height: 19)
        metricRow("Увлажнение", 4, 657)
        metricRow("Питание", 3, 692)
        metricRow("Комфорт", 5, 727)
        fill(20, 785, 174, 43, 21.5, ink)
        icon("square.on.square", 37, 798, 15, .white, weight: .medium)
        text("Дублировать", 61, 797, 11, .semibold, .white, width: 115, height: 21)
        fill(208, 785, 174, 43, 21.5, blush)
        icon("hand.thumbsdown", 225, 798, 15, orchid, weight: .medium)
        text("Не понравилось", 249, 797, 10.5, .semibold, orchid, width: 120, height: 21)
    }
}

func badgeExplanationScreen() -> NSImage {
    makeScreen(selectedTab: nil) {
        topBar(back: true, notifications: false, avatar: false, more: true)
        gradientCard(20, 105, 362, 220, 27)
        product(.serum, 55, 121, 110, 185, tint: sage)
        badgeStack(329, 122)
        text("Noni Energy Ampoule", 22, 345, 25, .bold, width: 350, height: 35)
        fill(0, 0, 402, 858, 0, ink.withAlphaComponent(0.15))
        shadowedCard(40, 258, 322, 286, 28)
        circleIcon("gift.fill", 166, 280, 70, background: lavender, foreground: violet, iconSize: 28)
        text("Подарок от бренда", 61, 370, 20, .bold, width: 280, height: 29, alignment: .center)
        text("Средство получено от бренда.\nЗначок можно снять в любой момент.", 69, 410, 11, .medium, secondary, width: 264, height: 48, alignment: .center, lineSpacing: 2)
        fill(63, 470, 276, 39, 19.5, ink)
        text("Снять значок", 78, 479, 11.5, .semibold, .white, width: 246, height: 22, alignment: .center)
        text("Оставить", 80, 517, 10.5, .semibold, violet, width: 242, height: 20, alignment: .center)
        shadowedCard(20, 584, 362, 86, 21)
        icon("heart.fill", 38, 603, 18, orchid, weight: .medium)
        text("Любимое", 72, 596, 13, .semibold, width: 220, height: 23)
        text("Ставится и снимается одним касанием", 72, 625, 10.5, .medium, secondary, width: 270, height: 21)
        shadowedCard(20, 685, 362, 86, 21)
        icon("video.fill", 38, 704, 18, violet, weight: .medium)
        text("Сделать обзор", 72, 697, 13, .semibold, width: 220, height: 23)
        text("При нажатии — пояснение и снятие значка", 72, 726, 10.5, .medium, secondary, width: 280, height: 21)
    }
}

func customBadgesScreen() -> NSImage {
    makeScreen(selectedTab: nil) {
        topBar(back: true, notifications: false, avatar: false)
        text("Свои значки", 22, 113, 34, .bold, width: 280, height: 46)
        pill("PRO", 317, 120, 48, 25, background: lavender, foreground: violet, size: 9.5)
        text("2 из 3 · встроенные значки не входят в лимит", 22, 163, 10.5, .medium, secondary, width: 340, height: 20)
        gradientCard(20, 204, 362, 126, 24)
        text("До трёх личных признаков", 38, 224, 18, .bold, width: 300, height: 28)
        text("Для ваших правил ухода и привычек", 38, 258, 10.5, .medium, secondary, width: 290, height: 20)
        circleIcon("suitcase", 47, 288, 28, background: NSColor.white.withAlphaComponent(0.8), foreground: violet, iconSize: 13)
        circleIcon("sun.max", 86, 288, 28, background: NSColor.white.withAlphaComponent(0.8), foreground: violet, iconSize: 13)
        circleIcon("plus", 125, 288, 28, background: NSColor.white.withAlphaComponent(0.8), foreground: violet, iconSize: 13)
        shadowedCard(20, 356, 362, 79, 20)
        circleIcon("suitcase", 35, 375, 38, background: lavender, foreground: violet, iconSize: 16)
        text("Взять в поездку", 88, 373, 13, .semibold, width: 200, height: 23)
        text("Пользовательский значок", 88, 399, 9.5, .medium, secondary, width: 200, height: 18)
        toggle(320, 382, true)
        shadowedCard(20, 449, 362, 79, 20)
        circleIcon("sun.max", 35, 468, 38, background: lavender, foreground: violet, iconSize: 16)
        text("Работает летом", 88, 466, 13, .semibold, width: 200, height: 23)
        text("Пользовательский значок", 88, 492, 9.5, .medium, secondary, width: 200, height: 18)
        toggle(320, 475, true)
        fill(20, 543, 362, 72, 20, NSColor.white.withAlphaComponent(0.72))
        icon("plus", 38, 568, 17, violet, weight: .semibold)
        text("Добавить третий значок", 72, 560, 13, .semibold, violet, width: 230, height: 23)
        text("Останется 1 из 3", 72, 586, 9.5, .medium, secondary, width: 200, height: 18)
        text("После отключения Pro свои значки остаются видны.", 42, 662, 10.5, .medium, secondary, width: 318, height: 40, alignment: .center, lineSpacing: 2)
    }
}

func addProductFlowScreen() -> NSImage {
    makeScreen(selectedTab: nil) {
        topBar(back: true, notifications: false, avatar: false)
        text("Новое средство", 22, 111, 32, .bold, width: 340, height: 43)
        text("Для создания достаточно названия", 22, 157, 11, .medium, secondary, width: 320, height: 20)
        formField("Название · обязательно", "Noni Energy Ampoule", 198)
        formField("Бренд · необязательно", "celimax", 286, chevron: true)
        formField("Раздел и категория", "Выбрать позже", 374, placeholder: true, chevron: true)
        formField("Где лежит", "Ванная · верхняя полка", 462)
        formField("Комментарий", "Можно добавить в любой момент", 550, placeholder: true, height: 91)
        text("Статус, значки, показатели и сроки заполняются по желанию.", 38, 668, 10, .medium, secondary, width: 326, height: 38, alignment: .center, lineSpacing: 2)
        fill(20, 759, 362, 46, 23, ink)
        text("Создать карточку", 45, 771, 12, .semibold, .white, width: 312, height: 24, alignment: .center)
    }
}

func brandPickerScreen() -> NSImage {
    makeScreen(selectedTab: nil) {
        topBar(back: true, notifications: false, avatar: false)
        text("Выбор бренда", 22, 111, 32, .bold, width: 340, height: 43)
        text("Можно оставить поле пустым", 22, 157, 11, .medium, secondary, width: 320, height: 20)
        searchField("celi", 198)
        text("ПОДСКАЗКИ ПО МЕРЕ ВВОДА", 22, 267, 9, .bold, secondary, width: 260, height: 18, kern: 0.7)
        shadowedCard(20, 298, 362, 76, 20)
        text("celimax", 40, 313, 16, .semibold, width: 230, height: 25)
        text("Бренд из справочника", 40, 341, 10, .medium, secondary, width: 230, height: 18)
        icon("checkmark", 344, 326, 15, violet, weight: .semibold)
        fill(20, 394, 362, 82, 20, lavender.withAlphaComponent(0.72))
        circleIcon("plus", 36, 414, 40, background: NSColor.white.withAlphaComponent(0.75), foreground: violet, iconSize: 17)
        text("Добавить свой бренд", 91, 408, 14, .semibold, violet, width: 210, height: 24)
        text("Если его нет в справочнике", 91, 437, 10, .medium, secondary, width: 210, height: 18)
        pill("Бесплатно", 288, 419, 76, 25, background: NSColor.white.withAlphaComponent(0.8), foreground: violet, size: 9)
        fill(20, 496, 362, 62, 19, NSColor.white.withAlphaComponent(0.78))
        text("Без бренда", 40, 515, 13, .semibold, width: 230, height: 23)
        icon("chevron.right", 348, 521, 11, secondary, weight: .semibold)
        text("Справочник заранее наполнен брендами. Свой бренд появится в подсказках рядом с остальными.", 38, 610, 10.5, .medium, secondary, width: 326, height: 57, alignment: .center, lineSpacing: 2)
        fill(20, 759, 362, 46, 23, ink)
        text("Готово", 45, 771, 12, .semibold, .white, width: 312, height: 24, alignment: .center)
    }
}

func brandDirectoryScreen() -> NSImage {
    makeScreen(selectedTab: 2) {
        topBar()
        text("Бренды", 22, 112, 36, .bold, width: 270, height: 47)
        plusButton(115)
        text("Справочник брендов и ваша коллекция", 22, 161, 10.5, .medium, secondary, width: 340, height: 20)
        searchField("", 198)
        text("A", 22, 254, 10, .bold, secondary, width: 20, height: 18)
        directoryBrandRow("Aesop", "2 средства", 274)
        text("B", 22, 333, 10, .bold, secondary, width: 20, height: 18)
        directoryBrandRow("Beauty of Joseon", "3 средства", 353)
        text("C", 22, 412, 10, .bold, secondary, width: 20, height: 18)
        directoryBrandRow("CeraVe", "2 средства", 432)
        directoryBrandRow("celimax", "3 средства", 488)
        text("D", 22, 547, 10, .bold, secondary, width: 20, height: 18)
        directoryBrandRow("Dior", "2 средства", 567)
        text("R", 22, 626, 10, .bold, secondary, width: 20, height: 18)
        directoryBrandRow("rhode", "2 средства", 646)
        fill(20, 720, 362, 43, 18, lavender.withAlphaComponent(0.65))
        icon("plus", 36, 733, 15, violet, weight: .semibold)
        text("Добавить свой бренд · бесплатно", 64, 731, 11, .semibold, violet, width: 260, height: 22)
        let letters = ["A", "B", "C", "D", "R"]
        for (index, letter) in letters.enumerated() {
            text(letter, 374, 330 + CGFloat(index) * 27, 9.5, .semibold, violet, width: 12, height: 18, alignment: .center)
        }
    }
}

func directoryBrandDetailScreen() -> NSImage {
    makeScreen(selectedTab: 2) {
        topBar(back: true)
        text("celimax", 22, 112, 36, .bold, width: 270, height: 47)
        plusButton(115)
        text("3 средства в вашей коллекции", 22, 161, 11, .medium, secondary, width: 300, height: 20)
        gradientCard(20, 198, 362, 111, 23, colors: [color(0xF0F3E8), color(0xF2EAF5)])
        circleIcon("plus", 38, 218, 39, background: ink, foreground: .white, iconSize: 17)
        text("Новое средство", 94, 215, 17, .bold, width: 220, height: 27)
        text("celimax подставится автоматически", 94, 248, 10.5, .medium, secondary, width: 230, height: 20)
        text("Остальные поля можно не заполнять", 38, 278, 9.5, .medium, secondary, width: 310, height: 18)
        text("ВАШИ СРЕДСТВА", 22, 337, 9.5, .bold, secondary, width: 220, height: 18, kern: 0.7)
        productListRow("Noni Energy Ampoule", "Тестирую · свой экземпляр", 365, kind: .serum, badges: ["sparkles", "heart.fill", "gift.fill", "video.fill"])
        productListRow("Noni Energy Ampoule", "Закрыто · второй экземпляр", 467, kind: .serum, badges: ["sparkles"])
        productListRow("Noni Toner", "Постоянный уход", 569, kind: .toner, badges: ["heart.fill"])
        fill(20, 702, 362, 56, 20, NSColor.white.withAlphaComponent(0.76))
        icon("shippingbox", 37, 721, 16, secondary, weight: .medium)
        text("Получения и сотрудничества", 68, 718, 11.5, .semibold, secondary, width: 250, height: 22)
        icon("chevron.right", 349, 724, 11, secondary, weight: .semibold)
    }
}

func metricsScreen() -> NSImage {
    makeScreen(selectedTab: nil) {
        topBar(back: true, notifications: false, avatar: false)
        text("Показатели", 22, 111, 34, .bold, width: 320, height: 45)
        text("Сыворотка · уход для лица · шкала 1–5", 22, 158, 10.5, .medium, secondary, width: 340, height: 20)
        shadowedCard(20, 197, 362, 271, 23)
        metricRow("Увлажнение", 4, 222)
        metricRow("Питание", 3, 270)
        metricRow("Комфорт", 5, 318)
        metricRow("Стянутость", 1, 366, negative: true)
        text("Для стянутости меньше — лучше", 38, 424, 9.5, .medium, secondary, width: 300, height: 18)
        shadowedCard(20, 486, 362, 76, 20)
        circleIcon("hand.thumbsdown", 36, 505, 38, background: blush, foreground: orchid, iconSize: 16)
        text("Не понравилось", 90, 501, 13, .semibold, width: 200, height: 23)
        text("Отдельная отметка, независимо от баллов", 90, 524, 9.5, .medium, secondary, width: 200, height: 32, lineSpacing: 1)
        toggle(320, 511, false)
        text("ПОКАЗАТЕЛИ ЗАВИСЯТ ОТ КАТЕГОРИИ", 22, 593, 9, .bold, secondary, width: 330, height: 18, kern: 0.5)
        gradientCard(20, 624, 362, 115, 22, colors: [color(0xF6F1F4), color(0xECE8F7)])
        text("Очищение", 38, 641, 12, .semibold, width: 150, height: 21)
        text("Очищение · увлажнение · стянутость", 38, 666, 9.5, .medium, secondary, width: 310, height: 18)
        text("Тональный крем", 38, 695, 12, .semibold, width: 180, height: 21)
        text("Плотность · перекрытие · стойкость", 38, 720, 9.5, .medium, secondary, width: 310, height: 18)
        fill(20, 774, 362, 45, 22.5, ink)
        text("Сохранить оценки", 45, 786, 12, .semibold, .white, width: 312, height: 23, alignment: .center)
    }
}

func chartsScreen() -> NSImage {
    makeScreen(selectedTab: nil) {
        topBar(back: true, notifications: false, avatar: false)
        text("Лучшие средства", 22, 111, 32, .bold, width: 350, height: 43)
        text("Сыворотки · по вашим оценкам", 22, 157, 11, .medium, secondary, width: 330, height: 20)
        fill(20, 197, 362, 59, 20, lavender.withAlphaComponent(0.72))
        icon("chart.bar.fill", 38, 216, 18, violet, weight: .medium)
        text("Показатель", 70, 207, 9, .medium, secondary, width: 130, height: 17)
        text("Увлажнение", 70, 226, 12.5, .semibold, violet, width: 200, height: 21)
        icon("chevron.down", 345, 221, 12, violet, weight: .semibold)
        shadowedCard(20, 277, 362, 442, 24)
        text("РЕЙТИНГ", 38, 297, 9, .bold, secondary, width: 160, height: 17, kern: 0.7)
        text("5 БАЛЛОВ", 270, 297, 9, .bold, secondary, width: 86, height: 17, alignment: .right, kern: 0.5)
        chartRow("Noni Energy Ampoule", "celimax", 4.8, 332)
        chartRow("Advanced Snail 96", "COSRX", 4.5, 423)
        chartRow("Hydrating Serum", "CeraVe", 4.1, 514)
        chartRow("Hyalu B5", "La Roche-Posay", 3.7, 605)
        gradientCard(20, 739, 362, 78, 21, colors: [color(0xF4EFF5), color(0xECE8F7)])
        icon("arrow.up.arrow.down", 38, 764, 16, violet, weight: .medium)
        text("Для стянутости рейтинг строится наоборот:", 68, 751, 10, .semibold, violet, width: 285, height: 20)
        text("выше оказываются средства с меньшим баллом.", 68, 776, 9.5, .medium, secondary, width: 280, height: 20)
    }
}

func makeScreen(selectedTab: Int?, content: () -> Void) -> NSImage {
    let result = makeBitmap(width: phoneWidth, height: phoneHeight, scale: 3) {
        NSGraphicsContext.saveGraphicsState()
        roundedPath(0, 0, phoneWidth, phoneHeight, 54).addClip()
        appBackground()
        statusBar()
        content()
        if let selectedTab {
            tabBar(selectedTab)
        } else {
            homeIndicator()
        }
        roundedPath(2, 2, phoneWidth - 4, phoneHeight - 4, 53).setStroke(NSColor.black, 4)
        NSGraphicsContext.restoreGraphicsState()
    }
    return result.image
}

func makeBitmap(width: CGFloat, height: CGFloat, scale: CGFloat, drawing: () -> Void) -> (image: NSImage, png: Data) {
    let previousWidth = canvasWidth
    let previousHeight = canvasHeight
    canvasWidth = width
    canvasHeight = height
    let pixelsWide = Int(width * scale)
    let pixelsHigh = Int(height * scale)
    let representation = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelsWide,
        pixelsHigh: pixelsHigh,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: representation)!
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    context.cgContext.scaleBy(x: scale, y: scale)
    drawing()
    NSGraphicsContext.restoreGraphicsState()
    let image = NSImage(size: NSSize(width: width, height: height))
    image.addRepresentation(representation)
    let png = representation.representation(using: .png, properties: [:])!
    canvasWidth = previousWidth
    canvasHeight = previousHeight
    return (image, png)
}

let screens: [(russian: String, english: String, image: NSImage)] = [
    ("63-Карточка-стиль-52.png", "63-product-card-style-52.png", detailedProductScreen()),
    ("64-Значки-стиль-52.png", "64-badges-style-52.png", badgeExplanationScreen()),
    ("65-Pro-значки-стиль-52.png", "65-pro-badges-style-52.png", customBadgesScreen()),
    ("66-Создание-карточки-стиль-52.png", "66-add-product-style-52.png", addProductFlowScreen()),
    ("67-Выбор-бренда-стиль-52.png", "67-brand-picker-style-52.png", brandPickerScreen()),
    ("68-Бренды-без-картинок-стиль-52.png", "68-brands-directory-style-52.png", brandDirectoryScreen()),
    ("69-Бренд-создание-средства-стиль-52.png", "69-brand-products-style-52.png", directoryBrandDetailScreen()),
    ("70-Показатели-стиль-52.png", "70-category-metrics-style-52.png", metricsScreen()),
    ("71-Лучшие-средства-стиль-52.png", "71-best-products-style-52.png", chartsScreen())
]

let designDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let mockupsDirectory = designDirectory.appendingPathComponent("Mockups", isDirectory: true)
let desktopDirectory = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Desktop", isDirectory: true)
    .appendingPathComponent("Douceur-макеты", isDirectory: true)

try FileManager.default.createDirectory(at: mockupsDirectory, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: desktopDirectory, withIntermediateDirectories: true)

for screen in screens {
    let png = screen.image.representations.compactMap { ($0 as? NSBitmapImageRep)?.representation(using: .png, properties: [:]) }.first!
    try png.write(to: desktopDirectory.appendingPathComponent(screen.russian))
    try png.write(to: mockupsDirectory.appendingPathComponent(screen.english))
}

let overview = makeBitmap(width: 800, height: 1660, scale: 3) {
    fill(0, 0, 800, 1660, 0, color(0xF5F3F6))
    text("DOUCEUR · КАРТОЧКА И СПРАВОЧНИКИ", 30, 30, 21, .bold, ink, width: 740, height: 36, alignment: .center, kern: 1.2)
    text("Визуальный стиль 52 · значки справа · показатели 1–5 · бренды без картинок", 55, 70, 10.5, .medium, secondary, width: 690, height: 20, alignment: .center)
    let captions = [
        ("01 · КАРТОЧКА", "Комментарий, место, показатели и значки"),
        ("02 · ЗНАЧКИ", "Пояснение и снятие только там, где нужно"),
        ("03 · PRO-ЗНАЧКИ", "До трёх своих признаков"),
        ("04 · СОЗДАНИЕ", "Обязательно только название"),
        ("05 · ВЫБОР БРЕНДА", "Подсказки и бесплатное добавление своего"),
        ("06 · БРЕНДЫ", "Справочник без логотипов и фотографий"),
        ("07 · ДЕТАЛКА БРЕНДА", "Средства и создание с автозаполнением"),
        ("08 · ПОКАЗАТЕЛИ", "Свой набор для каждой категории"),
        ("09 · ЛУЧШИЕ СРЕДСТВА", "Графики по оценкам пользователя")
    ]
    let xs: [CGFloat] = [75, 305, 535]
    let ys: [CGFloat] = [137, 637, 1137]
    for (index, screen) in screens.enumerated() {
        let column = index % 3
        let row = index / 3
        let x = xs[column]
        let y = ys[row]
        text(captions[index].0, x, y - 24, 9, .bold, secondary, width: 190, height: 17, kern: 0.8)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.12)
        shadow.shadowBlurRadius = 12
        shadow.shadowOffset = NSSize(width: 0, height: -5)
        shadow.set()
        roundedPath(x, y, 190, 413, 27).setFill(.white)
        NSGraphicsContext.restoreGraphicsState()
        screen.image.draw(in: rect(x, y, 190, 413), from: .zero, operation: .sourceOver, fraction: 1)
        text(captions[index].1, x, y + 423, 8.5, .medium, secondary, width: 190, height: 35, alignment: .center, lineSpacing: 1)
    }
    text("Основной визуальный базис — 52 · «Избранное» переименовано в «Любимое» · Код приложения пока не изменён", 60, 1625, 8.5, .medium, secondary, width: 680, height: 18, alignment: .center)
}

try overview.png.write(to: desktopDirectory.appendingPathComponent("72-Обзор-карточки-и-справочников-стиль-52.png"))
try overview.png.write(to: mockupsDirectory.appendingPathComponent("72-card-directories-style-52-overview.png"))

print("Created \(screens.count) screens and 72-Обзор-карточки-и-справочников-стиль-52.png")
print(desktopDirectory.path)
