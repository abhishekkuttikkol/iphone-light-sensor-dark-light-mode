import SwiftUI

@main
struct LightSensorApp: App {
    @State private var service = AmbientLightService()

    var body: some Scene {
        WindowGroup {
            ContentView(service: service)
        }
    }
}
