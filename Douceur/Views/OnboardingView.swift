import SwiftUI

/// Три коротких экрана при первом запуске. Показываются один раз; можно пропустить.
/// Вместо картинок — живые кусочки интерфейса из компонентов Bloom.
struct OnboardingView: View {
    var onFinish: () -> Void
    @State private var page = 0

    private struct Page {
        let title: String
        let text: String
    }

    private let pages: [Page] = [
        Page(title: "Вся косметика\nна одной полке",
             text: "Уход и косметичка — всё под рукой. Для карточки хватит названия, остальное добавите потом."),
        Page(title: "Знакомьтесь, это Спун",
             text: "Он присматривает за вашей полкой: тихо напомнит, когда что-то пора допользовать, и пожелает доброго утра."),
        Page(title: "Сроки под присмотром",
             text: "Укажите дату вскрытия и срок. Douceur посчитает, сколько осталось, и напомнит заранее."),
        Page(title: "Любимое всегда под рукой",
             text: "Отмечайте, чем пользовались сегодня, сохраняйте оттенки и собирайте любимые бренды.")
    ]

    var body: some View {
        ZStack {
            BloomBackground()
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Пропустить") { finish() }
                        .font(.app(size: 15, weight: .medium))
                        .foregroundStyle(Color.bloomMuted)
                        .frame(minHeight: 44)
                        .opacity(page == pages.count - 1 ? 0 : 1)
                        .accessibilityHidden(page == pages.count - 1)
                }
                .padding(.horizontal, 24)

                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { index in
                        VStack(spacing: 0) {
                            illustration(index)
                                .frame(maxWidth: .infinity)
                                .frame(height: 360)
                                .padding(.horizontal, 32)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 12) {
                                Text(pages[index].title)
                                    .font(.app(size: 32, weight: .medium))
                                    .foregroundStyle(Color.bloomInk)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityAddTraits(.isHeader)
                                Text(pages[index].text)
                                    .font(.app(size: 16))
                                    .foregroundStyle(Color.bloomMuted)
                                    .lineSpacing(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 28)
                            .padding(.top, 28)
                            Spacer(minLength: 0)
                        }
                        .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 6) {
                    ForEach(pages.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == page ? Color.bloomInk : Color.bloomInk.opacity(0.15))
                            .frame(width: index == page ? 22 : 7, height: 7)
                    }
                }
                .padding(.bottom, 22)
                .animation(.spring(response: 0.35, dampingFraction: 0.8), value: page)
                .accessibilityHidden(true)

                Button {
                    if page < pages.count - 1 {
                        Haptics.soft()
                        withAnimation { page += 1 }
                    } else {
                        finish()
                    }
                } label: {
                    Text(page < pages.count - 1 ? "Дальше" : "Начать")
                }
                .buttonStyle(BloomPrimaryButtonStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
            }
        }
        .onAppear {
            // Только для проверки в симуляторе: `-onboarding-page 0|1|2`.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-onboarding-page"), i + 1 < args.count, let p = Int(args[i + 1]) {
                page = min(max(p, 0), pages.count - 1)
            }
        }
    }

    @ViewBuilder private func illustration(_ index: Int) -> some View {
        switch index {
        case 0: OnboardingShelfMock()
        case 1: OnboardingSpoonMock()
        case 2: OnboardingExpiryMock()
        default: OnboardingCardMock()
        }
    }

    private func finish() {
        Haptics.success()
        UserDefaults.standard.set(true, forKey: "onboarding-seen")
        onFinish()
    }
}

// MARK: - Иллюстрации из компонентов интерфейса

/// Полка: высокая аура «Уход», холодная «Косметичка» и голубая «Все средства».
private struct OnboardingShelfMock: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ShaderTile(shader: .tall, radius: 28, padding: 18) {
                // Та же схема, что на полке: цифра, под ней название.
                VStack(alignment: .leading, spacing: 0) {
                    Spacer()
                    DotNumber(text: "24", size: 44)
                    Text("Уход").font(.app(size: 17, weight: .semibold)).padding(.top, 10)
                }
                .frame(maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(height: 300)

            VStack(spacing: 12) {
                ShaderTile(shader: .cool, radius: 28, padding: 16) {
                    VStack(alignment: .leading, spacing: 0) {
                        Spacer()
                        DotNumber(text: "9", size: 32)
                        Text("Косметичка").font(.app(size: 17, weight: .semibold))
                            .lineLimit(1).minimumScaleFactor(0.8).padding(.top, 8)
                    }
                    .frame(maxHeight: .infinity, alignment: .topLeading)
                }
                .frame(height: 150)

                // r9: вместо белой «В поездку» — голубая аура «Все средства», как плитки Уход и Косметичка.
                ShaderTile(shader: .sky, radius: 28, padding: 16) {
                    VStack(alignment: .leading, spacing: 0) {
                        Spacer()
                        DotNumber(text: "33", size: 32)
                        Text("Все средства").font(.app(size: 17, weight: .semibold))
                            .lineLimit(1).minimumScaleFactor(0.8).padding(.top, 8)
                    }
                    .frame(maxHeight: .infinity, alignment: .topLeading)
                }
                .frame(height: 138)
            }
        }
        .frame(maxHeight: .infinity)
    }
}

