import SwiftUI

struct PlaceListView: View {
    @EnvironmentObject var store: AppDataStore
    @State private var showingAddPlace = false
    @State private var showingDeleteConfirmation = false
    @State private var placeToDelete: Place?

    var body: some View {
        List {
            // Statistics
            Section {
                HStack(spacing: 20) {
                    VStack {
                        Text("\(store.places.count)")
                            .font(.title2)
                            .bold()
                        Text("Emplacements")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    
                    Divider()
                    
                    VStack {
                        Text("\(store.books.count)")
                            .font(.title2)
                            .bold()
                            .foregroundColor(.blue)
                        Text("Livres rangés")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.vertical, 8)
            }
            
            Section("Mes emplacements") {
                ForEach(store.places) { place in
                    NavigationLink(destination: PlaceDetailView(place: place)) {
                        PlaceRowView(place: place, booksCount: store.books.filter { $0.currentPlaceId == place.id }.count)
                    }
                }
                .onDelete { indexSet in
                    if let index = indexSet.first {
                        placeToDelete = store.places[index]
                        showingDeleteConfirmation = true
                    }
                }
            }
        }
        .navigationTitle("📍 Emplacements")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingAddPlace = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAddPlace) {
            NavigationView {
                EditPlaceView(place: nil)
            }
            .navigationViewStyle(.stack)
        }
        .alert("Supprimer cet emplacement ?", isPresented: $showingDeleteConfirmation) {
            Button("Annuler", role: .cancel) {
                placeToDelete = nil
            }
            Button("Supprimer", role: .destructive) {
                if let place = placeToDelete {
                    store.deletePlace(place)
                }
                placeToDelete = nil
            }
        } message: {
            if let place = placeToDelete {
                Text("\"\(place.name)\" sera définitivement supprimé. Les livres associés ne seront pas supprimés.")
            }
        }
    }
}

struct PlaceRowView: View {
    let place: Place
    let booksCount: Int
    
    var body: some View {
        HStack {
            Image(systemName: "building.2")
                .font(.title2)
                .foregroundColor(.blue)
                .frame(width: 40)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(place.name)
                    .font(.headline)
                if let description = place.description, !description.isEmpty {
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Text("\(booksCount) livre(s)")
                    .font(.caption)
                    .foregroundColor(.blue)
            }
            
            Spacer()
            
            if booksCount > 0 {
                Text("\(booksCount)")
                    .font(.caption)
                    .fontWeight(.medium)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.blue.opacity(0.15))
                    .foregroundColor(.blue)
                    .clipShape(Capsule())
            }
        }
        .padding(.vertical, 4)
    }
}

struct PlaceDetailView: View {
    @EnvironmentObject var store: AppDataStore
    let place: Place
    @State private var showingEditPlace = false
    @State private var filterLentOnly = false
    @State private var searchText = ""

    var booksInPlace: [Book] {
        var result = store.books.filter { $0.currentPlaceId == place.id }
        
        if filterLentOnly {
            result = result.filter { $0.isLent }
        }
        
        if !searchText.isEmpty {
            result = result.filter {
                $0.title.localizedCaseInsensitiveContains(searchText) ||
                $0.author.localizedCaseInsensitiveContains(searchText)
            }
        }
        
        return result.sorted { $0.title < $1.title }
    }
    
    var totalBooksCount: Int {
        store.books.filter { $0.currentPlaceId == place.id }.count
    }
    
    var lentBooksCount: Int {
        store.books.filter { $0.currentPlaceId == place.id && $0.isLent }.count
    }

    var body: some View {
        List {
            // Place info
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "building.2")
                            .font(.largeTitle)
                            .foregroundColor(.blue)
                        VStack(alignment: .leading) {
                            Text(place.name)
                                .font(.title2)
                                .bold()
                            if let description = place.description, !description.isEmpty {
                                Text(description)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    
                    // Stats
                    HStack(spacing: 20) {
                        VStack {
                            Text("\(totalBooksCount)")
                                .font(.title2)
                                .bold()
                            Text("Livres")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        
                        Divider()
                        
                        VStack {
                            Text("\(totalBooksCount - lentBooksCount)")
                                .font(.title2)
                                .bold()
                                .foregroundColor(.green)
                            Text("Disponibles")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        
                        Divider()
                        
                        VStack {
                            Text("\(lentBooksCount)")
                                .font(.title2)
                                .bold()
                                .foregroundColor(.orange)
                            Text("Prêtés")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(.top, 8)
                }
                .padding(.vertical, 4)
            }

            Section("Filtre") {
                Toggle("Afficher uniquement les livres prêtés", isOn: $filterLentOnly)
            }

            Section("Livres rangés ici (\(booksInPlace.count))") {
                if booksInPlace.isEmpty {
                    HStack {
                        Image(systemName: "book.closed")
                            .foregroundColor(.secondary)
                        Text(filterLentOnly ? "Aucun livre prêté" : "Aucun livre")
                            .foregroundColor(.secondary)
                    }
                } else {
                    ForEach(booksInPlace) { book in
                        NavigationLink(destination: BookDetailView(book: book)) {
                            HStack {
                                if let imageData = book.coverImageData, let uiImage = UIImage(data: imageData) {
                                    Image(uiImage: uiImage)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 35, height: 50)
                                        .clipShape(RoundedRectangle(cornerRadius: 4))
                                } else {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Color.blue.opacity(0.2))
                                        .frame(width: 35, height: 50)
                                        .overlay {
                                            Image(systemName: book.category.icon)
                                                .font(.caption)
                                                .foregroundColor(.blue)
                                        }
                                }
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(book.title)
                                        .font(.subheadline)
                                    Text(book.author)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                BookStatusTag(isLent: book.isLent)
                            }
                        }
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Rechercher un livre")
        .navigationTitle("Détail")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingEditPlace = true } label: { Image(systemName: "pencil") }
            }
        }
        .sheet(isPresented: $showingEditPlace) {
            NavigationView {
                EditPlaceView(place: place)
            }
            .navigationViewStyle(.stack)
        }
    }
}

struct EditPlaceView: View {
    @EnvironmentObject var store: AppDataStore
    @Environment(\.dismiss) private var dismiss

    let place: Place?
    @State private var name: String = ""
    @State private var description: String = ""

    var body: some View {
        Form {
            Section("Emplacement") {
                TextField("Nom de l'emplacement", text: $name)
                ZStack(alignment: .topLeading) {
                    if description.isEmpty {
                        Text("Description (optionnel)")
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 8)
                    }
                    TextEditor(text: $description)
                        .frame(minHeight: 60)
                }
            }
            
            Section {
                Text("Exemples : Bibliothèque salon, Étagère chambre, Bureau...")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle(place == nil ? "Nouvel emplacement" : "Modifier")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") {
                    let finalDescription = description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : description
                    if let place {
                        store.updatePlace(place, name: name, description: finalDescription)
                    } else {
                        store.addPlace(name: name, description: finalDescription)
                    }
                    dismiss()
                }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .onAppear {
            if let place, name.isEmpty {
                name = place.name
                description = place.description ?? ""
            }
        }
    }
}

#Preview {
    NavigationView {
        PlaceListView()
    }
    .navigationViewStyle(.stack)
    .environmentObject(AppDataStore())
}
