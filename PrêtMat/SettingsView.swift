import SwiftUI
import UniformTypeIdentifiers

// Structure pour rendre URL identifiable (pour sheet(item:))
struct IdentifiableURL: Identifiable {
    let id = UUID()
    let url: URL
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: AppDataStore
    @State private var apiKey: String = ""
    @State private var showingAPIKey = false
    @State private var testResult: String?
    @State private var isTesting = false
    @State private var showingSaveConfirmation = false
    
    // Export/Import states
    @State private var showingImportPicker = false
    @State private var showingImportConfirmation = false
    @State private var showingImportResult = false
    @State private var importResultMessage = ""
    @State private var importResultSuccess = false
    @State private var pendingImportData: AppData?
    @State private var pdfExportURL: IdentifiableURL?
    @State private var jsonExportURL: IdentifiableURL?
    
    var body: some View {
        NavigationView {
            Form {
                GeminiAPISection(
                    apiKey: $apiKey,
                    showingAPIKey: $showingAPIKey,
                    testResult: $testResult,
                    isTesting: $isTesting,
                    onSave: saveAPIKey,
                    onTest: testAPIKey
                )
                
                LibraryStatsSection(store: store)
                
                ExportImportSection(
                    store: store,
                    onExportPDFAll: {
                        if let url = ExportImportService.shared.createPDFFileForSharing(store: store, onlyAvailable: false) {
                            pdfExportURL = IdentifiableURL(url: url)
                        }
                    },
                    onExportPDFAvailable: {
                        if let url = ExportImportService.shared.createPDFFileForSharing(store: store, onlyAvailable: true) {
                            pdfExportURL = IdentifiableURL(url: url)
                        }
                    },
                    onExportJSON: {
                        if let url = ExportImportService.shared.createJSONFileForSharing(store: store) {
                            jsonExportURL = IdentifiableURL(url: url)
                        }
                    },
                    onImportJSON: {
                        showingImportPicker = true
                    }
                )
                
                AboutSection(store: store)
                
                DataSection(
                    hasAPIKey: GeminiService.shared.hasAPIKey,
                    onClear: clearAPIKey
                )
            }
            .navigationTitle("⚙️ Paramètres")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                apiKey = GeminiService.shared.apiKey
            }
            .alert("Clé sauvegardée", isPresented: $showingSaveConfirmation) {
                Button("OK", role: .cancel) { }
            } message: {
                Text("Votre clé API Gemini a été enregistrée avec succès.")
            }
            .sheet(item: $pdfExportURL) { item in
                ShareSheet(activityItems: [item.url])
            }
            .sheet(item: $jsonExportURL) { item in
                ShareSheet(activityItems: [item.url])
            }
            .fileImporter(
                isPresented: $showingImportPicker,
                allowedContentTypes: [UTType.json],
                allowsMultipleSelection: false
            ) { result in
                handleImportResult(result)
            }
            .alert("Importer les données ?", isPresented: $showingImportConfirmation) {
                Button("Annuler", role: .cancel) {
                    pendingImportData = nil
                }
                Button("Fusionner", role: .none) {
                    if let data = pendingImportData {
                        performImport(data: data, replace: false)
                    }
                }
                Button("Remplacer tout", role: .destructive) {
                    if let data = pendingImportData {
                        performImport(data: data, replace: true)
                    }
                }
            } message: {
                if let data = pendingImportData {
                    Text("Le fichier contient \(data.books.count) livre(s), \(data.persons.count) contact(s), \(data.places.count) lieu(x).\n\nFusionner: ajoute les nouvelles données\nRemplacer: supprime toutes les données actuelles")
                }
            }
            .alert(importResultSuccess ? "Import réussi ✓" : "Erreur d'import", isPresented: $showingImportResult) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(importResultMessage)
            }
        }
    }
    
    private func handleImportResult(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let importResult = ExportImportService.shared.importFromJSON(url: url, store: store)
            switch importResult {
            case .success(let appData):
                pendingImportData = appData
                showingImportConfirmation = true
            case .failure(let message):
                importResultMessage = message
                importResultSuccess = false
                showingImportResult = true
            }
        case .failure(let error):
            importResultMessage = error.localizedDescription
            importResultSuccess = false
            showingImportResult = true
        }
    }
    
    private func performImport(data: AppData, replace: Bool) {
        if replace {
            // Remplacer toutes les données
            store.books = data.books
            store.persons = data.persons
            store.places = data.places
            store.loans = data.loans
            store.archivedBooks = data.archivedBooks
            importResultMessage = "Toutes les données ont été remplacées avec succès."
        } else {
            // Fusionner les données (ajouter uniquement les nouvelles)
            let existingBookIds = Set(store.books.map { $0.id })
            let existingPersonIds = Set(store.persons.map { $0.id })
            let existingPlaceIds = Set(store.places.map { $0.id })
            let existingLoanIds = Set(store.loans.map { $0.id })
            
            let newBooks = data.books.filter { !existingBookIds.contains($0.id) }
            let newPersons = data.persons.filter { !existingPersonIds.contains($0.id) }
            let newPlaces = data.places.filter { !existingPlaceIds.contains($0.id) }
            let newLoans = data.loans.filter { !existingLoanIds.contains($0.id) }
            
            store.books.append(contentsOf: newBooks)
            store.persons.append(contentsOf: newPersons)
            store.places.append(contentsOf: newPlaces)
            store.loans.append(contentsOf: newLoans)
            store.archivedBooks.append(contentsOf: data.archivedBooks)
            
            importResultMessage = "Ajouté: \(newBooks.count) livre(s), \(newPersons.count) contact(s), \(newPlaces.count) lieu(x)"
        }
        
        pendingImportData = nil
        importResultSuccess = true
        showingImportResult = true
        store.forceSave()
    }
    
    private func saveAPIKey() {
        GeminiService.shared.apiKey = apiKey
        showingSaveConfirmation = true
    }
    
    private func clearAPIKey() {
        GeminiService.shared.apiKey = ""
        apiKey = ""
        testResult = nil
    }
    
    private func testAPIKey() {
        isTesting = true
        testResult = nil
        
        let testURL = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=\(GeminiService.shared.apiKey)")!
        
        var request = URLRequest(url: testURL)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: Any] = [
            "contents": [
                ["parts": [["text": "Réponds juste 'OK'"]]]
            ]
        ]
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        
        URLSession.shared.dataTask(with: request) { data, response, error in
            DispatchQueue.main.async {
                isTesting = false
                
                if let error = error {
                    testResult = "Erreur: \(error.localizedDescription)"
                    return
                }
                
                guard let data = data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    testResult = "Erreur: Réponse invalide"
                    return
                }
                
                if let error = json["error"] as? [String: Any],
                   let message = error["message"] as? String {
                    testResult = translateTestError(message)
                } else if json["candidates"] != nil {
                    testResult = "✓ Connexion réussie !"
                } else {
                    testResult = "Erreur: Réponse inattendue"
                }
            }
        }.resume()
    }
    
    private func translateTestError(_ message: String) -> String {
        let lowercased = message.lowercased()
        
        if lowercased.contains("resource exhausted") || lowercased.contains("429") || lowercased.contains("quota") {
            return "Quota API épuisé. Réessayez dans quelques minutes."
        }
        
        if lowercased.contains("api key not valid") || lowercased.contains("invalid api key") || lowercased.contains("api_key_invalid") {
            return "Clé API invalide. Vérifiez votre clé."
        }
        
        if lowercased.contains("permission denied") || lowercased.contains("403") {
            return "Accès refusé. Vérifiez que l'API est activée."
        }
        
        if lowercased.contains("not found") || lowercased.contains("404") {
            return "Service non disponible."
        }
        
        if lowercased.contains("internal") || lowercased.contains("500") || lowercased.contains("503") {
            return "Erreur serveur Google. Réessayez plus tard."
        }
        
        return "Erreur: \(message)"
    }
}

