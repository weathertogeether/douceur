import SwiftUI

struct LoadingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let start = Date.now

    var body: some View {
        TimelineView(.animation) { context in
            let elapsed = max(0, context.date.timeIntervalSince(start))
            let cycleDuration = 4.0
            let progress = elapsed.truncatingRemainder(dividingBy: cycleDuration) / cycleDuration
            let ping = progress < 0.5 ? progress * 2 : (1 - progress) * 2
            let eased = ping * ping * ping * (ping * (ping * 6 - 15) + 10)
            let phase = reduceMotion ? 0 : 3 * eased / 60
            let breath = sin(phase * 2 * .pi)
            let turn = sin(phase * 2 * .pi + 0.45)
            let tilt = cos(phase * 2 * .pi)

            ZStack {
                LinearGradient(
                    colors: [
                        Color.white,
                        Color(red: 0.998, green: 0.985, blue: 0.982),
                        Color(red: 0.99, green: 0.985, blue: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                VStack(spacing: 0) {
                    Spacer()
                    Image("Wave")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 302, height: 302)
                        .rotation3DEffect(.degrees(turn * 20), axis: (x: 0.15, y: 1, z: 0.05), perspective: 0.72)
                        .rotation3DEffect(.degrees(tilt * 10), axis: (x: 1, y: 0.1, z: 0), perspective: 0.72)
                        .rotationEffect(.degrees(breath * 6))
                        .scaleEffect(1 + breath * 0.018)
                        .shadow(color: .appViolet.opacity(0.05 + breath * 0.01), radius: 14, y: 6)
                    VStack(spacing: 12) {
                        Text("DOUCEUR")
                            .font(.custom("Didot", size: 28))
                            .tracking(4.2)
                            .foregroundStyle(Color.appInk)
                        Text("Все средства — в одном месте")
                            .font(.app(size: 13, weight: .medium))
                            .foregroundStyle(Color.appSecondary)
                    }
                    .padding(.top, 22)
                    Spacer()
                    VStack(spacing: 15) {
                        HStack(spacing: 6) {
                            ForEach(0..<3, id: \.self) { index in
                                Circle()
                                    .fill(Color.appOrchid.opacity(0.3 + 0.7 * max(0, sin(phase * 2 * .pi - Double(index) * 0.8))))
                                    .frame(width: 6, height: 6)
                            }
                        }
                        Text("Загружаем вашу полку")
                            .font(.app(size: 12, weight: .medium))
                            .foregroundStyle(Color.appSecondary)
                    }
                    .padding(.bottom, 70)
                }
            }
        }
    }
}

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var showsLoading = true

    var body: some View {
        ZStack {
            if showsLoading {
                LoadingView()
                    .transition(.opacity)
            } else {
                ContentView()
                    .transition(.opacity)
            }
        }
        .task {
            AppBootstrap.prepare(context: modelContext)
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.3)) {
                showsLoading = false
            }
        }
    }
}

#Preview {
    LoadingView()
}
