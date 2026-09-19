import Foundation
import SwiftUI
import Combine

// Enums pour les catégories et conditions des livres
enum BookCategory: String, CaseIterable, Identifiable, Codable {
    case roman = "Roman"
    case scienceFiction = "Science-Fiction"
    case fantasy = "Fantasy"
    case policier = "Policier"
    case biographie = "Biographie"
    case histoire = "Histoire"
    case science = "Science"
    case philosophie = "Philosophie"
    case bd = "BD / Comics"
    case manga = "Manga"
    case jeunesse = "Jeunesse"
    case cuisine = "Cuisine"
    case voyage = "Voyage"
    case art = "Art"
    case developpementPersonnel = "Développement personnel"
    case autre = "Autre"

    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .roman: return "book.closed"
        case .scienceFiction: return "sparkles"
        case .fantasy: return "wand.and.stars"
        case .policier: return "magnifyingglass"
        case .biographie: return "person.text.rectangle"
        case .histoire: return "clock.arrow.circlepath"
        case .science: return "atom"
        case .philosophie: return "brain.head.profile"
        case .bd: return "rectangle.split.3x1"
        case .manga: return "character.book.closed.ja"
        case .jeunesse: return "face.smiling"
        case .cuisine: return "fork.knife"
        case .voyage: return "airplane"
        case .art: return "paintpalette"
        case .developpementPersonnel: return "lightbulb"
        case .autre: return "book"
        }
    }
}

enum BookCondition: String, CaseIterable, Identifiable, Codable {
    case neuf = "Neuf"
    case tresBon = "Très bon"
    case bon = "Bon"
    case acceptable = "Acceptable"
    case abime = "Abîmé"

    var id: String { rawValue }
    
    var color: Color {
        switch self {
        case .neuf: return .green
        case .tresBon: return .mint
        case .bon: return .blue
        case .acceptable: return .orange
        case .abime: return .red
        }
    }
}

// Type de transaction : prêt ou emprunt
enum LoanType: String, CaseIterable, Identifiable, Codable {
    case pret = "Prêt"      // J'ai prêté un livre à quelqu'un
    case emprunt = "Emprunt" // J'ai emprunté un livre à quelqu'un
    
    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .pret: return "arrow.up.right.circle"
        case .emprunt: return "arrow.down.left.circle"
        }
    }
    
    var color: Color {
        switch self {
        case .pret: return .orange
        case .emprunt: return .purple
        }
    }
}

// Modèles de domaine enrichis - Conformes à Codable pour la persistance

struct Book: Identifiable, Equatable, Codable {
    let id: UUID
    var title: String
    var author: String
    var summary: String
    var isbn: String?
    var yearPublished: Int?
    var numberOfPages: Int?
    var isLent: Bool           // Le livre est prêté à quelqu'un
    var isBorrowed: Bool       // Le livre est emprunté à quelqu'un
    var currentPersonId: UUID?
    var currentPlaceId: UUID?
    var category: BookCategory
    var condition: BookCondition
    var coverImageData: Data?
    var dateAdded: Date
    var isOwned: Bool          // true = mon livre, false = livre emprunté
    
    static func == (lhs: Book, rhs: Book) -> Bool {
        lhs.id == rhs.id
    }
    
    var statusText: String {
        if isBorrowed { return "Emprunté" }
        if isLent { return "Prêté" }
        return "Disponible"
    }
    
    var statusColor: Color {
        if isBorrowed { return .purple }
        if isLent { return .orange }
        return .green
    }
}

struct Person: Identifiable, Equatable, Codable {
    let id: UUID
    var name: String
    var phone: String?
    var email: String?
    var notes: String?
    
    static func == (lhs: Person, rhs: Person) -> Bool {
        lhs.id == rhs.id
    }
}

struct Place: Identifiable, Equatable, Codable {
    let id: UUID
    var name: String
    var description: String?
    
    static func == (lhs: Place, rhs: Place) -> Bool {
        lhs.id == rhs.id
    }
}

struct Loan: Identifiable, Equatable, Codable {
    let id: UUID
    let bookId: UUID
    let personId: UUID
    let placeId: UUID?
    let startDate: Date
    var endDate: Date?
    var expectedReturnDate: Date?
    var returnComment: String?
    var returnCondition: BookCondition?
    var loanType: LoanType     // Type : prêt ou emprunt
    
