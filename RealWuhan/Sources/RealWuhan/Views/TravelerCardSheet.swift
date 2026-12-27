import SwiftUI

/// 口袋通关牌编辑器：纯本机离线存储酒店中文地址与个人过敏源，
/// 一次填写即可随时一键唤出「Back to Hotel」打车卡并置顶到 SOS 救命卡。
struct TravelerCardSheet: View {
    @ObservedObject var store: TravelerCardStore
    @Environment(\.dismiss) private var dismiss

    @State private var draft: TravelerProfile
    @State private var showingHotelTaxi = false

    init(store: TravelerCardStore = .shared) {
        self.store = store
        self._draft = State(initialValue: store.profile)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Chinese hotel name (paste from booking)", text: $draft.hotelNameZh)
                        .accessibilityIdentifier("traveler.hotelNameZh")
                    TextField("Chinese address (for taxi driver)", text: $draft.hotelAddressZh, axis: .vertical)
                        .lineLimit(2...4)
                        .accessibilityIdentifier("traveler.hotelAddressZh")
                    TextField("English hotel name (optional)", text: $draft.hotelNameEn)
                    TextField("Nearby landmark or room note", text: $draft.roomNote)
                } header: {
                    Text("My Hotel · Back-to-Hotel Card")
                } footer: {
                    Text("Paste the exact Chinese address from your hotel confirmation. Saved only on this device.")
                }

                Section {
                    TextField("Allergy / medical note in Chinese", text: $draft.customAllergyZh)
                    TextField("Allergy / medical note in English", text: $draft.customAllergyEn)
                    TextField("Emergency contact note (name & number)", text: $draft.emergencyContactNote)
                } header: {
                    Text("Personal SOS Card")
                } footer: {
                    Text("When filled, your personal alert pins to the very top of the offline SOS card.")
                }

                if let place = draft.hotelTaxiPlace {
                    Section {
                        Button {
                            store.save(draft)
                            showingHotelTaxi = true
                        } label: {
                            Label("Test Back-to-Hotel Taxi Card", systemImage: "car.fill")
                                .foregroundStyle(DesignSystem.accent)
                        }
                        .accessibilityIdentifier("traveler.testHotelTaxi")
                    }
                }
            }
            .navigationTitle("Pocket Boarding Pass")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.save(draft)
                        Haptic.success()
                        dismiss()
                    }
                    .accessibilityIdentifier("traveler.save")
                }
            }
            .fullScreenCover(isPresented: $showingHotelTaxi) {
                if let place = draft.hotelTaxiPlace {
                    TaxiCardView(place: place)
                }
            }
        }
    }
}
