import Foundation
import SwiftUI

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var contentVersion = ""

    private let client: ContentClient

    init(client: ContentClient = ContentClient.shared) {
        self.client = client
    }

    func loadInitialVersions() async {
        contentVersion = await client.bundledContentVersion
    }
}
