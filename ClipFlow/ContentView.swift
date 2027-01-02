import SwiftUI

struct ContentView: View {
    var body: some View {
        WebAppView()
            .ignoresSafeArea()
            .background(Color(red: 7 / 255, green: 8 / 255, blue: 13 / 255))
            .preferredColorScheme(.dark)
    }
}