    static func == (lhs: Loan, rhs: Loan) -> Bool {
        lhs.id == rhs.id
    }
}

// Structure pour archiver les livres prêtés/empruntés après restitution
struct ArchivedBook: Identifiable, Equatable, Codable {
    let id: UUID
    let title: String
    let author: String
    let summary: String
    let isbn: String?
    let yearPublished: Int?
    let category: BookCategory
    var coverImageData: Data?
    let personName: String         // Nom de la personne (prêté à / emprunté de)
    let personId: UUID
    let startDate: Date            // Date de début du prêt/emprunt
    let returnDate: Date           // Date de restitution
    let returnComment: String?     // Commentaire lors du retour
    let transactionType: LoanType  // Prêt ou Emprunt
    let archivedDate: Date         // Date d'archivage
    
    static func == (lhs: ArchivedBook, rhs: ArchivedBook) -> Bool {
        lhs.id == rhs.id
    }
}

// Structure pour sauvegarder toutes les données
struct AppData: Codable {
    var books: [Book]
    var persons: [Person]
    var places: [Place]
    var loans: [Loan]
    var archivedBooks: [ArchivedBook]
    var version: Int = 1  // Pour gérer les migrations futures
    
    // Pour la migration depuis les anciennes versions sans archivedBooks
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        books = try container.decode([Book].self, forKey: .books)
        persons = try container.decode([Person].self, forKey: .persons)
        places = try container.decode([Place].self, forKey: .places)
        loans = try container.decode([Loan].self, forKey: .loans)
        archivedBooks = try container.decodeIfPresent([ArchivedBook].self, forKey: .archivedBooks) ?? []
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
    }
    
    init(books: [Book], persons: [Person], places: [Place], loans: [Loan], archivedBooks: [ArchivedBook], version: Int = 1) {
        self.books = books
        self.persons = persons
        self.places = places
        self.loans = loans
        self.archivedBooks = archivedBooks
        self.version = version
    }
}

/// Store d'application avec persistance locale
/// Les données sont sauvegardées automatiquement dans le dossier Documents
final class AppDataStore: ObservableObject {
    @Published var books: [Book] {
        didSet { saveData() }
    }
    @Published var persons: [Person] {
        didSet { saveData() }
    }
    @Published var places: [Place] {
        didSet { saveData() }
    }
    @Published var loans: [Loan] {
        didSet { saveData() }
    }
    @Published var archivedBooks: [ArchivedBook] {
        didSet { saveData() }
    }
    
    /// Message présenté à l'utilisateur lorsqu'une sauvegarde échoue.
    /// `nil` tant que tout se passe bien.
    @Published private(set) var saveFailureMessage: String?

    /// Vrai pendant la recompression des couvertures héritées des versions
    /// précédentes (opération unique, au premier lancement après mise à jour).
    @Published private(set) var isOptimizingLibrary = false

    private let saveDebounceInterval: TimeInterval = 0.5
    private var saveWorkItem: DispatchWorkItem?

    /// L'encodage et l'écriture ont lieu hors du thread principal : avec
    /// plusieurs centaines de livres, sérialiser le fichier gelait l'interface.
    private let saveQueue = DispatchQueue(label: "com.pretmat.datastore.save", qos: .utility)

    /// File dédiée à la maintenance, pour ne pas retarder les sauvegardes.
    private let maintenanceQueue = DispatchQueue(label: "com.pretmat.datastore.maintenance", qos: .utility)
    
    // Chemin du fichier de sauvegarde
    private static var dataFileURL: URL {
        let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return documentsDirectory.appendingPathComponent("PretMatData.json")
    }

