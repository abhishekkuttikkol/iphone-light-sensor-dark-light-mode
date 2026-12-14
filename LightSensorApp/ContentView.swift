import SwiftUI

struct ContentView: View {
    @Bindable var service: AmbientLightService

    var body: some View {
        ZStack {
            background
                .ignoresSafeArea()

            VStack(spacing: 28) {
                header
                meterCard
                if service.needsAuthorization {
                    authorizeButton
                }
                thresholdControls
                Spacer(minLength: 0)
                footerNote
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 16)
        }
        .preferredColorScheme(service.prefersDark ? .dark : .light)
        .onAppear { service.start() }
        .onDisappear { service.stop() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            service.stop()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            service.start()
        }
    }

    private var background: some View {
        LinearGradient(
            colors: service.prefersDark
                ? [Color(red: 0.07, green: 0.08, blue: 0.12), Color(red: 0.12, green: 0.14, blue: 0.20)]
                : [Color(red: 0.93, green: 0.95, blue: 0.98), Color(red: 0.82, green: 0.88, blue: 0.95)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text("Ambient Light")
                .font(.system(size: 34, weight: .bold, design: .rounded))
            Text(service.statusMessage)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var meterCard: some View {
        VStack(spacing: 20) {
            Text(luxText)
                .font(.system(size: 64, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)

            Text("lux")
                .font(.title3.weight(.medium))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .tracking(2)

            ProgressView(value: service.normalizedLevel)
                .tint(service.prefersDark ? .cyan : .orange)
                .scaleEffect(x: 1, y: 2.2, anchor: .center)
                .padding(.horizontal, 8)

            Text(service.brightnessLabel)
                .font(.title2.weight(.semibold))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(service.prefersDark ? Color.white.opacity(0.12) : Color.black.opacity(0.08))
                )

            Text(appearanceText)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(service.prefersDark ? Color.white.opacity(0.06) : Color.white.opacity(0.72))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(service.prefersDark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
        )
    }

    private var authorizeButton: some View {
        Button("Allow Research Sensors") {
            service.requestAuthorization()
        }
        .buttonStyle(.borderedProminent)
        .tint(service.prefersDark ? .cyan : .orange)
    }

    private var thresholdControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Dark below")
                    .font(.headline)
                Spacer()
                Text("\(Int(service.threshold.rounded())) lux")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Slider(
                value: Binding(
                    get: { service.threshold },
                    set: { service.updateThreshold($0) }
                ),
                in: 10...200,
                step: 1
            )
            .tint(service.prefersDark ? .cyan : .orange)

            Text("App appearance switches with hysteresis around this threshold.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(service.prefersDark ? Color.white.opacity(0.06) : Color.white.opacity(0.72))
        )
    }

    private var footerNote: some View {
        Text(service.detailMessage)
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    private var luxText: String {
        if !service.isAvailable && !service.needsAuthorization {
            return "—"
        }
        if !service.hasReceivedReading {
            return "…"
        }
        if service.smoothedLux >= 100 {
            return String(format: "%.0f", service.smoothedLux)
        }
        return String(format: "%.1f", service.smoothedLux)
    }

    private var appearanceText: String {
        service.prefersDark ? "Appearance: Dark" : "Appearance: Light"
    }
}

#Preview {
    ContentView(service: AmbientLightService())
}
