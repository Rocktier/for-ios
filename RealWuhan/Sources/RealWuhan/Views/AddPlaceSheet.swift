import SwiftUI

struct AddPlaceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var searchQuery = ""
    let places: [Place]
    let onAdd: (Place) -> Void

    private var filteredPlaces: [Place] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return places }
        return places.filter { place in
            place.name.lowercased().contains(query) ||
            place.address.lowercased().contains(query) ||
            place.district.lowercased().contains(query) ||
            place.category.lowercased().contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if filteredPlaces.isEmpty {
                    ContentUnavailableView("No places found", systemImage: "mappin.slash")
                }
                ForEach(filteredPlaces) { place in
                    Button {
                        onAdd(place)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(place.name)
                                .foregroundStyle(DesignSystem.textPrimary)
                            Text("\(PlaceCategory.displayName(place.category)) · \(place.district)")
                                .font(DesignSystem.Typeface.caption)
                                .foregroundStyle(DesignSystem.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .searchable(text: $searchQuery, prompt: "Search places")
            .navigationTitle("Add Place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}