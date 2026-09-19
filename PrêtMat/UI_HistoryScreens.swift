import SwiftUI

// MARK: - History List View
struct HistoryListView: View {
    @EnvironmentObject var store: AppDataStore
    @State private var searchText = ""
    @State private var selectedFilter: HistoryFilter = .all
    @State private var showingDeleteConfirmation = false
    @State private var archivedBookToDelete: ArchivedBook?
    
    enum HistoryFilter: String, CaseIterable {
        case all = "Tous"
        case lent = "Prêtés"
        case borrowed = "Empruntés"
    }
    
    var filteredHistory: [ArchivedBook] {
        var result = store.archivedBooks
        
        // Filtre par type
        switch selectedFilter {
        case .all:
            break
        case .lent:
            result = result.filter { $0.transactionType == .pret }
        case .borrowed:
            result = result.filter { $0.transactionType == .emprunt }
        }
        
        // Filtre par recherche
        if !searchText.isEmpty {
            result = result.filter {
                $0.title.localizedCaseInsensitiveContains(searchText) ||
                $0.author.localizedCaseInsensitiveContains(searchText) ||
                $0.personName.localizedCaseInsensitiveContains(searchText)
            }
        }
        
        // Trier par date de retour (plus récent en premier)
        return result.sorted { $0.returnDate > $1.returnDate }
    }
    
    // Statistiques
    var totalArchived: Int { store.archivedBooks.count }
    var lentArchived: Int { store.archivedBooks.filter { $0.transactionType == .pret }.count }
    var borrowedArchived: Int { store.archivedBooks.filter { $0.transactionType == .emprunt }.count }
    
