import SwiftUI
import Contacts
import ContactsUI
import Combine

// MARK: - Contact Picker Manager (présente le picker depuis UIKit)
@MainActor
class ContactPickerManager: NSObject, ObservableObject, CNContactPickerDelegate {
    static let shared = ContactPickerManager()
    
    @Published var selectedName: String = ""
    @Published var selectedPhone: String = ""
    @Published var selectedEmail: String = ""
    @Published var didSelectContact: Bool = false
    
    private var completion: ((String, String, String) -> Void)?
    
    func presentPicker(completion: @escaping (String, String, String) -> Void) {
        self.completion = completion
        self.didSelectContact = false
        
        let picker = CNContactPickerViewController()
        picker.delegate = self
        
        // Trouver la fenêtre active et présenter le picker
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootViewController = windowScene.windows.first?.rootViewController {
            var topController = rootViewController
            while let presented = topController.presentedViewController {
                topController = presented
            }
            topController.present(picker, animated: true)
        }
    }
    
    nonisolated func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
        Task { @MainActor in
            self.didSelectContact = false
            self.completion = nil
        }
    }
    
    nonisolated func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
        let fullName = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
        let phone = contact.phoneNumbers.first?.value.stringValue ?? ""
        let email = contact.emailAddresses.first?.value as String? ?? ""
        
        Task { @MainActor in
            self.selectedName = fullName
            self.selectedPhone = phone
            self.selectedEmail = email
            self.didSelectContact = true
            self.completion?(fullName, phone, email)
            self.completion = nil
        }
    }
}

// MARK: - Person List View
struct PersonListView: View {
    @EnvironmentObject var store: AppDataStore
    @State private var showingAddPerson = false
    @State private var searchText = ""
    @State private var showingDeleteConfirmation = false
    @State private var personToDelete: Person?

    var filteredPersons: [Person] {
        if searchText.isEmpty {
            return store.persons.sorted { $0.name < $1.name }
        }
        return store.persons.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
            .sorted { $0.name < $1.name }
    }

    func activeLoansCount(for person: Person) -> Int {
        store.loans.filter { $0.personId == person.id && $0.endDate == nil }.count
    }

