# Light Sensor

Personal SwiftUI iPhone app that reads ambient light with **SensorKit**, shows a lux meter, and switches the app between light and dark appearance from a tunable threshold.

## Important limits

- SensorKit ambient light requires Apple’s research entitlement: `com.apple.developer.sensorkit.reader.allow` → `ambient-light-sensor`.
- Apply at [Apple Research and Care / SensorKit access](https://developer.apple.com/documentation/sensorkit/accessing_sensorkit_data). Approval can take weeks or months.
- Until Apple grants the entitlement and you install a matching provisioning profile, authorization or reads will fail on a normal developer account.
- SensorKit holds newly recorded samples for **24 hours** before apps can fetch them. This is not an instant live ALS stream.

## Requirements

- Mac with Xcode 15+
- Physical iPhone (SensorKit is device-oriented)
- Approved SensorKit reader entitlement for your App ID
- Privacy policy URL in `Info.plist` (`NSSensorKitPrivacyPolicyURL`) — replace the placeholder before a real study

## Project setup after Apple approval

1. In the Developer portal, enable SensorKit reader for your App ID / provisioning profile.
2. Open `LightSensorApp.xcodeproj`.
3. Confirm **Signing & Capabilities** uses a profile that includes SensorKit, and that `LightSensorApp.entitlements` lists `ambient-light-sensor`.
4. Replace `NSSensorKitPrivacyPolicyURL` with your study privacy policy.
5. Connect your iPhone, select it as the run destination, press **Run** (⌘R).
6. Tap **Allow Research Sensors** when prompted (Settings → Privacy & Security → Research Sensor & Usage Data).

## Run checklist

1. Connect iPhone, trust the computer.
2. Select your Team under Signing.
3. Run on the device.
4. After authorization, leave recording on; lux appears once samples exit the 24-hour hold.
5. Use **Dark below** to tune appearance switching.

## Architecture

- `SensorKitLightReader` — `SRSensorReader` + delegate for auth, recording, fetch
- `AmbientLightService` — lux smoothing, hysteresis theme, status copy
- `ContentView` — meter UI + authorization button