    var body: some View {
        List {
            // Statistics header
            Section {
                HStack(spacing: 12) {
                    StatCardHistory(title: "Total", value: "\(totalArchived)", color: .blue, icon: "clock.arrow.circlepath")
                    StatCardHistory(title: "Prêtés", value: "\(lentArchived)", color: .orange, icon: "arrow.up.right.circle")
                    StatCardHistory(title: "Empruntés", value: "\(borrowedArchived)", color: .purple, icon: "arrow.down.left.circle")
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            
            // Filter
            Section {
                Picker("Filtre", selection: $selectedFilter) {
                    ForEach(HistoryFilter.allCases, id: \.self) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
            }
            
            // History list
            Section("Historique (\(filteredHistory.count))") {
                if filteredHistory.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "clock.badge.questionmark")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary)
                        Text("Aucun historique")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        Text("Les livres prêtés et empruntés apparaîtront ici après leur restitution.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
                } else {
                    ForEach(filteredHistory) { archivedBook in
                        NavigationLink(destination: ArchivedBookDetailView(archivedBook: archivedBook)) {
                            ArchivedBookRowView(archivedBook: archivedBook)
                        }
                    }
                    .onDelete { indexSet in
                        if let index = indexSet.first {
                            archivedBookToDelete = filteredHistory[index]
                            showingDeleteConfirmation = true
                        }
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Rechercher un livre ou une personne")
        .navigationTitle("📜 Historique")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if !store.archivedBooks.isEmpty {
                    EditButton()
                }
            }
        }
        .alert("Supprimer de l'historique ?", isPresented: $showingDeleteConfirmation) {
            Button("Annuler", role: .cancel) {
                archivedBookToDelete = nil
            }
            Button("Supprimer", role: .destructive) {
                if let archivedBook = archivedBookToDelete {
                    store.deleteArchivedBook(archivedBook)
                }
                archivedBookToDelete = nil
            }
        } message: {
            if let archivedBook = archivedBookToDelete {
                Text("\"\(archivedBook.title)\" sera définitivement supprimé de l'historique.")
            }
        }
    }
}

// MARK: - Stat Card for History
struct StatCardHistory: View {
    let title: String
    let value: String
    let color: Color
    let icon: String
    
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
            Text(value)
                .font(.title2)
                .bold()
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Archived Book Row View
struct ArchivedBookRowView: View {
    let archivedBook: ArchivedBook
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Cover thumbnail
            if let imageData = archivedBook.coverImageData, let uiImage = UIImage(data: imageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 50, height: 70)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .fill(archivedBook.transactionType == .emprunt ? Color.purple.opacity(0.2) : Color.orange.opacity(0.2))
                    .frame(width: 50, height: 70)
                    .overlay {
                        Image(systemName: archivedBook.category.icon)
                            .foregroundColor(archivedBook.transactionType == .emprunt ? .purple : .orange)
                            .font(.title3)
                    }
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(archivedBook.title)
                    .font(.headline)
                    .lineLimit(2)
                Text(archivedBook.author)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                HStack(spacing: 6) {
                    // Type badge
                    Text(archivedBook.transactionType == .pret ? "📤 Prêté" : "📥 Emprunté")
                        .font(.caption2)
                        .foregroundColor(archivedBook.transactionType == .pret ? .orange : .purple)
                    
                    Text("•")
                        .foregroundColor(.secondary)
                    
                    // Person
                    Text(archivedBook.personName)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                
                // Dates
                Text("Rendu le \(archivedBook.returnDate.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // Checkmark
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
                .font(.title3)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Archived Book Detail View
struct ArchivedBookDetailView: View {
    @EnvironmentObject var store: AppDataStore
    @Environment(\.dismiss) private var dismiss
    let archivedBook: ArchivedBook
    @State private var showingDeleteConfirmation = false
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Cover
                if let imageData = archivedBook.coverImageData, let uiImage = UIImage(data: imageData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .shadow(radius: 8)
                        .frame(maxWidth: .infinity)
                } else {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(LinearGradient(
                            colors: archivedBook.transactionType == .emprunt 
                                ? [.purple.opacity(0.3), .pink.opacity(0.3)]
                                : [.orange.opacity(0.3), .yellow.opacity(0.3)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                        .frame(height: 200)
                        .overlay {
                            VStack(spacing: 12) {
                                Image(systemName: archivedBook.category.icon)
                                    .font(.system(size: 50))
                                    .foregroundColor(.white)
                                Text(archivedBook.category.rawValue)
                                    .font(.caption)
                                    .foregroundColor(.white.opacity(0.8))
                            }
                        }
                }
                
                // Title and author
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(archivedBook.title)
                                .font(.title)
                                .bold()
                            Text(archivedBook.author)
                                .font(.title3)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        
                        // Archive badge
                        HStack(spacing: 4) {
                            Image(systemName: "archivebox.fill")
                            Text("Archivé")
                        }
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.gray.opacity(0.15))
                        .foregroundColor(.gray)
                        .clipShape(Capsule())
                    }
                    
                    // Info chips
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            InfoChipHistory(
                                icon: archivedBook.transactionType.icon,
                                text: archivedBook.transactionType == .pret ? "Prêté" : "Emprunté",
                                color: archivedBook.transactionType.color
                            )
                            InfoChipHistory(icon: archivedBook.category.icon, text: archivedBook.category.rawValue, color: .blue)
                            if let year = archivedBook.yearPublished {
                                InfoChipHistory(icon: "calendar", text: "\(year)", color: .purple)
                            }
                        }
                    }
                }
                
                // Transaction info
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: archivedBook.transactionType == .pret ? "arrow.up.right.circle.fill" : "arrow.down.left.circle.fill")
                            .foregroundColor(archivedBook.transactionType.color)
                        Text(archivedBook.transactionType == .pret ? "Livre prêté" : "Livre emprunté")
                            .font(.headline)
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Label(archivedBook.transactionType == .pret ? "Prêté à : \(archivedBook.personName)" : "Emprunté à : \(archivedBook.personName)", systemImage: "person.fill")
                        
                        Label("Du \(archivedBook.startDate.formatted(date: .abbreviated, time: .omitted))", systemImage: "calendar")
                        
                        Label("Au \(archivedBook.returnDate.formatted(date: .abbreviated, time: .omitted))", systemImage: "calendar.badge.checkmark")
                            .foregroundColor(.green)
                        
                        // Durée
                        let days = Calendar.current.dateComponents([.day], from: archivedBook.startDate, to: archivedBook.returnDate).day ?? 0
                        Label("Durée : \(days) jour\(days > 1 ? "s" : "")", systemImage: "clock")
                    }
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                }
                .padding()
                .background(archivedBook.transactionType.color.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                
                // Comment if any
                if let comment = archivedBook.returnComment, !comment.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Commentaire")
                            .font(.headline)
                        Text(comment)
                            .font(.body)
                            .foregroundColor(.secondary)
                            .italic()
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                
                // Summary if any
                if !archivedBook.summary.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Résumé")
                            .font(.headline)
                        Text(archivedBook.summary)
                            .font(.body)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                
                // ISBN
                if let isbn = archivedBook.isbn, !isbn.isEmpty {
                    Label("ISBN: \(isbn)", systemImage: "barcode")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Divider()
                
                // Delete button
                Button(role: .destructive) {
                    showingDeleteConfirmation = true
                } label: {
                    Label("Supprimer de l'historique", systemImage: "trash")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                
                Spacer(minLength: 20)
            }
            .padding()
        }
        .navigationTitle("Détail")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Supprimer de l'historique ?", isPresented: $showingDeleteConfirmation) {
            Button("Annuler", role: .cancel) { }
            Button("Supprimer", role: .destructive) {
                store.deleteArchivedBook(archivedBook)
                dismiss()
            }
        } message: {
            Text("Cette entrée sera définitivement supprimée de l'historique.")
        }
    }
}

// MARK: - Info Chip for History
struct InfoChipHistory: View {
    let icon: String
    let text: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
            Text(text)
                .font(.caption)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.15))
        .foregroundColor(color)
        .clipShape(Capsule())
    }
}

#Preview {
    NavigationView {
        HistoryListView()
    }
    .navigationViewStyle(.stack)
    .environmentObject(AppDataStore())
}