    var body: some View {
        List {
            // Statistics
            Section {
                HStack(spacing: 20) {
                    VStack {
                        Text("\(store.persons.count)")
                            .font(.title2)
                            .bold()
                        Text("Contacts")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    
                    Divider()
                    
                    VStack {
                        Text("\(store.loans.filter { $0.endDate == nil }.count)")
                            .font(.title2)
                            .bold()
                            .foregroundColor(.orange)
                        Text("Prêts actifs")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.vertical, 8)
            }
            
            // Persons list
            Section("Mes contacts (\(filteredPersons.count))") {
                ForEach(filteredPersons) { person in
                    NavigationLink(destination: PersonDetailView(person: person)) {
                        PersonRowView(person: person, activeLoansCount: activeLoansCount(for: person))
                    }
                }
                .onDelete { indexSet in
                    if let index = indexSet.first {
                        personToDelete = filteredPersons[index]
                        showingDeleteConfirmation = true
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Rechercher un contact")
        .navigationTitle("👥 Contacts")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingAddPerson = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAddPerson) {
            NavigationView {
                EditPersonView(person: nil)
            }
            .navigationViewStyle(.stack)
        }
        .alert("Supprimer ce contact ?", isPresented: $showingDeleteConfirmation) {
            Button("Annuler", role: .cancel) {
                personToDelete = nil
            }
            Button("Supprimer", role: .destructive) {
                if let person = personToDelete {
                    store.deletePerson(person)
                }
                personToDelete = nil
            }
        } message: {
            if let person = personToDelete {
                Text("\"\(person.name)\" sera définitivement supprimé de vos contacts.")
            }
        }
    }
}

struct PersonRowView: View {
    @EnvironmentObject var store: AppDataStore
    let person: Person
    let activeLoansCount: Int
    
    // Livres que j'ai empruntés à cette personne
    var activeBorrowingsCount: Int {
        store.loans.filter { $0.personId == person.id && $0.endDate == nil && $0.loanType == .emprunt }.count
    }
    
    // Livres que j'ai prêtés à cette personne
    var activeLendingsCount: Int {
        store.loans.filter { $0.personId == person.id && $0.endDate == nil && $0.loanType == .pret }.count
    }
    
    var body: some View {
        HStack {
            // Avatar
            Circle()
                .fill(Color.blue.opacity(0.2))
                .frame(width: 50, height: 50)
                .overlay {
                    Text(person.name.prefix(1).uppercased())
                        .font(.title2)
                        .fontWeight(.medium)
                        .foregroundColor(.blue)
                }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(person.name)
                    .font(.headline)
                
                HStack(spacing: 12) {
                    if let phone = person.phone, !phone.isEmpty {
                        Label(phone, systemImage: "phone.fill")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    if activeLendingsCount > 0 {
                        Text("📤 \(activeLendingsCount) prêté(s)")
                            .font(.caption)
                            .foregroundColor(.orange)
                    }
                    if activeBorrowingsCount > 0 {
                        Text("📥 \(activeBorrowingsCount) emprunté(s)")
                            .font(.caption)
                            .foregroundColor(.purple)
                    }
                    if activeLendingsCount == 0 && activeBorrowingsCount == 0 {
                        Text("Aucun échange en cours")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Spacer()
            
            VStack(spacing: 4) {
                if activeLendingsCount > 0 {
                    ZStack {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 22, height: 22)
                        Text("\(activeLendingsCount)")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                    }
                }
                if activeBorrowingsCount > 0 {
                    ZStack {
                        Circle()
                            .fill(Color.purple)
                            .frame(width: 22, height: 22)
                        Text("\(activeBorrowingsCount)")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct PersonDetailView: View {
    @EnvironmentObject var store: AppDataStore
    let person: Person
    @State private var showingEditPerson = false

    // Livres que j'ai prêtés à cette personne (mes livres)
    var activeLendings: [Loan] {
        store.loans.filter { $0.personId == person.id && $0.endDate == nil && $0.loanType == .pret }
    }
    
    // Livres que j'ai empruntés à cette personne
    var activeBorrowings: [Loan] {
        store.loans.filter { $0.personId == person.id && $0.endDate == nil && $0.loanType == .emprunt }
    }
    
    var historyLoans: [Loan] { store.loanHistory(for: person) }
    var completedLoans: [Loan] { historyLoans.filter { $0.endDate != nil } }

    var body: some View {
        List {
            // Contact section with clickable links
            Section {
                VStack(spacing: 16) {
                    // Avatar
                    Circle()
                        .fill(LinearGradient(colors: [.blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 80, height: 80)
                        .overlay {
                            Text(person.name.prefix(1).uppercased())
                                .font(.largeTitle)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                        }
                    
                    Text(person.name)
                        .font(.title2)
                        .bold()
                    
                    // Contact buttons
                    HStack(spacing: 20) {
                        if let phone = person.phone, !phone.isEmpty {
                            Button {
                                if let url = URL(string: "tel://\(phone.replacingOccurrences(of: " ", with: ""))") {
                                    UIApplication.shared.open(url)
                                }
                            } label: {
                                VStack {
                                    Image(systemName: "phone.fill")
                                        .font(.title2)
                                    Text("Appeler")
                                        .font(.caption)
                                }
                                .frame(width: 70, height: 60)
                                .background(Color.green.opacity(0.15))
                                .foregroundColor(.green)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(BorderlessButtonStyle())
                        }
                        
                        if let phone = person.phone, !phone.isEmpty {
                            Button {
                                if let url = URL(string: "sms:\(phone.replacingOccurrences(of: " ", with: ""))") {
                                    UIApplication.shared.open(url)
                                }
                            } label: {
                                VStack {
                                    Image(systemName: "message.fill")
                                        .font(.title2)
                                    Text("SMS")
                                        .font(.caption)
                                }
                                .frame(width: 70, height: 60)
                                .background(Color.blue.opacity(0.15))
                                .foregroundColor(.blue)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(BorderlessButtonStyle())
                        }
                        
                        if let email = person.email, !email.isEmpty {
                            Button {
                                let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
                                if let encodedEmail = cleanEmail.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                                   let url = URL(string: "mailto:\(encodedEmail)") {
                                    UIApplication.shared.open(url)
                                }
                            } label: {
                                VStack {
                                    Image(systemName: "envelope.fill")
                                        .font(.title2)
                                    Text("Email")
                                        .font(.caption)
                                }
                                .frame(width: 70, height: 60)
                                .background(Color.orange.opacity(0.15))
                                .foregroundColor(.orange)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(BorderlessButtonStyle())
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            
            // Notes
            if let notes = person.notes, !notes.isEmpty {
                Section("Notes") {
                    Text(notes)
                        .foregroundColor(.secondary)
                }
            }
            
            // Statistics
            Section("Statistiques") {
                HStack(spacing: 12) {
                    VStack(alignment: .center, spacing: 4) {
                        Text("\(activeLendings.count)")
                            .font(.title2)
                            .bold()
                            .foregroundColor(.orange)
                        Text("📤 Prêtés")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    
                    Divider()
                    
                    VStack(alignment: .center, spacing: 4) {
                        Text("\(activeBorrowings.count)")
                            .font(.title2)
                            .bold()
                            .foregroundColor(.purple)
                        Text("📥 Empruntés")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    
                    Divider()
                    
                    VStack(alignment: .center, spacing: 4) {
                        Text("\(completedLoans.count)")
                            .font(.title2)
                            .bold()
                            .foregroundColor(.green)
                        Text("✅ Rendus")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.vertical, 4)
            }

            // Livres prêtés à cette personne (mes livres)
            Section("📤 Livres prêtés (\(activeLendings.count))") {
                if activeLendings.isEmpty {
                    HStack {
                        Image(systemName: "checkmark.circle")
                            .foregroundColor(.green)
                        Text("Aucun livre prêté")
                            .foregroundColor(.secondary)
                    }
                } else {
                    ForEach(activeLendings) { loan in
                        if let book = store.books.first(where: { $0.id == loan.bookId }) {
                            NavigationLink(destination: BookDetailView(book: book)) {
                                LoanRowView(loan: loan, book: book, loanType: .pret)
                            }
                        }
                    }
                }
            }
            
            // Livres empruntés à cette personne
            Section("📥 Livres empruntés (\(activeBorrowings.count))") {
                if activeBorrowings.isEmpty {
                    HStack {
                        Image(systemName: "checkmark.circle")
                            .foregroundColor(.green)
                        Text("Aucun livre emprunté")
                            .foregroundColor(.secondary)
                    }
                } else {
                    ForEach(activeBorrowings) { loan in
                        if let book = store.books.first(where: { $0.id == loan.bookId }) {
                            NavigationLink(destination: BookDetailView(book: book)) {
                                LoanRowView(loan: loan, book: book, loanType: .emprunt)
                            }
                        }
                    }
                }
            }

            // History
            if !completedLoans.isEmpty {
                Section("Historique") {
                    ForEach(completedLoans.prefix(10)) { loan in
                        if let book = store.books.first(where: { $0.id == loan.bookId }) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(loan.loanType == .pret ? "📤" : "📥")
                                    Text(book.title)
                                        .font(.subheadline)
                                    Spacer()
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.green)
                                        .font(.caption)
                                }
                                
                                HStack {
                                    Text(loan.startDate.formatted(date: .abbreviated, time: .omitted))
                                    Image(systemName: "arrow.right")
                                    if let end = loan.endDate {
                                        Text(end.formatted(date: .abbreviated, time: .omitted))
                                    }
                                }
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                
                                if let comment = loan.returnComment, !comment.isEmpty {
                                    Text("💬 \(comment)")
                                        .font(.caption2)
                                        .italic()
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
        }
        .navigationTitle(person.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingEditPerson = true } label: { Image(systemName: "pencil") }
            }
        }
        .sheet(isPresented: $showingEditPerson) {
            NavigationView {
                EditPersonView(person: person)
            }
            .navigationViewStyle(.stack)
        }
    }
}

// Vue réutilisable pour afficher une ligne de prêt/emprunt
struct LoanRowView: View {
    let loan: Loan
    let book: Book
    let loanType: LoanType
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                if let imageData = book.coverImageData, let uiImage = UIImage(data: imageData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 35, height: 50)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                
                VStack(alignment: .leading) {
                    Text(book.title)
                        .font(.headline)
                    Text(book.author)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Text(loanType == .pret ? "Prêté" : "Emprunté")
                    .font(.caption)
                    .fontWeight(.medium)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(loanType == .pret ? Color.orange.opacity(0.2) : Color.purple.opacity(0.2))
                    .foregroundColor(loanType == .pret ? .orange : .purple)
                    .clipShape(Capsule())
            }
            
            Text("Depuis : \(loan.startDate.formatted(date: .abbreviated, time: .omitted))")
                .font(.caption)
                .foregroundColor(.secondary)
            
            if let expected = loan.expectedReturnDate {
                let isOverdue = expected < Date()
                HStack {
                    Image(systemName: isOverdue ? "exclamationmark.triangle.fill" : "calendar.badge.clock")
                    Text("Retour prévu : \(expected.formatted(date: .abbreviated, time: .omitted))")
                }
                .font(.caption)
                .foregroundColor(isOverdue ? .red : .orange)
            }
        }
        .padding(.vertical, 4)
    }
}

struct EditPersonView: View {
    @EnvironmentObject var store: AppDataStore
    @Environment(\.dismiss) private var dismiss

    let person: Person?
    @State private var name: String = ""
    @State private var phone: String = ""
    @State private var email: String = ""
    @State private var notes: String = ""

    var body: some View {
        Form {
            // Import from contacts (only for new person)
            if person == nil {
                Section {
                    Button {
                        ContactPickerManager.shared.presentPicker { importedName, importedPhone, importedEmail in
                            name = importedName
                            phone = importedPhone
                            email = importedEmail
                        }
                    } label: {
                        Label("Importer depuis les contacts", systemImage: "person.crop.circle.badge.plus")
                    }
                }
            }
            
            Section("Informations") {
                TextField("Nom", text: $name)
                    .textContentType(.name)
            }
            
            Section("Contact") {
                TextField("Téléphone", text: $phone)
                    .textContentType(.telephoneNumber)
                    .keyboardType(.phonePad)
                
                TextField("Email", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
            }
            
            Section("Notes") {
                ZStack(alignment: .topLeading) {
                    if notes.isEmpty {
                        Text("Notes personnelles...")
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 8)
                    }
                    TextEditor(text: $notes)
                        .frame(minHeight: 80)
                }
            }
        }
        .navigationTitle(person == nil ? "Nouveau contact" : "Modifier")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") {
                    let finalPhone = phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : phone
                    let finalEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : email
                    let finalNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes
                    
                    if let person {
                        store.updatePerson(person, name: name, phone: finalPhone, email: finalEmail, notes: finalNotes)
                    } else {
                        store.addPerson(name: name, phone: finalPhone, email: finalEmail, notes: finalNotes)
                    }
                    dismiss()
                }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .onAppear {
            if let person, name.isEmpty {
                name = person.name
                phone = person.phone ?? ""
                email = person.email ?? ""
                notes = person.notes ?? ""
            }
        }
    }
}

#Preview {
    NavigationView {
        PersonListView()
    }
    .navigationViewStyle(.stack)
    .environmentObject(AppDataStore())
}
