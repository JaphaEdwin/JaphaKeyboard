import SwiftUI
@main struct JaphaApp: App {
 var body: some Scene { WindowGroup { VStack(alignment: .leading, spacing: 20) {
 Text("Japha Keyboard").font(.largeTitle.bold())
 Text("Enable the keyboard in Settings → General → Keyboard → Keyboards → Add New Keyboard.")
 Text("Switch using the globe key. Enable Full Access and tap Live only if you consent to sending typed phrases to MyMemory. Avoid confidential text.")
 }.padding() } }
}