    init() {
        // Charger les données sauvegardées ou créer des données d'exemple
        if let loadedData = AppDataStore.loadData() {
            self.books = loadedData.books
            self.persons = loadedData.persons
            self.places = loadedData.places
            self.loans = loadedData.loans
            self.archivedBooks = loadedData.archivedBooks
            print("✅ Données chargées: \(books.count) livres, \(persons.count) contacts, \(places.count) lieux, \(loans.count) prêts, \(archivedBooks.count) archivés")
            
            // Nettoyer les prêts orphelins (sans livre ou personne associée)
            cleanupOrphanedLoans()

            // Alléger les couvertures enregistrées en pleine résolution par les
            // versions précédentes de l'application
            compactOversizedCoversIfNeeded()
        } else {
            // Première utilisation - créer des données d'exemple
            let p1 = Person(id: UUID(), name: "Alice Martin", phone: "06 12 34 56 78", email: "alice@example.com", notes: nil)
            let p2 = Person(id: UUID(), name: "Bob Dupont", phone: "06 98 76 54 32", email: "bob@example.com", notes: nil)
            let pl1 = Place(id: UUID(), name: "Bibliothèque salon", description: "Étagère principale")
            let pl2 = Place(id: UUID(), name: "Bureau", description: "Étagère du bureau")
            
            let b1 = Book(
                id: UUID(),
                title: "Le Petit Prince",
                author: "Antoine de Saint-Exupéry",
                summary: "Un pilote d'avion, en panne dans le désert du Sahara, rencontre un petit garçon venu d'une autre planète. Ce conte philosophique et poétique explore les thèmes de l'amitié, de l'amour et du sens de la vie.",
                isbn: "978-2070612758",
                yearPublished: 1943,
                numberOfPages: 96,
                isLent: false,
                isBorrowed: false,
                currentPersonId: nil,
                currentPlaceId: pl1.id,
                category: .roman,
                condition: .bon,
                coverImageData: nil,
                dateAdded: Date(),
                isOwned: true
            )
            
            let b2 = Book(
                id: UUID(),
                title: "Dune",
                author: "Frank Herbert",
                summary: "Sur la planète désertique Arrakis, Paul Atréides doit survivre et accomplir son destin. Cette saga épique mêle politique, religion et écologie dans un univers de science-fiction unique.",
                isbn: "978-2266320481",
                yearPublished: 1965,
                numberOfPages: 928,
                isLent: false,
                isBorrowed: false,
                currentPersonId: nil,
                currentPlaceId: pl2.id,
                category: .scienceFiction,
                condition: .tresBon,
                coverImageData: nil,
                dateAdded: Date(),
                isOwned: true
            )
            
            let b3 = Book(
                id: UUID(),
                title: "One Piece - Tome 1",
                author: "Eiichiro Oda",
                summary: "Luffy, un garçon au corps élastique, part à la recherche du trésor légendaire 'One Piece' pour devenir le roi des pirates.",
                isbn: "978-2723488525",
                yearPublished: 1997,
                numberOfPages: 208,
                isLent: false,
                isBorrowed: false,
                currentPersonId: nil,
                currentPlaceId: pl1.id,
                category: .manga,
                condition: .bon,
                coverImageData: nil,
                dateAdded: Date(),
                isOwned: true
            )
            
            self.persons = [p1, p2]
            self.places = [pl1, pl2]
            self.books = [b1, b2, b3]
            self.loans = []
            self.archivedBooks = []
            
            print("📚 Première utilisation - données d'exemple créées")
            // Sauvegarder les données d'exemple
            saveDataNow()
        }
    }
    
    // MARK: - Persistence
    
    private static func loadData() -> AppData? {
        let fileURL = dataFileURL
        
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            print("📁 Aucun fichier de données trouvé")
            return nil
        }
        
