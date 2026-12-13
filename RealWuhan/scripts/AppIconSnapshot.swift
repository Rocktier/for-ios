import SwiftUI

struct AppIconSnapshot: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex:"0B1F3A"), Color(hex:"14365C")], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(spacing: 4) {
                Image(systemName: "building.2.fill")
                    .font(.system(size: 180, weight: .heavy))
                    .symbolEffect(.bounce, options: .repeating)
                    .foregroundStyle(.white)
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 64, weight: .bold))
                    .foregroundStyle(Color(hex:"F4A300"))
                    .offset(x: 46, y: -44)
            }
        }
        .ignoresSafeArea()
    }
}
