import SudokuKit
import SwiftUI

@main
struct SudokuApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .themed()
                .environment(model)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var tab = Tab.play

    enum Tab { case play, daily, progress, learn }

    var body: some View {
        @Bindable var model = model
        Group {
            if model.active == nil {
                WelcomeScreen()
            } else {
                TabView(selection: $tab) {
                    SwiftUI.Tab("Play", systemImage: "square.grid.3x3.fill", value: Tab.play) { HomeScreen() }
                    SwiftUI.Tab("Daily", systemImage: "calendar", value: Tab.daily) { DailyScreen() }
                    SwiftUI.Tab("Progress", systemImage: "rosette", value: Tab.progress) { ProgressScreen() }
                    SwiftUI.Tab("Learn", systemImage: "book.fill", value: Tab.learn) { LearnScreen() }
                }
                .id(model.active)
            }
        }
        .fullScreenCover(item: $model.playing) { session in
            GameScreen(session: session).id(session.id).themed()
        }
        .fullScreenCover(isPresented: $model.showTutorial) { TutorialScreen().themed() }
        .alert("Couldn't save", isPresented: $model.saveFailed) {
            Button("OK") {}
        } message: {
            Text("Your last change wasn't saved. Free up some storage on this device, then keep playing.")
        }
    }
}
