import SwiftUI
import SwiftData

/// Долгое нажатие на средство (сетка, списки, главная): превью и быстрые действия без захода в карточку.
struct ProductContextMenu: ViewModifier {
    @Bindable var product: Product
    @Environment(\.modelContext) private var modelContext
    @State private var feedback = 0
    @State private var resetTarget: ProductState?
    @State private var askOpenAndMark = false
    @State private var asksDiscard = false
    @State private var asksDelete = false
    @State private var showsLimit = false

    func body(content: Content) -> some View {
        content
            .contextMenu {
                if product.isOnShelf {
                    Menu {
                        ForEach(ShelfPhase.allCases, id: \.self) { phase in
                            Button {
                                setPhase(phase)
                            } label: {
                                if ShelfPhase(product) == phase {
                                    Label(phase.title(brush: product.isBrush), systemImage: "checkmark")
                                } else {
                                    Text(phase.title(brush: product.isBrush))
                                }
                            }
                        }
                    } label: {
                        Label(L("Статус: \(ShelfPhase(product).title(brush: product.isBrush))"), systemImage: ShelfPhase(product).icon)
                    }
                }
                if product.canReturnToShelf {
                    Button(L("Вернуть на полку"), systemImage: "arrow.uturn.backward") {
                        let target = product
                        let context = modelContext
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            if Lifecycle.canAdd(key: target.limitKey, context: context, excluding: target) {
                                target.returnToShelfWithUndo()
                            } else {
                                showsLimit = true
                            }
                        }
                    }
                }
                Button(product.isFavorite ? L("Убрать из любимого") : L("Любимое"),
                       systemImage: product.isFavorite ? "heart.slash" : "heart") {
                    product.isFavorite.toggle()
                    save()
                }
                if product.isOnShelf {
                    // 1.2 (19): отметку можно снять; у «Нового» подпись прямо говорит, что оно откроется.
                    if product.usedToday {
                        Button(L("Снять отметку за сегодня"), systemImage: "arrow.uturn.backward.circle") {
                            product.unmarkUsedWithUndo(on: .now)
                        }
                    } else {
                        Button(product.usageWillOpen ? L("Открыть и отметить сегодня") : L("Отметить сегодня"),
                               systemImage: "checkmark.circle") {
                            // QA run 9, B10: у «Нового» — тот же вопрос, что на главной и в карточке.
                            if product.usageWillOpen {
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { askOpenAndMark = true }
                            } else {
                                product.markUsedWithUndo()
                            }
                        }
                    }
                }
                Divider()
                if product.isOnShelf {
                    // 20.12: «Выбросила» с полки — с вопросом и «Отменить».
                    Button(L("Выбросить"), systemImage: "trash.slash", role: .destructive) {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { asksDiscard = true }
                    }
                }
                Button(L("Удалить"), systemImage: "trash", role: .destructive) {
                    // Меню закрывается с анимацией — спрашиваем после неё (решение 02.01: удаление с подтверждением).
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { asksDelete = true }
                }
            } preview: {
                ProductMenuPreview(product: product)
            }
            .sensoryFeedback(.selection, trigger: feedback)
            .sheet(isPresented: $showsLimit) { ProLimitSheet(typeTitle: product.typeTitle) }
            .modifier(ResetOpeningQuestion(target: $resetTarget, product: product) { state in
                product.changeStateWithUndo(to: state)
                save()
            })
            .modifier(DiscardQuestion(isPresented: $asksDiscard, product: product) {
                product.discardWithUndo()
                save()
            })
            .alert(L("Удалить средство?"), isPresented: $asksDelete) {
                Button(L("Удалить"), role: .destructive) { Lifecycle.deleteWithUndo(product, context: modelContext) }
                Button(L("Отмена"), role: .cancel) {}
            } message: {
                Text(L("Карточка, фото и оценки пропадут с полки."))
            }
            .alert(L("Открыть сегодня и отметить?"), isPresented: $askOpenAndMark) {
                Button(L("Открыть и отметить")) { product.markUsedWithUndo(); feedback += 1 }
                Button(L("Не сейчас"), role: .cancel) {}
            } message: {
                Text(L("Средство ещё не вскрыто. Дата вскрытия станет сегодняшней: от неё считается срок."))
            }
    }

    private func setPhase(_ phase: ShelfPhase) {
        guard ShelfPhase(product) != phase else { return }
        switch phase {
        case .new:
            // Меню закрывается с анимацией — вопрос после неё.
            if product.stateChangeDropsOpening(.closed) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { resetTarget = .closed }
                return
            }
            product.changeState(to: .closed)
        case .open: product.changeState(to: .open)
        case .finished: product.finishWithUndo()
        }
        save()
    }

    private func save() {
        try? modelContext.save()
        feedback += 1
    }
}

/// Превью в меню долгого нажатия: фото, название, бренд и срок.
struct ProductMenuPreview: View {
    let product: Product

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ProductThumb(product: product, tint: product.tint, size: CGSize(width: 248, height: 180), radius: 20)
            Text(product.displayName).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                .lineLimit(2)
            if !product.brand.isEmpty {
                Text(product.brand).font(.app(size: 15)).foregroundStyle(Color.bloomMuted).lineLimit(1)
            }
            if product.state.isActive, product.daysUntilExpiry != nil {
                ExpiryChip(tone: product.expiryTone, text: product.expiryChipText)
            } else if !product.state.isActive {
                ExpiryChip(tone: .neutral, text: product.title(of: product.state))
            }
        }
        .padding(16)
        .frame(width: 280, alignment: .leading)
        .background(Color.bloomCard)
    }
}

extension View {
    func productContextMenu(_ product: Product) -> some View {
        modifier(ProductContextMenu(product: product))
    }
}