        do {
            // `.mappedIfSafe` : le fichier est projeté en mémoire virtuelle au
            // lieu d'être copié intégralement en RAM. Sur une grande
            // bibliothèque, le pic mémoire au lancement devenait un risque.
            let data = try Data(contentsOf: fileURL, options: .mappedIfSafe)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let appData = try decoder.decode(AppData.self, from: data)
            return appData
        } catch {
            print("❌ Erreur lors du chargement des données: \(error)")
            return nil
        }
    }
    
    private func saveData() {
        // Annuler la sauvegarde précédente en attente
        saveWorkItem?.cancel()
        
        // Créer une nouvelle tâche de sauvegarde avec délai (debounce)
        let workItem = DispatchWorkItem { [weak self] in
            self?.saveDataNow()
        }
        saveWorkItem = workItem
        
        // Exécuter après un délai pour éviter trop de sauvegardes rapides
        DispatchQueue.main.asyncAfter(deadline: .now() + saveDebounceInterval, execute: workItem)
    }
    
    /// Photographie de l'état courant, prise sur le thread principal.
    private func currentSnapshot() -> AppData {
        AppData(
            books: books,
            persons: persons,
            places: places,
            loans: loans,
            archivedBooks: archivedBooks,
            version: 1
        )
    }
    
    private func saveDataNow() {
        let snapshot = currentSnapshot()
        saveQueue.async { [weak self] in
            self?.write(snapshot)
        }
    }
    
    /// Force la sauvegarde immédiate et attend qu'elle soit terminée
    /// (passage en arrière-plan, import, fermeture de l'app…).
    func forceSave() {
        saveWorkItem?.cancel()
        saveWorkItem = nil
        let snapshot = currentSnapshot()
        saveQueue.sync { write(snapshot) }
    }
    
    /// Écrit le fichier de sauvegarde. Appelé uniquement depuis `saveQueue`.
    private func write(_ appData: AppData) {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            // Pas de `.prettyPrinted` : l'indentation gonflait un fichier
            // constitué pour l'essentiel d'images encodées en base64.
            let data = try encoder.encode(appData)
            try data.write(to: AppDataStore.dataFileURL, options: .atomic)
            print("💾 Données sauvegardées (\(appData.books.count) livres, \(data.count / 1024) Ko)")
            reportSaveResult(nil)
        } catch {
            print("❌ Erreur lors de la sauvegarde: \(error)")
            reportSaveResult(error)
        }
    }
    
    /// Remonte le résultat de la sauvegarde à l'interface.
    /// Auparavant, un échec d'écriture n'était que journalisé : les fiches
    /// restaient affichées mais disparaissaient au redémarrage suivant.
    private func reportSaveResult(_ error: Error?) {
        let message = error.map(AppDataStore.userFacingMessage(for:))
        DispatchQueue.main.async { [weak self] in
            self?.saveFailureMessage = message
        }
    }
    
    nonisolated private static func userFacingMessage(for error: Error) -> String {
        let nsError = error as NSError
        if nsError.domain == NSCocoaErrorDomain && nsError.code == NSFileWriteOutOfSpaceError {
            return "L'espace de stockage de l'appareil est insuffisant pour enregistrer votre bibliothèque. Libérez de la place, puis rouvrez l'application : vos dernières fiches seront alors enregistrées."
        }
        return "Vos dernières modifications n'ont pas pu être enregistrées (\(nsError.localizedDescription)). Avant de fermer l'application, exportez une sauvegarde depuis Réglages."
    }
    
    /// Masque la bannière d'erreur une fois que l'utilisateur l'a lue.
    func dismissSaveFailure() {
        saveFailureMessage = nil
    }
    
    // MARK: - Maintenance des couvertures
    
    /// Recompresse les couvertures stockées en pleine résolution par les
    /// versions antérieures. Une photo d'appareil pesait 2 à 4 Mo, encodée en
    /// base64 dans le fichier de sauvegarde : passé quelques centaines de
    /// livres, l'écriture du fichier finissait par échouer et les nouvelles
    /// fiches n'étaient plus conservées. L'opération est faite une seule fois,
    /// en arrière-plan, et ne modifie rien d'autre que le poids des images.
    private func compactOversizedCoversIfNeeded() {
        let booksSnapshot = books
        let archivesSnapshot = archivedBooks
        
        let isOversized: (Data?) -> Bool = { data in
            guard let data = data else { return false }
            return CoverImageProcessor.needsCompacting(data)
        }
        
        guard booksSnapshot.contains(where: { isOversized($0.coverImageData) })
                || archivesSnapshot.contains(where: { isOversized($0.coverImageData) }) else { return }
        
        isOptimizingLibrary = true
        
        maintenanceQueue.async { [weak self] in
            var compactedBookCovers: [UUID: Data] = [:]
            var compactedArchiveCovers: [UUID: Data] = [:]
            var bytesSaved = 0
            
            for book in booksSnapshot {
                guard let data = book.coverImageData, CoverImageProcessor.needsCompacting(data),
                      let compacted = CoverImageProcessor.prepare(data),
                      compacted.count < data.count else { continue }
                compactedBookCovers[book.id] = compacted
                bytesSaved += data.count - compacted.count
            }
            
            for archived in archivesSnapshot {
                guard let data = archived.coverImageData, CoverImageProcessor.needsCompacting(data),
                      let compacted = CoverImageProcessor.prepare(data),
                      compacted.count < data.count else { continue }
                compactedArchiveCovers[archived.id] = compacted
                bytesSaved += data.count - compacted.count
            }
            
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.applyCompactedCovers(books: compactedBookCovers,
                                          archives: compactedArchiveCovers,
                                          bytesSaved: bytesSaved)
                self.isOptimizingLibrary = false
            }
        }
    }
    
    /// Applique les couvertures recompressées sur le thread principal.
    /// Les fiches modifiées entre-temps sont laissées intactes : on ne remplace
    /// une couverture que si elle est toujours celle, trop lourde, d'origine.
    private func applyCompactedCovers(books compactedBookCovers: [UUID: Data],
                                      archives compactedArchiveCovers: [UUID: Data],
                                      bytesSaved: Int) {
        guard !compactedBookCovers.isEmpty || !compactedArchiveCovers.isEmpty else { return }
        
        var updatedBooks = books
        var changed = 0
        for index in updatedBooks.indices {
            guard let compacted = compactedBookCovers[updatedBooks[index].id],
                  let current = updatedBooks[index].coverImageData,
                  CoverImageProcessor.needsCompacting(current) else { continue }
            updatedBooks[index].coverImageData = compacted
            changed += 1
        }
        
        var updatedArchives = archivedBooks
        for index in updatedArchives.indices {
            guard let compacted = compactedArchiveCovers[updatedArchives[index].id],
                  let current = updatedArchives[index].coverImageData,
                  CoverImageProcessor.needsCompacting(current) else { continue }
            updatedArchives[index].coverImageData = compacted
            changed += 1
        }
        
        guard changed > 0 else { return }
        
        books = updatedBooks
        archivedBooks = updatedArchives
        print("🗜️ \(changed) couverture(s) allégée(s), environ \(bytesSaved / 1_048_576) Mo libérés")
        forceSave()
    }

    // MARK: - Data Cleanup
    
    /// Supprime les prêts orphelins (dont le livre ou la personne n'existe plus)
    private func cleanupOrphanedLoans() {
        let bookIds = Set(books.map { $0.id })
        let personIds = Set(persons.map { $0.id })
        
        let orphanedLoans = loans.filter { loan in
            !bookIds.contains(loan.bookId) || !personIds.contains(loan.personId)
        }
        
        if !orphanedLoans.isEmpty {
            print("🧹 Nettoyage de \(orphanedLoans.count) prêt(s) orphelin(s)")
            loans.removeAll { loan in
                !bookIds.contains(loan.bookId) || !personIds.contains(loan.personId)
            }
        }
    }
    
    // MARK: - Books

    func addBook(
        title: String,
        author: String,
        summary: String,
        isbn: String?,
        yearPublished: Int?,
        numberOfPages: Int?,
        place: Place?,
        category: BookCategory,
        condition: BookCondition,
        coverImageData: Data? = nil,
        isOwned: Bool = true
    ) {
        books.append(Book(
            id: UUID(),
            title: title,
            author: author,
            summary: summary,
            isbn: isbn,
            yearPublished: yearPublished,
            numberOfPages: numberOfPages,
            isLent: false,
            isBorrowed: false,
            currentPersonId: nil,
            currentPlaceId: place?.id,
            category: category,
            condition: condition,
            coverImageData: coverImageData.flatMap(CoverImageProcessor.prepare),
            dateAdded: Date(),
            isOwned: isOwned
        ))
    }

    func updateBook(
        _ book: Book,
        title: String,
        author: String,
        summary: String,
        isbn: String?,
        yearPublished: Int?,
        numberOfPages: Int?,
        place: Place?,
        category: BookCategory,
        condition: BookCondition,
        coverImageData: Data? = nil
    ) {
        guard let idx = books.firstIndex(where: { $0.id == book.id }) else { return }
        var updatedBook = books[idx]
        updatedBook.title = title
        updatedBook.author = author
        updatedBook.summary = summary
        updatedBook.isbn = isbn
        updatedBook.yearPublished = yearPublished
        updatedBook.numberOfPages = numberOfPages
        updatedBook.currentPlaceId = place?.id
        updatedBook.category = category
        updatedBook.condition = condition
        updatedBook.coverImageData = coverImageData.flatMap(CoverImageProcessor.prepare)
        books[idx] = updatedBook  // Ceci déclenche le didSet
    }
    
    func deleteBook(_ book: Book) {
        books.removeAll { $0.id == book.id }
        loans.removeAll { $0.bookId == book.id }
    }

    // MARK: - Persons

    func addPerson(name: String, phone: String? = nil, email: String? = nil, notes: String? = nil) {
        persons.append(Person(id: UUID(), name: name, phone: phone, email: email, notes: notes))
    }
    
    func updatePerson(_ person: Person, name: String, phone: String? = nil, email: String? = nil, notes: String? = nil) {
        guard let i = persons.firstIndex(where: { $0.id == person.id }) else { return }
        var updatedPerson = persons[i]
        updatedPerson.name = name
        updatedPerson.phone = phone
        updatedPerson.email = email
        updatedPerson.notes = notes
        persons[i] = updatedPerson  // Ceci déclenche le didSet
    }
    
    func deletePerson(_ person: Person) {
        persons.removeAll { $0.id == person.id }
    }

    // MARK: - Places

    func addPlace(name: String, description: String? = nil) {
        places.append(Place(id: UUID(), name: name, description: description))
    }
    
    func updatePlace(_ place: Place, name: String, description: String? = nil) {
        guard let i = places.firstIndex(where: { $0.id == place.id }) else { return }
        var updatedPlace = places[i]
        updatedPlace.name = name
        updatedPlace.description = description
        places[i] = updatedPlace  // Ceci déclenche le didSet
    }
    
    func deletePlace(_ place: Place) {
        places.removeAll { $0.id == place.id }
    }

    // MARK: - Loans (Prêts - quand je prête un livre à quelqu'un)

    func createLoan(for book: Book, person: Person, place: Place?, expectedReturnDate: Date?) {
        guard let bookIndex = books.firstIndex(where: { $0.id == book.id }) else { return }
        loans.append(Loan(
            id: UUID(),
            bookId: book.id,
            personId: person.id,
            placeId: place?.id,
            startDate: Date(),
            endDate: nil,
            expectedReturnDate: expectedReturnDate,
            returnComment: nil,
            returnCondition: nil,
            loanType: .pret
        ))
        var updatedBook = books[bookIndex]
        updatedBook.isLent = true
        updatedBook.currentPersonId = person.id
        if let placeId = place?.id {
            updatedBook.currentPlaceId = placeId
        }
        books[bookIndex] = updatedBook
    }

    func createLoan(for book: Book, person: Person, place: Place?) {
        createLoan(for: book, person: person, place: place, expectedReturnDate: nil)
    }

    func returnLoan(for book: Book, comment: String?, newCondition: BookCondition?) {
        guard let bookIndex = books.firstIndex(where: { $0.id == book.id }) else { return }
        
        // Récupérer le prêt actif pour l'archivage
        if let loanIndex = loans.lastIndex(where: { $0.bookId == book.id && $0.endDate == nil && $0.loanType == .pret }) {
            let loan = loans[loanIndex]
            
            // Archiver le livre prêté
            if let person = persons.first(where: { $0.id == loan.personId }) {
                let archived = ArchivedBook(
                    id: UUID(),
                    title: book.title,
                    author: book.author,
                    summary: book.summary,
                    isbn: book.isbn,
                    yearPublished: book.yearPublished,
                    category: book.category,
                    coverImageData: book.coverImageData,
                    personName: person.name,
                    personId: person.id,
                    startDate: loan.startDate,
                    returnDate: Date(),
                    returnComment: comment,
                    transactionType: .pret,
                    archivedDate: Date()
                )
                archivedBooks.append(archived)
            }
            
            var updatedLoan = loans[loanIndex]
            updatedLoan.endDate = Date()
            updatedLoan.returnComment = comment
            updatedLoan.returnCondition = newCondition
            loans[loanIndex] = updatedLoan
        }
        var updatedBook = books[bookIndex]
        updatedBook.isLent = false
        updatedBook.currentPersonId = nil
        if let c = newCondition {
            updatedBook.condition = c
        }
        books[bookIndex] = updatedBook
    }

    func returnLoan(for book: Book) {
        returnLoan(for: book, comment: nil, newCondition: nil)
    }
    
    // MARK: - Borrowings (Emprunts - quand j'emprunte un livre à quelqu'un)
    
    func createBorrowing(for book: Book, from person: Person, expectedReturnDate: Date?) {
        guard let bookIndex = books.firstIndex(where: { $0.id == book.id }) else { return }
        loans.append(Loan(
            id: UUID(),
            bookId: book.id,
            personId: person.id,
            placeId: nil,
            startDate: Date(),
            endDate: nil,
            expectedReturnDate: expectedReturnDate,
            returnComment: nil,
            returnCondition: nil,
            loanType: .emprunt
        ))
        var updatedBook = books[bookIndex]
        updatedBook.isBorrowed = true
        updatedBook.isOwned = false
        updatedBook.currentPersonId = person.id
        books[bookIndex] = updatedBook
    }
    
    func returnBorrowing(forBookId bookId: UUID, comment: String?) {
        guard let bookIndex = books.firstIndex(where: { $0.id == bookId }) else { return }
        let book = books[bookIndex]
        
        if let loanIndex = loans.lastIndex(where: { $0.bookId == bookId && $0.endDate == nil && $0.loanType == .emprunt }) {
            let loan = loans[loanIndex]
            
            // Archiver le livre emprunté avant de le supprimer
            if let person = persons.first(where: { $0.id == loan.personId }) {
                let archived = ArchivedBook(
                    id: UUID(),
                    title: book.title,
                    author: book.author,
                    summary: book.summary,
                    isbn: book.isbn,
                    yearPublished: book.yearPublished,
                    category: book.category,
                    coverImageData: book.coverImageData,
                    personName: person.name,
                    personId: person.id,
                    startDate: loan.startDate,
                    returnDate: Date(),
                    returnComment: comment,
                    transactionType: .emprunt,
                    archivedDate: Date()
                )
                archivedBooks.append(archived)
            }
            
            var updatedLoan = loans[loanIndex]
            updatedLoan.endDate = Date()
            updatedLoan.returnComment = comment
            loans[loanIndex] = updatedLoan
        }
        // Supprimer le livre de la bibliothèque car il est rendu
        books.remove(at: bookIndex)
    }

    func activeLoan(for book: Book) -> Loan? {
        loans.last(where: { $0.bookId == book.id && $0.endDate == nil })
    }
    
    func loanHistory(for book: Book) -> [Loan] {
        loans.filter { $0.bookId == book.id }.sorted { $0.startDate > $1.startDate }
    }
    
    func loanHistory(for person: Person) -> [Loan] {
        loans.filter { $0.personId == person.id }.sorted { $0.startDate > $1.startDate }
    }
    
    func activeLoans(for person: Person) -> [Loan] {
        loans.filter { $0.personId == person.id && $0.endDate == nil }
    }
    
    func activeLoans(ofType type: LoanType) -> [Loan] {
        loans.filter { $0.loanType == type && $0.endDate == nil }
    }

    // MARK: - Lookups

    func person(for loan: Loan) -> Person? {
        persons.first { $0.id == loan.personId }
    }
    
    func place(for loan: Loan) -> Place? {
        loan.placeId.flatMap { id in places.first { $0.id == id } }
    }
    
    func place(for book: Book) -> Place? {
        book.currentPlaceId.flatMap { id in places.first { $0.id == id } }
    }
    
    func book(for loan: Loan) -> Book? {
        books.first { $0.id == loan.bookId }
    }
    
    // MARK: - Statistics
    
    var totalBooks: Int { books.count }
    var lentBooks: Int { books.filter { $0.isLent }.count }
    var borrowedBooks: Int { books.filter { $0.isBorrowed }.count }
    var availableBooks: Int { books.filter { !$0.isLent && !$0.isBorrowed }.count }
    var ownedBooks: Int { books.filter { $0.isOwned }.count }
    
    func booksCount(for category: BookCategory) -> Int {
        books.filter { $0.category == category }.count
    }
    
    func overdueLoans() -> [Loan] {
        let now = Date()
        return loans.filter { loan in
            loan.endDate == nil && loan.expectedReturnDate != nil && loan.expectedReturnDate! < now
        }
    }
    
    // MARK: - Archived Books
    
    func deleteArchivedBook(_ archivedBook: ArchivedBook) {
        archivedBooks.removeAll { $0.id == archivedBook.id }
    }
    
    func clearAllArchivedBooks() {
        archivedBooks.removeAll()
    }
    
    var archivedBooksCount: Int { archivedBooks.count }
    
    func archivedBooks(for person: Person) -> [ArchivedBook] {
        archivedBooks.filter { $0.personId == person.id }.sorted { $0.returnDate > $1.returnDate }
    }
}