// MARK: - Gemini API Section
private struct GeminiAPISection: View {
    @Binding var apiKey: String
    @Binding var showingAPIKey: Bool
    @Binding var testResult: String?
    @Binding var isTesting: Bool
    let onSave: () -> Void
    let onTest: () -> Void
    
    var body: some View {
        Section {
            GeminiHeaderView()
            APIKeyInputView(apiKey: $apiKey, showingAPIKey: $showingAPIKey)
            SaveButton(apiKey: apiKey, onSave: onSave)
            
            if GeminiService.shared.hasAPIKey {
                TestButton(isTesting: isTesting, onTest: onTest)
            }
            
            if let result = testResult {
                TestResultView(result: result)
            }
        } header: {
            Text("Intelligence Artificielle")
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                Text("Pour obtenir une clé API gratuite :")
                Link(destination: URL(string: "https://aistudio.google.com/apikey")!) {
                    HStack {
                        Image(systemName: "link")
                        Text("aistudio.google.com/apikey")
                    }
                    .font(.caption)
                }
            }
        }
    }
}

private struct GeminiHeaderView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(LinearGradient(colors: [.blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 44, height: 44)
                    Image(systemName: "sparkles")
                        .font(.system(size: 20))
                        .foregroundColor(.white)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Google Gemini AI")
                        .font(.headline)
                    Text(GeminiService.shared.hasAPIKey ? "Configuré ✓" : "Non configuré")
                        .font(.caption)
                        .foregroundColor(GeminiService.shared.hasAPIKey ? .green : .orange)
                }
            }
            
            Text("Gemini permet d'identifier les livres à partir d'une photo de la couverture.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }
}