/// Спун (r9): тот же живой шар, что у приветствия на главной, — крупно, моргает и подпрыгивает;
/// рядом — облачко с его первой фразой. С «Уменьшением движения» — неподвижен.
private struct OnboardingSpoonMock: View {
    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Text("Привет! Я присмотрю за сроками")
                .font(.app(size: 15, weight: .medium))
                .foregroundStyle(Color.bloomInk)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background(Color.bloomCard, in: Capsule())
                .bloomCardShadow()
                .overlay(alignment: .bottom) {
                    // хвостик облачка
                    Circle().fill(Color.bloomCard).frame(width: 12, height: 12).offset(x: 18, y: 12)
                }
                .padding(.bottom, 26)
            MoodOrb(mood: .day, size: 150)
            Ellipse()
                .fill(Color(hex: 0x9B82FF).opacity(0.10))
                .frame(width: 120, height: 14)
                .blur(radius: 4)
                .padding(.top, 2)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Сроки: плитка «Ближайший срок» и напоминание под ней.
private struct OnboardingExpiryMock: View {
    var body: some View {
        VStack(spacing: 14) {
            ShaderTile(shader: .warm, radius: 30, padding: 0, neon: true) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("Ближайший срок").font(.app(size: 15)).foregroundStyle(Color.bloomAuraText)
                        Spacer()
                        ExpiryChip(tone: .soon, text: "Срочно")
                    }
                    .frame(height: 28)
                    HStack(alignment: .bottom, spacing: 10) {
                        DotNumber(text: "5", size: 64)
                        Text("дней").font(.app(size: 17, weight: .semibold)).padding(.bottom, -3)
                    }
                    .padding(.top, 12)
                    (Text("Advanced Snail 96").font(.app(size: 17, weight: .semibold))
                     + Text(" · COSRX").font(.app(size: 15)).foregroundColor(Color.bloomAuraText))
                        .lineLimit(1)
                        .padding(.top, 16)
                    Spacer(minLength: 12)
                    TickRuler(mark: 1 - 5.0 / 30)
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
                .padding(.bottom, 18)
                .frame(height: 220, alignment: .top)
            }

            HStack(spacing: 12) {
                SoftIcon(systemName: "bell", tint: .lavender, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Напоминание").font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted)
                    Text("Advanced Snail 96: осталось 5 дней")
                        .font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        .lineLimit(1).minimumScaleFactor(0.85)
                }
                Spacer(minLength: 0)
            }
            .bloomCard(radius: 22, padding: 14)
            .padding(.horizontal, 10)
        }
        .frame(maxHeight: .infinity)
    }
}

/// Карточка средства: фото, оттенок, сердечко и чёрная кнопка «Использовала сегодня».
private struct OnboardingCardMock: View {
    var body: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 14) {
                    ZStack {
                        Color.bloomPlate
                        Image(systemName: "paintpalette")
                            .font(.system(size: 26, weight: .light))
                            .foregroundStyle(Color.bloomPlateIcon)
                    }
                    .frame(width: 84, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("rhode").font(.app(size: 13, weight: .medium)).foregroundStyle(Color.bloomMuted)
                        Text("Soft Pinch Blush").font(.app(size: 19, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 6) {
                            Circle().fill(Color(hex: 0xE79AB0)).frame(width: 14, height: 14)
                                .overlay(Circle().stroke(Color.bloomCard, lineWidth: 1.5))
                                .shadow(color: Color.bloomShadow.opacity(0.08), radius: 2)
                            Text("Оттенок Lovely").font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                        }
                        .padding(.top, 4)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "heart.fill")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Color.heartOn)
                        .frame(width: 36, height: 36)
                        .background(Color.bloomCanvas, in: Circle())
                }
                Label("Использовано сегодня", systemImage: "checkmark")
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(Color.bloomOnAction)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(Color.bloomAction, in: Capsule())
                    .padding(.top, 18)
            }
            .bloomCard(radius: 26, padding: 18)

            HStack(spacing: 8) {
                brandChip("celimax")
                brandChip("rhode")
                brandChip("Aesop")
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func brandChip(_ name: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "heart.fill").font(.system(size: 11)).foregroundStyle(Color.heartOn)
            Text(name).font(.app(size: 14, weight: .medium)).foregroundStyle(Color.bloomInk)
        }
        .padding(.horizontal, 14)
        .frame(height: 36)
        .background(Color.bloomCard, in: Capsule())
        .bloomCardShadow()
    }
}

#Preview {
    OnboardingView(onFinish: {})
}