private struct APIKeyInputView: View {
    @Binding var apiKey: String
    @Binding var showingAPIKey: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Clé API")
                .font(.subheadline)
                .fontWeight(.medium)
            
            HStack {
                if showingAPIKey {
                    TextField("Entrez votre clé API", text: $apiKey)
                        .textFieldStyle(.plain)
                        .font(.system(.body, design: .monospaced))
                } else {
                    SecureField("Entrez votre clé API", text: $apiKey)
                        .textFieldStyle(.plain)
                }
                
                Button {
                    showingAPIKey.toggle()
                } label: {
                    Image(systemName: showingAPIKey ? "eye.slash" : "eye")
                        .foregroundColor(.secondary)
                }
            }
            .padding(12)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }
}

private struct SaveButton: View {
    let apiKey: String
    let onSave: () -> Void
    
    var body: some View {
        Button {
            onSave()
        } label: {
            HStack {
                Image(systemName: "checkmark.circle.fill")
                Text("Sauvegarder la clé")
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .disabled(apiKey.isEmpty)
    }
}

private struct TestButton: View {
    let isTesting: Bool
    let onTest: () -> Void
    
    var body: some View {
        Button {
            onTest()
        } label: {
            HStack {
                if isTesting {
                    ProgressView()
                        .scaleEffect(0.8)
                } else {
                    Image(systemName: "arrow.triangle.2.circlepath")
                }
                Text("Tester la connexion")
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .disabled(isTesting)
    }
}

private struct TestResultView: View {
    let result: String
    
    var body: some View {
        HStack {
            Image(systemName: result.contains("✓") ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundColor(result.contains("✓") ? .green : .red)
            Text(result)
                .font(.caption)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(result.contains("✓") ? Color.green.opacity(0.1) : Color.red.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Library Stats Section
private struct LibraryStatsSection: View {
    @ObservedObject var store: AppDataStore
    
    var body: some View {
        Section("📚 Ma bibliothèque") {
            StatRow(icon: "books.vertical.fill", color: .blue, title: "Livres total", count: store.books.count)
            StatRow(icon: "arrow.left.arrow.right.circle.fill", color: .orange, title: "Livres prêtés", count: lentCount)
            StatRow(icon: "arrow.down.circle.fill", color: .purple, title: "Livres empruntés", count: borrowedCount)
            StatRow(icon: "checkmark.circle.fill", color: .green, title: "Livres disponibles", count: availableCount)
        }
    }
    
    private var lentCount: Int {
        store.books.filter { $0.isLent }.count
    }
    
    private var borrowedCount: Int {
        store.books.filter { $0.isBorrowed }.count
    }
    
    private var availableCount: Int {
        store.books.filter { !$0.isLent && !$0.isBorrowed }.count
    }
}

private struct StatRow: View {
    let icon: String
    let color: Color
    let title: String
    let count: Int
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(color)
            Text(title)
            Spacer()
            Text("\(count)")
                .font(.headline)
                .foregroundColor(color)
        }
    }
}

// MARK: - About Section
private struct AboutSection: View {
    @ObservedObject var store: AppDataStore

    /// La version publiée (MARKETING_VERSION du projet), lue dans l'app
    /// plutôt qu'écrite en dur : elle suit d'elle-même chaque mise à jour.
    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    var body: some View {
        Section("À propos") {
            HStack {
                Text("Version")
                Spacer()
                Text(appVersion)
                    .foregroundColor(.secondary)
            }
            
            HStack {
                Text("Contacts")
                Spacer()
                Text("\(store.persons.count)")
                    .foregroundColor(.secondary)
            }
            
            HStack {
                Text("Lieux")
                Spacer()
                Text("\(store.places.count)")
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Export/Import Section
private struct ExportImportSection: View {
    @ObservedObject var store: AppDataStore
    let onExportPDFAll: () -> Void
    let onExportPDFAvailable: () -> Void
    let onExportJSON: () -> Void
    let onImportJSON: () -> Void
    
    var availableCount: Int {
        store.books.filter { !$0.isLent && !$0.isBorrowed }.count
    }
    
    var body: some View {
        Section {
            // Export PDF - Tous les livres
            Button {
                onExportPDFAll()
            } label: {
                HStack {
                    Image(systemName: "doc.richtext")
                        .foregroundColor(.red)
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Exporter en PDF")
                            .foregroundColor(.primary)
                        Text("Tous les livres (\(store.books.count))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "square.and.arrow.up")
                        .foregroundColor(.secondary)
                }
            }
            
            // Export PDF - Seulement disponibles
            Button {
                onExportPDFAvailable()
            } label: {
                HStack {
                    Image(systemName: "doc.richtext.fill")
                        .foregroundColor(.green)
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Partager livres disponibles")
                            .foregroundColor(.primary)
                        Text("\(availableCount) livre(s) à partager")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "square.and.arrow.up")
                        .foregroundColor(.secondary)
                }
            }
            
            // Export JSON
            Button {
                onExportJSON()
            } label: {
                HStack {
                    Image(systemName: "doc.badge.arrow.up")
                        .foregroundColor(.blue)
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Exporter en JSON")
                            .foregroundColor(.primary)
                        Text("Sauvegarde complète des données")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "square.and.arrow.up")
                        .foregroundColor(.secondary)
                }
            }
            
            // Import JSON
            Button {
                onImportJSON()
            } label: {
                HStack {
                    Image(systemName: "doc.badge.arrow.down")
                        .foregroundColor(.orange)
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Importer depuis JSON")
                            .foregroundColor(.primary)
                        Text("Restaurer ou fusionner des données")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "square.and.arrow.down")
                        .foregroundColor(.secondary)
                }
            }
        } header: {
            Text("📤 Export / Import")
        } footer: {
            Text("Exportez votre bibliothèque en PDF pour la partager avec vos contacts, ou en JSON pour sauvegarder/restaurer vos données.")
        }
    }
}

// MARK: - Share Sheet
struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(
            activityItems: activityItems,
            applicationActivities: nil
        )
        return controller
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Data Section
private struct DataSection: View {
    let hasAPIKey: Bool
    let onClear: () -> Void
    
    var body: some View {
        Section {
            Button(role: .destructive) {
                onClear()
            } label: {
                HStack {
                    Image(systemName: "trash")
                    Text("Supprimer la clé API")
                }
            }
            .disabled(!hasAPIKey)
        } header: {
            Text("Données")
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppDataStore())
}
