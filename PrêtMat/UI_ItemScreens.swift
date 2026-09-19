import SwiftUI
import PhotosUI
import AVFoundation
import Vision
import VisionKit

// MARK: - ISBN Barcode Scanner
struct BarcodeScannerView: UIViewControllerRepresentable {
    @Binding var scannedISBN: String?
    @Environment(\.dismiss) private var dismiss
    
    func makeUIViewController(context: Context) -> BarcodeScannerViewController {
        let controller = BarcodeScannerViewController()
        controller.delegate = context.coordinator
        return controller
    }
    
    func updateUIViewController(_ uiViewController: BarcodeScannerViewController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, BarcodeScannerDelegate {
        let parent: BarcodeScannerView
        
        init(_ parent: BarcodeScannerView) {
            self.parent = parent
        }
        
        func didFindBarcode(_ code: String) {
            parent.scannedISBN = code
            parent.dismiss()
        }
        
        func didFailWithError(_ error: Error) {
            parent.dismiss()
        }
    }
}

protocol BarcodeScannerDelegate: AnyObject {
    func didFindBarcode(_ code: String)
    func didFailWithError(_ error: Error)
}

class BarcodeScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    weak var delegate: BarcodeScannerDelegate?
    
    private var captureSession: AVCaptureSession?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var hasFoundCode = false
    
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupCamera()
        setupOverlay()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if captureSession?.isRunning == false {
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                self?.captureSession?.startRunning()
            }
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if captureSession?.isRunning == true {
            captureSession?.stopRunning()
        }
    }
    
    private func setupCamera() {
        let session = AVCaptureSession()
        
        guard let videoCaptureDevice = AVCaptureDevice.default(for: .video) else {
            delegate?.didFailWithError(NSError(domain: "Scanner", code: 1, userInfo: [NSLocalizedDescriptionKey: "Caméra non disponible"]))
            return
        }
        
        do {
            let videoInput = try AVCaptureDeviceInput(device: videoCaptureDevice)
            if session.canAddInput(videoInput) {
                session.addInput(videoInput)
            }
            
            let metadataOutput = AVCaptureMetadataOutput()
            if session.canAddOutput(metadataOutput) {
                session.addOutput(metadataOutput)
                metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
                metadataOutput.metadataObjectTypes = [.ean13, .ean8]
            }
            
            let previewLayer = AVCaptureVideoPreviewLayer(session: session)
            previewLayer.frame = view.layer.bounds
            previewLayer.videoGravity = .resizeAspectFill
            view.layer.addSublayer(previewLayer)
            self.previewLayer = previewLayer
            
            captureSession = session
            
            DispatchQueue.global(qos: .userInitiated).async {
                session.startRunning()
            }
        } catch {
            delegate?.didFailWithError(error)
        }
    }
    
    private func setupOverlay() {
        // Zone de scan au centre
        let overlayView = UIView(frame: view.bounds)
        overlayView.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        
        let scanAreaSize = CGSize(width: 280, height: 150)
        let scanAreaOrigin = CGPoint(
            x: (view.bounds.width - scanAreaSize.width) / 2,
            y: (view.bounds.height - scanAreaSize.height) / 2 - 50
        )
        let scanArea = CGRect(origin: scanAreaOrigin, size: scanAreaSize)
        
        // Créer un trou transparent
        let path = UIBezierPath(rect: overlayView.bounds)
        let scanPath = UIBezierPath(roundedRect: scanArea, cornerRadius: 12)
        path.append(scanPath)
        path.usesEvenOddFillRule = true
        
        let maskLayer = CAShapeLayer()
        maskLayer.path = path.cgPath
        maskLayer.fillRule = .evenOdd
        overlayView.layer.mask = maskLayer
        
        view.addSubview(overlayView)
        
        // Bordure de la zone de scan
        let borderView = UIView(frame: scanArea)
        borderView.backgroundColor = .clear
        borderView.layer.borderColor = UIColor.white.cgColor
        borderView.layer.borderWidth = 3
        borderView.layer.cornerRadius = 12
        view.addSubview(borderView)
        
        // Label d'instruction
        let label = UILabel()
        label.text = "Placez le code-barres ISBN dans le cadre"
        label.textColor = .white
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 16, weight: .medium)
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.topAnchor.constraint(equalTo: borderView.bottomAnchor, constant: 30)
        ])
        
        // Icône de code-barres
        let iconLabel = UILabel()
        iconLabel.text = "📖"
        iconLabel.font = .systemFont(ofSize: 40)
        iconLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(iconLabel)
        
        NSLayoutConstraint.activate([
            iconLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            iconLabel.bottomAnchor.constraint(equalTo: borderView.topAnchor, constant: -20)
        ])
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.layer.bounds
    }
    
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard !hasFoundCode else { return }
        
        if let metadataObject = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
           let stringValue = metadataObject.stringValue {
            hasFoundCode = true
            
            // Vibration de confirmation
            AudioServicesPlaySystemSound(SystemSoundID(kSystemSoundID_Vibrate))
            
            captureSession?.stopRunning()
            delegate?.didFindBarcode(stringValue)
        }
    }
}

// MARK: - ISBN Book Info Service (Open Library API)
struct BookInfo {
    var title: String
    var author: String
    var summary: String
    var yearPublished: Int?
    var numberOfPages: Int?
    var coverURL: String?
    var isbn: String?
}

class ISBNLookupService {
    static func lookupBook(isbn: String, completion: @escaping (BookInfo?) -> Void) {
        let cleanISBN = isbn.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: " ", with: "")
        let urlString = "https://openlibrary.org/api/books?bibkeys=ISBN:\(cleanISBN)&format=json&jscmd=data"
        
        guard let url = URL(string: urlString) else {
            completion(nil)
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            guard let data = data, error == nil else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let bookData = json["ISBN:\(cleanISBN)"] as? [String: Any] {
                    
                    let title = bookData["title"] as? String ?? ""
                    
                    var author = ""
                    if let authors = bookData["authors"] as? [[String: Any]],
                       let firstAuthor = authors.first,
                       let authorName = firstAuthor["name"] as? String {
                        author = authorName
                    }
                    
                    var summary = ""
                    if let subjects = bookData["subjects"] as? [[String: Any]] {
                        let subjectNames = subjects.prefix(3).compactMap { $0["name"] as? String }
                        summary = subjectNames.joined(separator: ", ")
                    }
                    
                    var year: Int?
                    if let publishDate = bookData["publish_date"] as? String {
                        // Extraire l'année (format peut être "2020" ou "January 1, 2020")
                        let numbers = publishDate.components(separatedBy: CharacterSet.decimalDigits.inverted).filter { $0.count == 4 }
                        if let yearString = numbers.first {
                            year = Int(yearString)
                        }
                    }
                    
                    let pages = bookData["number_of_pages"] as? Int
                    
                    var coverURL: String?
                    if let cover = bookData["cover"] as? [String: String] {
                        coverURL = cover["large"] ?? cover["medium"] ?? cover["small"]
                    }
                    
                    let bookInfo = BookInfo(
                        title: title,
                        author: author,
                        summary: summary,
                        yearPublished: year,
                        numberOfPages: pages,
                        coverURL: coverURL
                    )
                    
                    DispatchQueue.main.async { completion(bookInfo) }
                } else {
                    DispatchQueue.main.async { completion(nil) }
                }
            } catch {
                DispatchQueue.main.async { completion(nil) }
            }
        }.resume()
    }
    
    static func downloadCoverImage(from urlString: String, completion: @escaping (Data?) -> Void) {
        guard let url = URL(string: urlString) else {
            completion(nil)
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, _, _ in
            // Redimensionnement avant stockage (cf. CoverImageProcessor)
            let prepared = data.flatMap(CoverImageProcessor.prepare)
            DispatchQueue.main.async {
                completion(prepared)
            }
        }.resume()
    }
}

// MARK: - Cover Recognition Service (Google Books API)
class CoverRecognitionService {
    static func searchBook(title: String, author: String? = nil, completion: @escaping ([BookInfo]) -> Void) {
        var query = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if let author = author, !author.isEmpty {
            query += "+inauthor:\(author.trimmingCharacters(in: .whitespacesAndNewlines))"
        }
        
        guard let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://www.googleapis.com/books/v1/volumes?q=\(encodedQuery)&maxResults=5&langRestrict=fr") else {
            completion([])
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            guard let data = data, error == nil else {
                DispatchQueue.main.async { completion([]) }
                return
            }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let items = json["items"] as? [[String: Any]] {
                    
                    var results: [BookInfo] = []
                    
                    for item in items {
                        guard let volumeInfo = item["volumeInfo"] as? [String: Any] else { continue }
                        
                        let title = volumeInfo["title"] as? String ?? ""
                        let authors = volumeInfo["authors"] as? [String] ?? []
                        let author = authors.first ?? ""
                        let description = volumeInfo["description"] as? String ?? ""
                        let publishedDate = volumeInfo["publishedDate"] as? String ?? ""
                        let pageCount = volumeInfo["pageCount"] as? Int
                        
                        var year: Int?
                        if publishedDate.count >= 4 {
                            year = Int(String(publishedDate.prefix(4)))
                        }
                        
                        var coverURL: String?
                        if let imageLinks = volumeInfo["imageLinks"] as? [String: String] {
                            coverURL = imageLinks["thumbnail"]?.replacingOccurrences(of: "http://", with: "https://")
                        }
                        
                        // Récupérer l'ISBN
                        var isbn: String?
                        if let identifiers = volumeInfo["industryIdentifiers"] as? [[String: String]] {
                            for id in identifiers {
                                if id["type"] == "ISBN_13" {
                                    isbn = id["identifier"]
                                    break
                                } else if id["type"] == "ISBN_10" && isbn == nil {
                                    isbn = id["identifier"]
                                }
                            }
                        }
                        
                        var bookInfo = BookInfo(
                            title: title,
                            author: author,
                            summary: description,
                            yearPublished: year,
                            numberOfPages: pageCount,
                            coverURL: coverURL
                        )
                        // Stocker l'ISBN dans summary temporairement si disponible
                        if let isbn = isbn {
                            bookInfo.isbn = isbn
                        }
                        
                        results.append(bookInfo)
                    }
                    
                    DispatchQueue.main.async { completion(results) }
                } else {
                    DispatchQueue.main.async { completion([]) }
                }
            } catch {
                DispatchQueue.main.async { completion([]) }
            }
        }.resume()
    }
    
    // Analyser le texte OCR pour extraire titre et auteur - VERSION AMÉLIORÉE
    static func parseOCRText(_ text: String) -> (title: String, author: String, allLines: [String]) {
        var lines = text.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && $0.count > 2 }
        
        guard !lines.isEmpty else { return ("", "", []) }
        
        // Filtrer les lignes qui ressemblent à du bruit (trop de caractères spéciaux)
        lines = lines.filter { line in
            let alphanumericCount = line.filter { $0.isLetter || $0.isNumber || $0 == " " }.count
            return Double(alphanumericCount) / Double(line.count) > 0.7
        }
        
        guard !lines.isEmpty else { return ("", "", []) }
        
        // Trier les lignes par longueur (les titres sont souvent les plus longs)
        let sortedByLength = lines.sorted { $0.count > $1.count }
        
        // Le titre est probablement une des lignes les plus longues dans les 3 premières
        var title = ""
        var author = ""
        
        // Prendre la ligne la plus longue parmi les 3 premières comme titre potentiel
        if let firstLongLine = sortedByLength.first {
            title = firstLongLine
        }
        
        // Chercher un auteur potentiel (nom avec format "Prénom Nom" ou "NOM Prénom")
        for line in lines {
            if line != title {
                let words = line.components(separatedBy: " ").filter { !$0.isEmpty }
                // Un auteur a généralement 2-4 mots, commence par majuscule
                if words.count >= 2 && words.count <= 5 {
                    let allCapitalized = words.allSatisfy { word in
                        guard let first = word.first else { return false }
                        return first.isUppercase || first.isNumber
                    }
                    if allCapitalized && line.count < 40 {
                        author = line
                        break
                    }
                }
            }
        }
        
        return (title, author, lines)
    }
    
    // Recherche multiple avec différentes stratégies - TOUTES les lignes sont testées
    static func smartSearch(ocrText: String, completion: @escaping ([BookInfo]) -> Void) {
        let parsed = parseOCRText(ocrText)
        var allQueries: [String] = []
        
        // STRATÉGIE CLÉE: Essayer CHAQUE ligne détectée comme recherche
        // Car on ne sait pas si c'est le titre ou l'auteur qui est en grand
        for line in parsed.allLines.prefix(5) {
            let cleanLine = line.trimmingCharacters(in: .whitespaces)
            if cleanLine.count >= 3 && cleanLine.count < 80 {
                // Ajouter la ligne telle quelle
                allQueries.append(cleanLine)
                
                // Si ça ressemble à un nom d'auteur (2-4 mots), chercher aussi avec "inauthor:"
                let words = cleanLine.components(separatedBy: " ").filter { !$0.isEmpty }
                if words.count >= 2 && words.count <= 4 && cleanLine.count < 35 {
                    allQueries.append("inauthor:\(cleanLine)")
                }
            }
        }
        
        // Combinaisons de 2 lignes (titre + auteur ou auteur + titre)
        if parsed.allLines.count >= 2 {
            let line1 = parsed.allLines[0]
            let line2 = parsed.allLines[1]
            allQueries.append("\(line1) \(line2)")
            allQueries.append("\(line2) \(line1)")
        }
        
        // Premiers mots de chaque ligne
        for line in parsed.allLines.prefix(3) {
            let words = line.components(separatedBy: " ").prefix(3)
            if words.count >= 2 {
                allQueries.append(words.joined(separator: " "))
            }
        }
        
        // Dédupliquer et limiter
        var uniqueQueries: [String] = []
        var seen = Set<String>()
        for query in allQueries {
            let key = query.lowercased()
            if !seen.contains(key) {
                seen.insert(key)
                uniqueQueries.append(query)
            }
        }
        
        guard !uniqueQueries.isEmpty else {
            completion([])
            return
        }
        
        // Lancer les recherches en parallèle (max 6 pour éviter trop de requêtes)
        let group = DispatchGroup()
        var allResults: [BookInfo] = []
        let lock = NSLock()
        
        for query in uniqueQueries.prefix(6) {
            group.enter()
            searchBookSimple(query: query) { results in
                lock.lock()
                allResults.append(contentsOf: results)
                lock.unlock()
                group.leave()
            }
        }
        
        group.notify(queue: .main) {
            // Dédupliquer par titre (ignorer la casse)
            var seenTitles = Set<String>()
            let uniqueResults = allResults.filter { book in
                let key = book.title.lowercased()
                if seenTitles.contains(key) {
                    return false
                }
                seenTitles.insert(key)
                return true
            }
            completion(Array(uniqueResults.prefix(10)))
        }
    }
    
    // Recherche simplifiée - utilise Open Library (gratuit, sans quota)
    // Fait une recherche générale ET une recherche par auteur en parallèle
    static func searchBookSimple(query: String, completion: @escaping ([BookInfo]) -> Void) {
        let cleanQuery = query
            .replacingOccurrences(of: "\"", with: "")
            .replacingOccurrences(of: "'", with: "")
            .trimmingCharacters(in: .whitespaces)
        
        guard !cleanQuery.isEmpty else {
            completion([])
            return
        }
        
        let group = DispatchGroup()
        var allResults: [BookInfo] = []
        let lock = NSLock()
        
        // Recherche générale (titre, etc.)
        group.enter()
        if let encodedQuery = cleanQuery.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
           let url = URL(string: "https://openlibrary.org/search.json?q=\(encodedQuery)&limit=8") {
            print("🔍 Open Library (général): \(url)")
            performOpenLibrarySearch(url: url) { results in
                lock.lock()
                allResults.append(contentsOf: results)
                lock.unlock()
                group.leave()
            }
        } else {
            group.leave()
        }
        
        // Recherche par auteur spécifiquement
        group.enter()
        if let encodedQuery = cleanQuery.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
           let authorUrl = URL(string: "https://openlibrary.org/search.json?author=\(encodedQuery)&limit=8&sort=editions") {
            print("🔍 Open Library (auteur): \(authorUrl)")
            performOpenLibrarySearch(url: authorUrl) { results in
                lock.lock()
                allResults.append(contentsOf: results)
                lock.unlock()
                group.leave()
            }
        } else {
            group.leave()
        }
        
        group.notify(queue: .main) {
            // Dédupliquer par titre (ignorer la casse)
            var seenTitles = Set<String>()
            let uniqueResults = allResults.filter { book in
                let key = book.title.lowercased()
                if seenTitles.contains(key) { return false }
                seenTitles.insert(key)
                return true
            }
            
            print("✅ Open Library: Total \(uniqueResults.count) résultats uniques")
            completion(Array(uniqueResults.prefix(12)))
        }
    }
    
    // Helper pour effectuer une recherche Open Library
    private static func performOpenLibrarySearch(url: URL, completion: @escaping ([BookInfo]) -> Void) {
        URLSession.shared.dataTask(with: url) { data, response, error in
            if let error = error {
                print("❌ Open Library Error: \(error.localizedDescription)")
                completion([])
                return
            }
            
            guard let data = data else {
                print("❌ Open Library: No data")
                completion([])
                return
            }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let docs = json["docs"] as? [[String: Any]] {
                    
                    var results: [BookInfo] = []
                    
                    for doc in docs {
                        let title = doc["title"] as? String ?? ""
                        let authors = doc["author_name"] as? [String] ?? []
                        let author = authors.first ?? ""
                        let firstPublishYear = doc["first_publish_year"] as? Int
                        let numberOfPages = doc["number_of_pages_median"] as? Int
                        
                        // Construire l'URL de la couverture
                        var coverURL: String? = nil
                        if let coverId = doc["cover_i"] as? Int {
                            coverURL = "https://covers.openlibrary.org/b/id/\(coverId)-M.jpg"
                        }
                        
                        // Récupérer l'ISBN
                        var isbn: String? = nil
                        if let isbns = doc["isbn"] as? [String], let firstIsbn = isbns.first {
                            isbn = firstIsbn
                        }
                        
                        // Ne pas ajouter les livres sans titre
                        guard !title.isEmpty else { continue }
                        
                        var bookInfo = BookInfo(
                            title: title,
                            author: author,
                            summary: "",
                            yearPublished: firstPublishYear,
                            numberOfPages: numberOfPages,
                            coverURL: coverURL
                        )
                        bookInfo.isbn = isbn
                        results.append(bookInfo)
                    }
                    
                    completion(results)
                } else {
                    completion([])
                }
            } catch {
                print("❌ Open Library Parse Error: \(error)")
                completion([])
            }
        }.resume()
    }
}

// MARK: - ISBN Scanner View
struct ISBNScannerView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var isbn: String
    @Binding var title: String
    @Binding var author: String
    @Binding var summary: String
    @Binding var yearPublished: String
    @Binding var numberOfPages: String
    @Binding var coverImageData: Data?
    
    @State private var showingBarcodeScanner = false
    @State private var scannedISBN: String?
    @State private var isLookingUp = false
    @State private var lookupResult: BookInfo?
    @State private var lookupFailed = false
    @State private var manualISBN = ""
    
    private var cameraAvailable: Bool {
        AVCaptureDevice.default(for: .video) != nil
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                if isLookingUp {
                    // Recherche en cours
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.5)
                        Text("Recherche des informations...")
                            .foregroundColor(.secondary)
                    }
                    .frame(maxHeight: .infinity)
                } else if let result = lookupResult {
                    // Résultat trouvé
                    ScrollView {
                        VStack(spacing: 16) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 60))
                                .foregroundColor(.green)
                            
                            Text("Livre trouvé !")
                                .font(.title2)
                                .bold()
                            
                            VStack(alignment: .leading, spacing: 12) {
                                InfoRow(label: "ISBN", value: scannedISBN ?? manualISBN)
                                InfoRow(label: "Titre", value: result.title)
                                InfoRow(label: "Auteur", value: result.author)
                                if let year = result.yearPublished {
                                    InfoRow(label: "Année", value: "\(year)")
                                }
                                if let pages = result.numberOfPages {
                                    InfoRow(label: "Pages", value: "\(pages)")
                                }
                            }
                            .padding()
                            .background(Color(.systemGray6))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            
                            Button {
                                applyResult()
                            } label: {
                                Label("Utiliser ces informations", systemImage: "checkmark")
                                    .frame(maxWidth: .infinity)
                                    .padding()
                            }
                            .buttonStyle(.borderedProminent)
                            
                            Button {
                                lookupResult = nil
                                scannedISBN = nil
                                manualISBN = ""
                            } label: {
                                Text("Scanner un autre livre")
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding()
                    }
                } else if lookupFailed {
                    // Recherche échouée
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.orange)
                        
                        Text("Livre non trouvé")
                            .font(.title2)
                            .bold()
                        
                        Text("ISBN: \(scannedISBN ?? manualISBN)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        Text("Ce livre n'a pas été trouvé dans la base de données. L'ISBN a été copié, vous pouvez saisir les autres informations manuellement.")
                            .multilineTextAlignment(.center)
                            .foregroundColor(.secondary)
                            .padding(.horizontal)
                        
                        Button {
                            isbn = scannedISBN ?? manualISBN
                            dismiss()
                        } label: {
                            Label("Utiliser l'ISBN", systemImage: "checkmark")
                                .frame(maxWidth: .infinity)
                                .padding()
                        }
                        .buttonStyle(.borderedProminent)
                        
                        Button {
                            lookupFailed = false
                            scannedISBN = nil
                            manualISBN = ""
                        } label: {
                            Text("Réessayer")
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding()
                    .frame(maxHeight: .infinity)
                } else {
                    // État initial
                    VStack(spacing: 24) {
                        Image(systemName: "barcode.viewfinder")
                            .font(.system(size: 80))
                            .foregroundColor(.blue)
                        
                        Text("Scanner l'ISBN")
                            .font(.title2)
                            .bold()
                        
                        Text("Scannez le code-barres du livre ou saisissez l'ISBN manuellement")
                            .multilineTextAlignment(.center)
                            .foregroundColor(.secondary)
                            .padding(.horizontal)
                        
                        VStack(spacing: 12) {
                            if cameraAvailable {
                                Button {
                                    showingBarcodeScanner = true
                                } label: {
                                    Label("Scanner le code-barres", systemImage: "barcode.viewfinder")
                                        .frame(maxWidth: .infinity)
                                        .padding()
                                }
                                .buttonStyle(.borderedProminent)
                            }
                            
                            Divider()
                                .padding(.vertical, 8)
                            
                            Text("Ou saisir manuellement :")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            HStack {
                                TextField("ISBN (ex: 9782070360024)", text: $manualISBN)
                                    .textFieldStyle(.roundedBorder)
                                    .keyboardType(.numberPad)
                                
                                Button {
                                    lookupISBN(manualISBN)
                                } label: {
                                    Image(systemName: "magnifyingglass")
                                        .padding(10)
                                        .background(Color.blue)
                                        .foregroundColor(.white)
                                        .clipShape(Circle())
                                }
                                .disabled(manualISBN.count < 10)
                            }
                        }
                        .padding(.horizontal, 30)
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .padding()
            .navigationTitle("ISBN")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
            .fullScreenCover(isPresented: $showingBarcodeScanner) {
                ZStack {
                    BarcodeScannerView(scannedISBN: $scannedISBN)
                        .ignoresSafeArea()
                    
                    VStack {
                        HStack {
                            Spacer()
                            Button {
                                showingBarcodeScanner = false
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 30))
                                    .foregroundColor(.white)
                                    .padding()
                            }
                        }
                        Spacer()
                    }
                }
            }
            .onChange(of: scannedISBN) { newValue in
                if let isbn = newValue {
                    lookupISBN(isbn)
                }
            }
        }
    }
    
    private func lookupISBN(_ isbnValue: String) {
        isLookingUp = true
        lookupFailed = false
        
        ISBNLookupService.lookupBook(isbn: isbnValue) { result in
            isLookingUp = false
            if let result = result, !result.title.isEmpty {
                lookupResult = result
            } else {
                lookupFailed = true
            }
        }
    }
    
    private func applyResult() {
        guard let result = lookupResult else { return }
        
        isbn = scannedISBN ?? manualISBN
        title = result.title
        author = result.author
        if !result.summary.isEmpty {
            summary = result.summary
        }
        if let year = result.yearPublished {
            yearPublished = String(year)
        }
        if let pages = result.numberOfPages {
            numberOfPages = String(pages)
        }
        
        // Télécharger la couverture si disponible
        if let coverURL = result.coverURL {
            ISBNLookupService.downloadCoverImage(from: coverURL) { data in
                if let data = data {
                    coverImageData = data
                }
            }
        }
        
        dismiss()
    }
}

struct InfoRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
                .frame(width: 60, alignment: .leading)
            Text(value)
                .bold()
            Spacer()
        }
    }
}

// MARK: - Book Search View (recherche par titre/auteur + Gemini AI)
struct CoverRecognitionView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var title: String
    @Binding var author: String
    @Binding var summary: String
    @Binding var isbn: String
    @Binding var yearPublished: String
    @Binding var numberOfPages: String
    @Binding var coverImageData: Data?
    
    @State private var selectedTab = 0
    @State private var searchQuery = ""
    @State private var isSearching = false
    @State private var searchResults: [BookInfo] = []
    @State private var selectedBook: BookInfo?
    @State private var hasSearched = false
    @FocusState private var isSearchFieldFocused: Bool
    
    // Gemini states
    @State private var showingCamera = false
    @State private var showingPhotoPicker = false
    @State private var capturedImage: UIImage?
    @State private var isAnalyzing = false
    @State private var geminiResult: GeminiService.BookAnalysisResult?
    @State private var geminiError: String?
    @State private var showingSettings = false
    
    private var hasGeminiKey: Bool {
        GeminiService.shared.hasAPIKey
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if let book = selectedBook {
                    bookFoundView(book)
                } else if let result = geminiResult, !result.title.isEmpty {
                    geminiResultView(result)
                } else {
                    // Onglets
                    Picker("Mode", selection: $selectedTab) {
                        Text("🔍 Recherche").tag(0)
                        Text("📷 Photo IA").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .padding()
                    
                    if selectedTab == 0 {
                        searchView
                    } else {
                        geminiView
                    }
                }
            }
            .navigationTitle(selectedTab == 0 ? "Rechercher" : "Scanner")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
            .sheet(isPresented: $showingCamera) {
                ImagePickerForGemini(image: $capturedImage, sourceType: .camera)
            }
            .sheet(isPresented: $showingPhotoPicker) {
                ImagePickerForGemini(image: $capturedImage, sourceType: .photoLibrary)
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
            .onChange(of: capturedImage) { newValue in
                if newValue != nil {
                    analyzeWithGemini()
                }
            }
        }
    }
    
    // MARK: - Search View (texte)
    
    private var searchView: some View {
        VStack(spacing: 20) {
            // Search field
            HStack(spacing: 12) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    
                    TextField("Titre ou auteur...", text: $searchQuery)
                        .textFieldStyle(.plain)
                        .focused($isSearchFieldFocused)
                        .submitLabel(.search)
                        .onSubmit {
                            performSearch()
                        }
                    
                    if !searchQuery.isEmpty {
                        Button {
                            searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(12)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                
                Button {
                    performSearch()
                } label: {
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(searchQuery.count >= 2 ? LinearGradient(colors: [.blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing) : LinearGradient(colors: [.gray, .gray], startPoint: .topLeading, endPoint: .bottomTrailing))
                }
                .disabled(searchQuery.count < 2)
            }
            .padding(.horizontal, 20)
            
            // Results
            if isSearching {
                Spacer()
                ProgressView("Recherche...")
                Spacer()
            } else if !searchResults.isEmpty {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(searchResults.indices, id: \.self) { index in
                            bookResultRow(searchResults[index])
                        }
                    }
                    .padding(.horizontal, 20)
                }
            } else if hasSearched {
                Spacer()
                VStack(spacing: 12) {
                    Image(systemName: "book.closed")
                        .font(.system(size: 50))
                        .foregroundColor(.secondary)
                    Text("Aucun résultat")
                        .font(.headline)
                }
                Spacer()
            } else {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "text.magnifyingglass")
                        .font(.system(size: 50))
                        .foregroundColor(.secondary)
                    Text("Tapez le titre ou l'auteur")
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
        }
        .onAppear {
            isSearchFieldFocused = true
        }
    }
    
    // MARK: - Gemini View (photo IA)
    
    private var geminiView: some View {
        VStack(spacing: 20) {
            if !hasGeminiKey {
                // Pas de clé API configurée
                VStack(spacing: 16) {
                    Spacer()
                    
                    ZStack {
                        Circle()
                            .fill(Color.orange.opacity(0.2))
                            .frame(width: 100, height: 100)
                        Image(systemName: "key.fill")
                            .font(.system(size: 44))
                            .foregroundColor(.orange)
                    }
                    
                    Text("Configuration requise")
                        .font(.title2)
                        .bold()
                    
                    Text("Pour utiliser la reconnaissance par photo, vous devez configurer une clé API Gemini.")
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 30)
                    
                    Button {
                        showingSettings = true
                    } label: {
                        Label("Configurer", systemImage: "gearshape")
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.horizontal, 40)
                    
                    Spacer()
                }
            } else if isAnalyzing {
                // Analyse en cours
                VStack(spacing: 16) {
                    Spacer()
                    
                    if let image = capturedImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(height: 200)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.blue, lineWidth: 2)
                            )
                    }
                    
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Gemini analyse la couverture...")
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    
                    Spacer()
                }
            } else if let error = geminiError {
                // Erreur
                VStack(spacing: 16) {
                    Spacer()
                    
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 50))
                        .foregroundColor(.orange)
                    
                    Text("Erreur")
                        .font(.title2)
                        .bold()
                    
                    Text(error)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 30)
                    
                    Button {
                        geminiError = nil
                        capturedImage = nil
                    } label: {
                        Label("Réessayer", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.bordered)
                    
                    Spacer()
                }
            } else {
                // État initial - choisir photo
                VStack(spacing: 24) {
                    Spacer()
                    
                    ZStack {
                        Circle()
                            .fill(LinearGradient(colors: [.blue.opacity(0.2), .purple.opacity(0.2)], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 120, height: 120)
                        
                        Image(systemName: "sparkles")
                            .font(.system(size: 50))
                            .foregroundStyle(LinearGradient(colors: [.blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                    }
                    
                    VStack(spacing: 8) {
                        Text("Reconnaissance IA")
                            .font(.title2)
                            .bold()
                        
                        Text("Prenez en photo la couverture du livre. Gemini identifiera le titre et l'auteur automatiquement.")
                            .multilineTextAlignment(.center)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 30)
                    }
                    
                    Spacer()
                    
                    VStack(spacing: 12) {
                        Button {
                            showingCamera = true
                        } label: {
                            Label("Prendre une photo", systemImage: "camera.fill")
                                .frame(maxWidth: .infinity)
                                .padding()
                        }
                        .buttonStyle(.borderedProminent)
                        
                        Button {
                            showingPhotoPicker = true
                        } label: {
                            Label("Choisir une image", systemImage: "photo.fill")
                                .frame(maxWidth: .infinity)
                                .padding()
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal, 40)
                    .padding(.bottom, 40)
                }
            }
        }
    }
    
    // MARK: - Result Views
    
    private func bookResultRow(_ book: BookInfo) -> some View {
        Button {
            selectedBook = book
        } label: {
            HStack(spacing: 12) {
                if let coverURL = book.coverURL {
                    AsyncImage(url: URL(string: coverURL)) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Rectangle().fill(Color.gray.opacity(0.2))
                            .overlay(Image(systemName: "book.closed").foregroundColor(.gray))
                    }
                    .frame(width: 50, height: 70)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                } else {
                    Rectangle().fill(Color.gray.opacity(0.2))
                        .frame(width: 50, height: 70)
                        .overlay(Image(systemName: "book.closed").foregroundColor(.gray))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(book.title)
                        .font(.subheadline).fontWeight(.medium)
                        .foregroundColor(.primary).lineLimit(2)
                    if !book.author.isEmpty {
                        Text(book.author).font(.caption).foregroundColor(.secondary)
                    }
                    if let year = book.yearPublished {
                        Text("\(year)").font(.caption2).foregroundColor(.secondary)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundColor(.secondary)
            }
            .padding(12)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
    
    private func geminiResultView(_ result: GeminiService.BookAnalysisResult) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.green)
                
                Text("Livre identifié !")
                    .font(.title2)
                    .bold()
                
                // Image capturée
                if let image = capturedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 150)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                
                // Infos
                VStack(alignment: .leading, spacing: 12) {
                    InfoRow(label: "Titre", value: result.title)
                    if !result.author.isEmpty {
                        InfoRow(label: "Auteur", value: result.author)
                    }
                    if let year = result.yearPublished {
                        InfoRow(label: "Année", value: "\(year)")
                    }
                    if let isbn = result.isbn, !isbn.isEmpty {
                        InfoRow(label: "ISBN", value: isbn)
                    }
                }
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                
                Button {
                    applyGeminiResult(result)
                } label: {
                    Label("Utiliser ces informations", systemImage: "checkmark")
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .buttonStyle(.borderedProminent)
                
                Button {
                    // Chercher plus d'infos sur Google Books
                    searchQuery = result.title
                    selectedTab = 0
                    geminiResult = nil
                    capturedImage = nil
                    performSearch()
                } label: {
                    Label("Chercher plus d'infos", systemImage: "magnifyingglass")
                }
                .buttonStyle(.bordered)
                
                Button {
                    geminiResult = nil
                    capturedImage = nil
                } label: {
                    Text("Scanner une autre couverture")
                }
                .buttonStyle(.bordered)
            }
            .padding()
        }
    }
    
    private func bookFoundView(_ book: BookInfo) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.green)
                
                Text("Livre trouvé !")
                    .font(.title2)
                    .bold()
                
                if let coverURL = book.coverURL {
                    AsyncImage(url: URL(string: coverURL)) { image in
                        image.resizable().aspectRatio(contentMode: .fit)
                    } placeholder: {
                        Rectangle().fill(Color.gray.opacity(0.2)).overlay(ProgressView())
                    }
                    .frame(height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                
                VStack(alignment: .leading, spacing: 12) {
                    InfoRow(label: "Titre", value: book.title)
                    if !book.author.isEmpty { InfoRow(label: "Auteur", value: book.author) }
                    if let year = book.yearPublished { InfoRow(label: "Année", value: "\(year)") }
                    if let pages = book.numberOfPages { InfoRow(label: "Pages", value: "\(pages)") }
                    if let isbn = book.isbn { InfoRow(label: "ISBN", value: isbn) }
                }
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                
                Button {
                    applyBookInfo(book)
                } label: {
                    Label("Utiliser ce livre", systemImage: "checkmark")
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .buttonStyle(.borderedProminent)
                
                Button { selectedBook = nil } label: { Text("Choisir un autre") }
                .buttonStyle(.bordered)
            }
            .padding()
        }
    }
    
    // MARK: - Actions
    
    private func performSearch() {
        guard searchQuery.count >= 2 else { return }
        isSearching = true
        hasSearched = true
        searchResults = []
        isSearchFieldFocused = false
        
        CoverRecognitionService.searchBookSimple(query: searchQuery) { results in
            isSearching = false
            searchResults = results
        }
    }
    
    private func analyzeWithGemini() {
        guard let image = capturedImage else { return }
        isAnalyzing = true
        geminiError = nil
        geminiResult = nil
        
        GeminiService.shared.analyzeBookCover(image: image) { result in
            isAnalyzing = false
            switch result {
            case .success(let bookResult):
                if bookResult.title.isEmpty {
                    geminiError = "Impossible d'identifier le livre sur cette image. Essayez avec une photo plus nette de la couverture."
                } else {
                    geminiResult = bookResult
                }
            case .failure(let error):
                geminiError = error.localizedDescription
            }
        }
    }
    
    private func applyBookInfo(_ book: BookInfo) {
        title = book.title
        author = book.author
        if !book.summary.isEmpty { summary = book.summary }
        if let bookIsbn = book.isbn { isbn = bookIsbn }
        if let year = book.yearPublished { yearPublished = String(year) }
        if let pages = book.numberOfPages { numberOfPages = String(pages) }
        
        if let coverURL = book.coverURL {
            ISBNLookupService.downloadCoverImage(from: coverURL) { data in
                if let data = data { coverImageData = data }
            }
        }
        dismiss()
    }
    
    private func applyGeminiResult(_ result: GeminiService.BookAnalysisResult) {
        title = result.title
        author = result.author
        if let s = result.summary, !s.isEmpty { summary = s }
        if let i = result.isbn { isbn = i }
        if let y = result.yearPublished { yearPublished = String(y) }
        
        // Sauvegarder l'image capturée comme couverture
        if let image = capturedImage, let data = CoverImageProcessor.prepare(image) {
            coverImageData = data
        }
        dismiss()
    }
}

// Image Picker pour Gemini
struct ImagePickerForGemini: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    @Environment(\.dismiss) private var dismiss
    var sourceType: UIImagePickerController.SourceType
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePickerForGemini
        init(_ parent: ImagePickerForGemini) { self.parent = parent }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.image = image
            }
            parent.dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - OCR Text Recognition (Optimisé avec Live Text)
class OCRProcessor {
    /// Utilise le meilleur niveau de reconnaissance disponible
    static func recognizeText(from image: UIImage, completion: @escaping (String?) -> Void) {
        guard let cgImage = image.cgImage else {
            completion(nil)
            return
        }
        
        // Prétraitement de l'image pour améliorer la reconnaissance
        let processedImage = preprocessImage(cgImage)
        
        let request = VNRecognizeTextRequest { request, error in
            guard error == nil,
                  let observations = request.results as? [VNRecognizedTextObservation] else {
                DispatchQueue.main.async {
                    completion(nil)
                }
                return
            }
            
            // Grouper les observations par lignes (même niveau Y approximatif)
            let sortedObservations = observations.sorted { obs1, obs2 in
                // Trier d'abord par Y (haut en bas), puis par X (gauche à droite)
                if abs(obs1.boundingBox.origin.y - obs2.boundingBox.origin.y) < 0.02 {
                    return obs1.boundingBox.origin.x < obs2.boundingBox.origin.x
                }
                return obs1.boundingBox.origin.y > obs2.boundingBox.origin.y
            }
            
            // Extraire le texte reconnu avec meilleure confiance
            var lines: [String] = []
            var currentLine: [String] = []
            var lastY: CGFloat = -1
            
            for observation in sortedObservations {
                // Prendre les 3 meilleurs candidats et choisir le plus pertinent
                guard let topCandidate = observation.topCandidates(3).first else { continue }
                
                let currentY = observation.boundingBox.origin.y
                
                // Nouvelle ligne si Y change significativement
                if lastY != -1 && abs(currentY - lastY) > 0.02 {
                    if !currentLine.isEmpty {
                        lines.append(currentLine.joined(separator: " "))
                        currentLine = []
                    }
                }
                
                currentLine.append(topCandidate.string)
                lastY = currentY
            }
            
            // Ajouter la dernière ligne
            if !currentLine.isEmpty {
                lines.append(currentLine.joined(separator: " "))
            }
            
            let fullText = lines.joined(separator: "\n")
            
            DispatchQueue.main.async {
                completion(fullText.isEmpty ? nil : fullText)
            }
        }
        
        // Configuration optimisée pour le français
        request.recognitionLanguages = ["fr-FR", "en-US"]
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        
        // Utiliser la révision la plus récente disponible
        if #available(iOS 16.0, *) {
            request.revision = VNRecognizeTextRequestRevision3
            request.automaticallyDetectsLanguage = true
        } else {
            request.revision = VNRecognizeTextRequestRevision2
        }
        
        // Options de traitement avec orientation
        let handler = VNImageRequestHandler(cgImage: processedImage, orientation: .up, options: [:])
        
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try handler.perform([request])
            } catch {
                DispatchQueue.main.async {
                    completion(nil)
                }
            }
        }
    }
    
    /// Prétraitement de l'image pour améliorer l'OCR
    private static func preprocessImage(_ cgImage: CGImage) -> CGImage {
        let ciImage = CIImage(cgImage: cgImage)
        let context = CIContext(options: nil)
        
        // Appliquer des filtres pour améliorer le contraste et la netteté
        var outputImage = ciImage
        
        // Améliorer le contraste
        if let contrastFilter = CIFilter(name: "CIColorControls") {
            contrastFilter.setValue(outputImage, forKey: kCIInputImageKey)
            contrastFilter.setValue(1.1, forKey: kCIInputContrastKey)
            contrastFilter.setValue(0.0, forKey: kCIInputBrightnessKey)
            if let result = contrastFilter.outputImage {
                outputImage = result
            }
        }
        
        // Améliorer la netteté
        if let sharpenFilter = CIFilter(name: "CISharpenLuminance") {
            sharpenFilter.setValue(outputImage, forKey: kCIInputImageKey)
            sharpenFilter.setValue(0.5, forKey: kCIInputSharpnessKey)
            if let result = sharpenFilter.outputImage {
                outputImage = result
            }
        }
        
        // Convertir en CGImage
        if let processedCGImage = context.createCGImage(outputImage, from: outputImage.extent) {
            return processedCGImage
        }
        
        return cgImage
    }
}

// MARK: - Document Scanner View (Scanner natif Apple)
struct DocumentScannerView: UIViewControllerRepresentable {
    @Binding var scannedImages: [UIImage]
    @Environment(\.dismiss) private var dismiss
    
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let scanner = VNDocumentCameraViewController()
        scanner.delegate = context.coordinator
        return scanner
    }
    
    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: DocumentScannerView
        
        init(_ parent: DocumentScannerView) {
            self.parent = parent
        }
        
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            var images: [UIImage] = []
            for i in 0..<scan.pageCount {
                images.append(scan.imageOfPage(at: i))
            }
            parent.scannedImages = images
            parent.dismiss()
        }
        
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.dismiss()
        }
        
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            parent.dismiss()
        }
    }
}

// MARK: - OCR Scanner View (Amélioré avec scanner de documents Apple)
struct OCRScannerView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var recognizedText: String
    
    @State private var showingDocumentScanner = false
    @State private var showingCamera = false
    @State private var showingPhotoPicker = false
    @State private var capturedImage: UIImage?
    @State private var scannedImages: [UIImage] = []
    @State private var isProcessing = false
    @State private var processingComplete = false
    @State private var tempImageData: Data?
    
    private var cameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }
    
    private var documentScannerAvailable: Bool {
        VNDocumentCameraViewController.isSupported
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                if isProcessing {
                    // Processing state
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.5)
                        Text("Analyse du texte en cours...")
                            .foregroundColor(.secondary)
                    }
                    .frame(maxHeight: .infinity)
                } else if let image = capturedImage {
                    // Image captured, show preview
                    VStack(spacing: 16) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 300)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.blue, lineWidth: 2)
                            )
                        
                        if processingComplete {
                            VStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 50))
                                    .foregroundColor(.green)
                                Text("Texte reconnu !")
                                    .font(.headline)
                            }
                        }
                        
                        HStack(spacing: 16) {
                            Button {
                                capturedImage = nil
                                processingComplete = false
                            } label: {
                                Label("Reprendre", systemImage: "arrow.counterclockwise")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            
                            Button {
                                processImage()
                            } label: {
                                Label("Analyser", systemImage: "text.viewfinder")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(processingComplete)
                        }
                        .padding(.horizontal)
                    }
                } else {
                    // Initial state - choose source
                    VStack(spacing: 24) {
                        Image(systemName: "text.viewfinder")
                            .font(.system(size: 80))
                            .foregroundColor(.blue)
                        
                        Text("Scanner le résumé")
                            .font(.title2)
                            .bold()
                        
                        Text("Prenez en photo ou sélectionnez une image contenant le résumé du livre")
                            .multilineTextAlignment(.center)
                            .foregroundColor(.secondary)
                            .padding(.horizontal)
                        
                        VStack(spacing: 12) {
                            // Option recommandée : Scanner de documents Apple
                            if documentScannerAvailable {
                                Button {
                                    showingDocumentScanner = true
                                } label: {
                                    VStack(spacing: 4) {
                                        Label("Scanner de documents", systemImage: "doc.text.viewfinder")
                                        Text("Recommandé - Meilleure qualité")
                                            .font(.caption2)
                                            .foregroundColor(.white.opacity(0.8))
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.blue)
                            }
                            
                            if cameraAvailable {
                                Button {
                                    showingCamera = true
                                } label: {
                                    Label("Photo simple", systemImage: "camera.fill")
                                        .frame(maxWidth: .infinity)
                                        .padding()
                                }
                                .buttonStyle(.bordered)
                            }
                            
                            Button {
                                showingPhotoPicker = true
                            } label: {
                                Label("Choisir une image", systemImage: "photo.fill")
                                    .frame(maxWidth: .infinity)
                                    .padding()
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(.horizontal, 40)
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .padding()
            .navigationTitle("Scanner OCR")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if processingComplete {
                        Button("Utiliser") { dismiss() }
                    }
                }
            }
            .fullScreenCover(isPresented: $showingDocumentScanner) {
                DocumentScannerView(scannedImages: $scannedImages)
                    .ignoresSafeArea()
            }
            .onChange(of: scannedImages) { images in
                if let firstImage = images.first {
                    capturedImage = firstImage
                    // Traiter automatiquement après le scan
                    processImage()
                }
            }
            .sheet(isPresented: $showingCamera) {
                OCRImagePicker(image: $capturedImage, sourceType: .camera)
            }
            .sheet(isPresented: $showingPhotoPicker) {
                OCRImagePicker(image: $capturedImage, sourceType: .photoLibrary)
            }
        }
    }
    
    private func processImage() {
        guard let image = capturedImage else { return }
        isProcessing = true
        
        OCRProcessor.recognizeText(from: image) { text in
            isProcessing = false
            if let text = text, !text.isEmpty {
                recognizedText = text
                processingComplete = true
            }
        }
    }
}

// Image picker spécifique pour OCR (retourne UIImage au lieu de Data)
struct OCRImagePicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    @Environment(\.dismiss) private var dismiss
    var sourceType: UIImagePickerController.SourceType
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: OCRImagePicker
        
        init(_ parent: OCRImagePicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.image = image
            }
            parent.dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - Image Picker for Camera
struct ImagePicker: UIViewControllerRepresentable {
    @Binding var imageData: Data?
    @Environment(\.dismiss) private var dismiss
    var sourceType: UIImagePickerController.SourceType
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        
        init(_ parent: ImagePicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                // Redimensionner puis compresser : une photo pleine résolution
                // pesait plusieurs mégaoctets dans le fichier de sauvegarde.
                parent.imageData = CoverImageProcessor.prepare(image)
            }
            parent.dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - Book List View
struct BookListView: View {
    @EnvironmentObject var store: AppDataStore
    @State private var activeSheet: BookListSheet?
    @State private var searchText = ""
    @State private var showingDeleteConfirmation = false
    @State private var bookToDelete: Book?
    @State private var selectedCategory: BookCategory?
    @State private var showOnlyAvailable = false
    @State private var selectedFilter: BookFilter = .all
    @State private var selectedSort: BookSort = .title
    
    enum BookListSheet: Identifiable {
        case addBook
        case addBorrowedBook
        
        var id: Int {
            switch self {
            case .addBook: return 1
            case .addBorrowedBook: return 2
            }
        }
    }
    
    enum BookFilter: String, CaseIterable {
        case all = "Tous"
        case available = "Disponibles"
        case lent = "Prêtés"
        case borrowed = "Empruntés"
    }
    
    enum BookSort: String, CaseIterable {
        case title = "Titre"
        case author = "Auteur"
        case dateAdded = "Date d'ajout"
        case year = "Année"
    }
    
    var filteredBooks: [Book] {
        var result = store.books
        
        if !searchText.isEmpty {
            result = result.filter {
                $0.title.localizedCaseInsensitiveContains(searchText) ||
                $0.author.localizedCaseInsensitiveContains(searchText)
            }
        }
        
        if let category = selectedCategory {
            result = result.filter { $0.category == category }
        }
        
        switch selectedFilter {
        case .all:
            break
        case .available:
            result = result.filter { !$0.isLent && !$0.isBorrowed }
        case .lent:
            result = result.filter { $0.isLent }
        case .borrowed:
            result = result.filter { $0.isBorrowed }
        }
        
        // Appliquer le tri sélectionné
        switch selectedSort {
        case .title:
            return result.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .author:
            return result.sorted { $0.author.localizedCaseInsensitiveCompare($1.author) == .orderedAscending }
        case .dateAdded:
            return result.sorted { $0.dateAdded > $1.dateAdded }
        case .year:
            return result.sorted { ($0.yearPublished ?? 0) > ($1.yearPublished ?? 0) }
        }
    }

    var body: some View {
        List {
            // Statistics header
            Section {
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        StatCard(title: "Total", value: "\(store.totalBooks)", color: .blue, icon: "books.vertical")
                        StatCard(title: "Prêtés", value: "\(store.lentBooks)", color: .orange, icon: "arrow.up.right.circle")
                        StatCard(title: "Empruntés", value: "\(store.borrowedBooks)", color: .purple, icon: "arrow.down.left.circle")
                    }
                    
                    // Boutons d'action
                    HStack(spacing: 12) {
                        Button {
                            activeSheet = .addBook
                        } label: {
                            Label("Ajouter un livre", systemImage: "plus.circle.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.blue)
                                .foregroundColor(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.borderless)
                        
                        Button {
                            activeSheet = .addBorrowedBook
                        } label: {
                            Label("Emprunter", systemImage: "arrow.down.left.circle.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.purple)
                                .foregroundColor(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.borderless)
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            
            // Filter section
            Section {
                Picker("Filtre", selection: $selectedFilter) {
                    ForEach(BookFilter.allCases, id: \.self) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
                
                Picker("Catégorie", selection: $selectedCategory) {
                    Text("Toutes").tag(nil as BookCategory?)
                    ForEach(BookCategory.allCases) { cat in
                        Label(cat.rawValue, systemImage: cat.icon).tag(cat as BookCategory?)
                    }
                }
                
                Picker("Trier par", selection: $selectedSort) {
                    ForEach(BookSort.allCases, id: \.self) { sort in
                        Text(sort.rawValue).tag(sort)
                    }
                }
            }
            
            // Books list
            Section("Mes livres (\(filteredBooks.count))") {
                ForEach(filteredBooks) { book in
                    NavigationLink(destination: BookDetailView(book: book)) {
                        BookRowView(book: book)
                    }
                }
                .onDelete { indexSet in
                    if let index = indexSet.first {
                        bookToDelete = filteredBooks[index]
                        showingDeleteConfirmation = true
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Rechercher un livre ou un auteur")
        .navigationTitle("📚 Ma Bibliothèque")
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .addBook:
                NavigationView {
                    EditBookView(book: nil, isOwned: true)
                }
                .navigationViewStyle(.stack)
            case .addBorrowedBook:
                NavigationView {
                    AddBorrowedBookView()
                }
                .navigationViewStyle(.stack)
            }
        }
        .alert("Supprimer ce livre ?", isPresented: $showingDeleteConfirmation) {
            Button("Annuler", role: .cancel) {
                bookToDelete = nil
            }
            Button("Supprimer", role: .destructive) {
                if let book = bookToDelete {
                    store.deleteBook(book)
                }
                bookToDelete = nil
            }
        } message: {
            if let book = bookToDelete {
                Text("\"\(book.title)\" sera définitivement supprimé de votre bibliothèque.")
            }
        }
    }
}

struct StatCard: View {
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

struct BookRowView: View {
    @EnvironmentObject var store: AppDataStore
    let bookId: UUID
    
    // Récupérer le livre actualisé depuis le store
    private var book: Book? {
        store.books.first(where: { $0.id == bookId })
    }
    
    var body: some View {
        if let book = book {
            HStack(alignment: .top, spacing: 12) {
                // Book cover thumbnail
                if let imageData = book.coverImageData, let uiImage = UIImage(data: imageData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 50, height: 70)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                } else {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(book.category == .manga ? Color.pink.opacity(0.2) : Color.blue.opacity(0.2))
                        .frame(width: 50, height: 70)
                        .overlay {
                            Image(systemName: book.category.icon)
                                .foregroundColor(book.category == .manga ? .pink : .blue)
                                .font(.title3)
                        }
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(book.title)
                        .font(.headline)
                        .lineLimit(2)
                    Text(book.author)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    HStack(spacing: 8) {
                        Label(book.category.rawValue, systemImage: book.category.icon)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        
                        if let place = store.place(for: book) {
                            Label(place.name, systemImage: "location")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 4) {
                    BookStatusBadge(bookId: book.id)
                    Text(book.condition.rawValue)
                        .font(.caption2)
                        .foregroundColor(book.condition.color)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

// Convenience initializer pour compatibilité
extension BookRowView {
    init(book: Book) {
        self.init(bookId: book.id)
    }
}

// MARK: - Book Status Badge (supports lent, borrowed, available)
struct BookStatusBadge: View {
    @EnvironmentObject var store: AppDataStore
    let bookId: UUID
    
    // Récupérer le livre actualisé depuis le store
    private var book: Book? {
        store.books.first(where: { $0.id == bookId })
    }
    
    var body: some View {
        if let book = book {
            Text(book.statusText)
                .font(.caption)
                .fontWeight(.medium)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(book.statusColor.opacity(0.15))
                .foregroundColor(book.statusColor)
                .clipShape(Capsule())
        }
    }
}

// Convenience initializer pour compatibilité
extension BookStatusBadge {
    init(book: Book) {
        self.init(bookId: book.id)
    }
}

// MARK: - Book Detail View
struct BookDetailView: View {
    @EnvironmentObject var store: AppDataStore
    @Environment(\.dismiss) private var dismiss
    let bookId: UUID
    @State private var showingEditBook = false
    @State private var showingCreateLoan = false
    @State private var showingReturnSheet = false
    @State private var showingReturnBorrowingSheet = false
    
    // Récupérer le livre actualisé depuis le store
    private var book: Book? {
        store.books.first(where: { $0.id == bookId })
    }

    var body: some View {
        Group {
            if let book = book {
                bookContent(book: book)
            } else {
                // Le livre n'existe plus (supprimé après retour d'emprunt) - retour automatique
                Color.clear.onAppear { dismiss() }
            }
        }
        .navigationTitle("Détail")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingEditBook = true
                } label: {
                    Image(systemName: "pencil.circle.fill")
                        .font(.title2)
                }
            }
        }
        .sheet(isPresented: $showingEditBook) {
            if let book = book {
                NavigationView {
                    EditBookView(book: book)
                }
                .navigationViewStyle(.stack)
            }
        }
        .sheet(isPresented: $showingCreateLoan) {
            if let book = book {
                NavigationView {
                    CreateLoanView(book: book)
                }
                .navigationViewStyle(.stack)
            }
        }
        .sheet(isPresented: $showingReturnSheet) {
            if let book = book {
                NavigationView {
                    ReturnBookView(book: book)
                }
                .navigationViewStyle(.stack)
            }
        }
        .sheet(isPresented: $showingReturnBorrowingSheet) {
            if let book = book {
                NavigationView {
                    ReturnBorrowedBookView(book: book)
                }
                .navigationViewStyle(.stack)
            }
        }
    }
    
    // Contenu principal de la vue
    @ViewBuilder
    private func bookContent(book: Book) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Book cover
                if let imageData = book.coverImageData, let uiImage = UIImage(data: imageData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .shadow(radius: 8)
                        .frame(maxWidth: .infinity)
                } else {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(LinearGradient(colors: [.blue.opacity(0.3), .purple.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(height: 200)
                        .overlay {
                            VStack(spacing: 12) {
                                Image(systemName: book.category.icon)
                                    .font(.system(size: 50))
                                    .foregroundColor(.white)
                                Text(book.category.rawValue)
                                    .font(.caption)
                                    .foregroundColor(.white.opacity(0.8))
                            }
                        }
                }

                // Title and author
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(book.title)
                                .font(.title)
                                .bold()
                            Text(book.author)
                                .font(.title3)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        BookStatusBadge(bookId: book.id)
                    }
                    
                    // Book info chips
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            InfoChip(icon: book.category.icon, text: book.category.rawValue, color: .blue)
                            InfoChip(icon: "star", text: book.condition.rawValue, color: book.condition.color)
                            if let year = book.yearPublished {
                                InfoChip(icon: "calendar", text: "\(year)", color: .purple)
                            }
                            if let pages = book.numberOfPages {
                                InfoChip(icon: "doc.text", text: "\(pages) p.", color: .gray)
                            }
                        }
                    }
                }

                // Summary section
                if !book.summary.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Résumé")
                            .font(.headline)
                        Text(book.summary)
                            .font(.body)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                // ISBN and location
                VStack(alignment: .leading, spacing: 8) {
                    if let isbn = book.isbn, !isbn.isEmpty {
                        Label("ISBN: \(isbn)", systemImage: "barcode")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    if let place = store.place(for: book) {
                        Label(place.name, systemImage: "location")
                            .foregroundColor(.secondary)
                    }
                }

                Divider()

                // Active loan section - Prêt (j'ai prêté mon livre à quelqu'un)
                if book.isLent,
                   let loan = store.activeLoan(for: book),
                   let person = store.person(for: loan) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "arrow.up.right.circle.fill")
                                .foregroundColor(.orange)
                            Text("Prêt en cours")
                                .font(.headline)
                        }
                        
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Prêté à : \(person.name)", systemImage: "person")
                            Label("Depuis le \(loan.startDate.formatted(date: .abbreviated, time: .omitted))", systemImage: "calendar")
                            
                            if let expected = loan.expectedReturnDate {
                                let isOverdue = expected < Date()
                                HStack {
                                    Image(systemName: isOverdue ? "exclamationmark.triangle.fill" : "calendar.badge.clock")
                                    Text("Retour prévu : \(expected.formatted(date: .abbreviated, time: .omitted))")
                                }
                                .foregroundColor(isOverdue ? .red : .orange)
                            }
                        }
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color.orange.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    Button {
                        showingReturnSheet = true
                    } label: {
                        Label("Marquer comme rendu", systemImage: "checkmark.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                } else if book.isBorrowed {
                    // Borrowed book - show return to owner button
                    if let loan = store.activeLoan(for: book),
                       let person = store.person(for: loan) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Image(systemName: "arrow.down.left.circle.fill")
                                    .foregroundColor(.purple)
                                Text("Livre emprunté")
                                    .font(.headline)
                            }
                            
                            VStack(alignment: .leading, spacing: 6) {
                                Label("Emprunté à : \(person.name)", systemImage: "person")
                                Label("Depuis le \(loan.startDate.formatted(date: .abbreviated, time: .omitted))", systemImage: "calendar")
                                
                                if let expected = loan.expectedReturnDate {
                                    let isOverdue = expected < Date()
                                    HStack {
                                        Image(systemName: isOverdue ? "exclamationmark.triangle.fill" : "calendar.badge.clock")
                                        Text("À rendre avant : \(expected.formatted(date: .abbreviated, time: .omitted))")
                                    }
                                    .foregroundColor(isOverdue ? .red : .purple)
                                }
                            }
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        }
                        .padding()
                        .background(Color.purple.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    
                    Button {
                        showingReturnBorrowingSheet = true
                    } label: {
                        Label("Rendre ce livre", systemImage: "arrow.uturn.left.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.purple)
                } else {
                    // Available book - show lend button
                    Button {
                        showingCreateLoan = true
                    } label: {
                        Label("Prêter ce livre", systemImage: "arrow.right.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
                
                // Loan history
                let history = store.loanHistory(for: book).filter { $0.endDate != nil }
                if !history.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Historique des prêts")
                            .font(.headline)
                        
                        ForEach(history) { loan in
                            if let person = store.person(for: loan) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(person.name)
                                            .font(.subheadline)
                                        HStack {
                                            Text(loan.startDate.formatted(date: .abbreviated, time: .omitted))
                                            Image(systemName: "arrow.right")
                                            if let end = loan.endDate {
                                                Text(end.formatted(date: .abbreviated, time: .omitted))
                                            }
                                        }
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.green)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }

                Spacer(minLength: 20)
            }
            .padding()
        }
    }
}

// Convenience initializer pour compatibilité avec l'ancien code
extension BookDetailView {
    init(book: Book) {
        self.init(bookId: book.id)
    }
}

struct InfoChip: View {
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

// MARK: - Edit Book View
struct EditBookView: View {
    @EnvironmentObject var store: AppDataStore
    @Environment(\.dismiss) private var dismiss

    let book: Book?
    var isOwned: Bool = true

    @State private var title: String = ""
    @State private var author: String = ""
    @State private var summary: String = ""
    @State private var isbn: String = ""
    @State private var yearPublished: String = ""
    @State private var numberOfPages: String = ""
    @State private var selectedPlaceId: UUID?
    @State private var category: BookCategory = .roman
    @State private var condition: BookCondition = .bon
    @State private var selectedImageData: Data?
    @State private var imageWasDeleted = false
    @State private var showingCamera = false
    @State private var showingPhotoPicker = false
    @State private var showingImageOptions = false
    @State private var showingOCRScanner = false
    @State private var showingISBNScanner = false
    @State private var showingCoverScanner = false
    @State private var cameraAvailable = UIImagePickerController.isSourceTypeAvailable(.camera)

    var body: some View {
        Form {
            // Cover photo section
            Section("Couverture du livre") {
                HStack {
                    Spacer()
                    if let imageData = selectedImageData,
                       let uiImage = UIImage(data: imageData) {
                        // Nouvelle image sélectionnée
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 200)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else if !imageWasDeleted,
                              let imageData = book?.coverImageData,
                              let uiImage = UIImage(data: imageData) {
                        // Image originale du livre (non supprimée)
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 200)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else {
                        // Aucune image
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.blue.opacity(0.2))
                            .frame(width: 150, height: 200)
                            .overlay {
                                VStack(spacing: 8) {
                                    Image(systemName: "book.closed")
                                        .font(.system(size: 40))
                                        .foregroundColor(.blue)
                                    Text("Aucune couverture")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                    }
                    Spacer()
                }
                
                // Photo options buttons
                HStack(spacing: 12) {
                    if cameraAvailable {
                        Button {
                            showingCamera = true
                        } label: {
                            Label("Caméra", systemImage: "camera")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                    
                    Button {
                        showingPhotoPicker = true
                    } label: {
                        Label("Galerie", systemImage: "photo")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                
                // Afficher le bouton supprimer si on a une image (nouvelle ou originale non supprimée)
                if selectedImageData != nil || (!imageWasDeleted && book?.coverImageData != nil) {
                    Button(role: .destructive) {
                        selectedImageData = nil
                        imageWasDeleted = true
                    } label: {
                        Label("Supprimer la couverture", systemImage: "trash")
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            
            // Auto-fill section
            Section {
                Button {
                    showingCoverScanner = true
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(LinearGradient(colors: [.blue.opacity(0.2), .purple.opacity(0.2)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 44, height: 44)
                            Image(systemName: "text.magnifyingglass")
                                .font(.system(size: 20))
                                .foregroundStyle(LinearGradient(colors: [.blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Rechercher un livre")
                                .font(.headline)
                                .foregroundColor(.primary)
                            Text("Par titre ou nom d'auteur")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            } header: {
                Text("Remplissage automatique")
            } footer: {
                Text("Recherchez un livre pour remplir automatiquement les informations")
            }
            
            // Book information
            Section("Informations") {
                TextField("Titre du livre", text: $title)
                    .font(.headline)
                TextField("Auteur", text: $author)
                
                Picker("Catégorie", selection: $category) {
                    ForEach(BookCategory.allCases) { cat in
                        Label(cat.rawValue, systemImage: cat.icon).tag(cat)
                    }
                }
                
                Picker("État", selection: $condition) {
                    ForEach(BookCondition.allCases) { cond in
                        Text(cond.rawValue).tag(cond)
                    }
                }
            }
            
            // Summary
            Section {
                ZStack(alignment: .topLeading) {
                    if summary.isEmpty {
                        Text("Résumé du livre...")
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 8)
                    }
                    TextEditor(text: $summary)
                        .frame(minHeight: 120)
                }
                
                Button {
                    showingOCRScanner = true
                } label: {
                    Label("Scanner le résumé (OCR)", systemImage: "text.viewfinder")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.blue)
            } header: {
                Text("Résumé")
            } footer: {
                Text("Utilisez l'OCR pour scanner le résumé depuis la quatrième de couverture")
            }
            
            // Additional details
            Section {
                HStack {
                    TextField("ISBN", text: $isbn)
                        .keyboardType(.numberPad)
                    
                    Button {
                        showingISBNScanner = true
                    } label: {
                        Image(systemName: "barcode.viewfinder")
                            .foregroundColor(.blue)
                    }
                }
                
                TextField("Année de publication", text: $yearPublished)
                    .keyboardType(.numberPad)
                
                TextField("Nombre de pages", text: $numberOfPages)
                    .keyboardType(.numberPad)
            } header: {
                Text("Détails supplémentaires")
            } footer: {
                Text("Scannez le code-barres ISBN pour remplir automatiquement les informations du livre")
            }

            // Storage location
            Section("Emplacement") {
                Picker("Lieu de rangement", selection: $selectedPlaceId) {
                    Text("Non défini").tag(nil as UUID?)
                    ForEach(store.places) { place in
                        Text(place.name).tag(place.id as UUID?)
                    }
                }
            }
        }
        .navigationTitle(book == nil ? "Nouveau livre" : "Modifier")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Enregistrer") {
                    let place = store.places.first(where: { $0.id == selectedPlaceId })
                    // Si une nouvelle image est sélectionnée, l'utiliser
                    // Sinon, si l'image a été supprimée, mettre nil
                    // Sinon, garder l'image originale du livre
                    let finalImageData: Data? = selectedImageData ?? (imageWasDeleted ? nil : book?.coverImageData)
                    let year = Int(yearPublished)
                    let pages = Int(numberOfPages)
                    let finalIsbn = isbn.isEmpty ? nil : isbn
                    
                    if let book {
                        store.updateBook(
                            book,
                            title: title,
                            author: author,
                            summary: summary,
                            isbn: finalIsbn,
                            yearPublished: year,
                            numberOfPages: pages,
                            place: place,
                            category: category,
                            condition: condition,
                            coverImageData: finalImageData
                        )
                    } else {
                        store.addBook(
                            title: title,
                            author: author,
                            summary: summary,
                            isbn: finalIsbn,
                            yearPublished: year,
                            numberOfPages: pages,
                            place: place,
                            category: category,
                            condition: condition,
                            coverImageData: finalImageData
                        )
                    }
                    dismiss()
                }
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .sheet(isPresented: $showingCamera) {
            ImagePicker(imageData: $selectedImageData, sourceType: .camera)
        }
        .sheet(isPresented: $showingPhotoPicker) {
            ImagePicker(imageData: $selectedImageData, sourceType: .photoLibrary)
        }
        .sheet(isPresented: $showingOCRScanner) {
            OCRScannerView(recognizedText: $summary)
        }
        .sheet(isPresented: $showingISBNScanner) {
            ISBNScannerView(
                isbn: $isbn,
                title: $title,
                author: $author,
                summary: $summary,
                yearPublished: $yearPublished,
                numberOfPages: $numberOfPages,
                coverImageData: $selectedImageData
            )
        }
        .sheet(isPresented: $showingCoverScanner) {
            CoverRecognitionView(
                title: $title,
                author: $author,
                summary: $summary,
                isbn: $isbn,
                yearPublished: $yearPublished,
                numberOfPages: $numberOfPages,
                coverImageData: $selectedImageData
            )
        }
        .onAppear {
            if let book, title.isEmpty {
                title = book.title
                author = book.author
                summary = book.summary
                isbn = book.isbn ?? ""
                yearPublished = book.yearPublished.map { String($0) } ?? ""
                numberOfPages = book.numberOfPages.map { String($0) } ?? ""
                selectedPlaceId = book.currentPlaceId
                category = book.category
                condition = book.condition
                // Ne pas charger l'image dans selectedImageData pour éviter la duplication
            }
        }
        .onChange(of: selectedImageData) { newValue in
            // Si une nouvelle image est sélectionnée, réinitialiser le flag de suppression
            if newValue != nil {
                imageWasDeleted = false
            }
        }
    }
}

// MARK: - Create Loan View
struct CreateLoanView: View {
    @EnvironmentObject var store: AppDataStore
    @Environment(\.dismiss) private var dismiss

    let book: Book
    @State private var selectedPersonId: UUID? = nil
    @State private var selectedPlaceId: UUID? = nil
    @State private var expectedReturnDate: Date? = nil
    @State private var useExpectedDate = false

    var body: some View {
        Form {
            Section("Livre") {
                HStack {
                    if let imageData = book.coverImageData, let uiImage = UIImage(data: imageData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 40, height: 55)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                    VStack(alignment: .leading) {
                        Text(book.title)
                            .font(.headline)
                        Text(book.author)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }

            Section("À qui prêtez-vous ?") {
                if store.persons.isEmpty {
                    Text("Aucun contact. Ajoutez d'abord une personne.")
                        .foregroundColor(.secondary)
                } else {
                    Picker("Personne", selection: $selectedPersonId) {
                        Text("Choisir une personne").tag(nil as UUID?)
                        ForEach(store.persons) { person in
                            Text(person.name).tag(person.id as UUID?)
                        }
                    }
                }
            }
            
            Section("Lieu (optionnel)") {
                Picker("Lieu", selection: $selectedPlaceId) {
                    Text("Non précisé").tag(nil as UUID?)
                    ForEach(store.places) { place in
                        Text(place.name).tag(place.id as UUID?)
                    }
                }
            }
            
            Section("Date de retour prévue") {
                Toggle("Définir une date de retour", isOn: $useExpectedDate.animation())
                if useExpectedDate {
                    DatePicker("Date", selection: Binding(
                        get: { expectedReturnDate ?? Date().addingTimeInterval(604800) },
                        set: { expectedReturnDate = $0 }
                    ), displayedComponents: .date)
                }
            }
        }
        .navigationTitle("Nouveau prêt")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Prêter") {
                    if let pid = selectedPersonId, let person = store.persons.first(where: { $0.id == pid }) {
                        let place = selectedPlaceId.flatMap { id in store.places.first(where: { $0.id == id }) }
                        store.createLoan(for: book, person: person, place: place, expectedReturnDate: useExpectedDate ? expectedReturnDate : nil)
                        dismiss()
                    }
                }
                .disabled(selectedPersonId == nil)
            }
        }
    }
}

// MARK: - Return Book View
struct ReturnBookView: View {
    @EnvironmentObject var store: AppDataStore
    @Environment(\.dismiss) private var dismiss
    
    let book: Book
    @State private var comment: String = ""
    @State private var newCondition: BookCondition = .bon
    @State private var updateCondition = false
    
    var body: some View {
        Form {
            Section("Livre rendu") {
                HStack {
                    if let imageData = book.coverImageData, let uiImage = UIImage(data: imageData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 40, height: 55)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                    VStack(alignment: .leading) {
                        Text(book.title)
                            .font(.headline)
                        Text(book.author)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Section("État du livre") {
                Toggle("Mettre à jour l'état", isOn: $updateCondition)
                if updateCondition {
                    Picker("Nouvel état", selection: $newCondition) {
                        ForEach(BookCondition.allCases) { cond in
                            Text(cond.rawValue).tag(cond)
                        }
                    }
                }
            }
            
            Section("Commentaire (optionnel)") {
                ZStack(alignment: .topLeading) {
                    if comment.isEmpty {
                        Text("Ajouter un commentaire...")
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 8)
                    }
                    TextEditor(text: $comment)
                        .frame(minHeight: 80)
                }
            }
        }
        .navigationTitle("Retour du livre")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Confirmer le retour") {
                    let finalComment = comment.isEmpty ? nil : comment
                    store.returnLoan(for: book, comment: finalComment, newCondition: updateCondition ? newCondition : nil)
                    dismiss()
                }
            }
        }
        .onAppear {
            newCondition = book.condition
        }
    }
}

// MARK: - Book Status Tag
struct BookStatusTag: View {
    let isLent: Bool

    var body: some View {
        Text(isLent ? "Prêté" : "Disponible")
            .font(.caption)
            .fontWeight(.medium)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(isLent ? Color.orange.opacity(0.15) : Color.green.opacity(0.15))
            .foregroundColor(isLent ? .orange : .green)
            .clipShape(Capsule())
    }
}

// MARK: - Add Borrowed Book View (Emprunter un livre à quelqu'un)
struct AddBorrowedBookView: View {
    @EnvironmentObject var store: AppDataStore
    @Environment(\.dismiss) private var dismiss
    
    @State private var title: String = ""
    @State private var author: String = ""
    @State private var summary: String = ""
    @State private var category: BookCategory = .roman
    @State private var condition: BookCondition = .bon
    @State private var selectedPersonId: UUID? = nil
    @State private var expectedReturnDate: Date = Date().addingTimeInterval(2592000) // 30 jours
    @State private var useExpectedDate = true
    @State private var selectedImageData: Data?
    @State private var showingCamera = false
    @State private var showingPhotoPicker = false
    @State private var showingOCRScanner = false
    @State private var cameraAvailable = UIImagePickerController.isSourceTypeAvailable(.camera)
    
    var body: some View {
        Form {
            Section("Couverture") {
                HStack {
                    Spacer()
                    if let imageData = selectedImageData,
                       let uiImage = UIImage(data: imageData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 150)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.purple.opacity(0.2))
                            .frame(width: 100, height: 140)
                            .overlay {
                                Image(systemName: "book.closed")
                                    .font(.system(size: 30))
                                    .foregroundColor(.purple)
                            }
                    }
                    Spacer()
                }
                
                HStack(spacing: 12) {
                    if cameraAvailable {
                        Button {
                            showingCamera = true
                        } label: {
                            Label("Caméra", systemImage: "camera")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                    
                    Button {
                        showingPhotoPicker = true
                    } label: {
                        Label("Galerie", systemImage: "photo")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            
            Section("Informations du livre") {
                TextField("Titre", text: $title)
                TextField("Auteur", text: $author)
                
                Picker("Catégorie", selection: $category) {
                    ForEach(BookCategory.allCases) { cat in
                        Label(cat.rawValue, systemImage: cat.icon).tag(cat)
                    }
                }
                
                Picker("État", selection: $condition) {
                    ForEach(BookCondition.allCases) { cond in
                        Text(cond.rawValue).tag(cond)
                    }
                }
            }
            
            Section {
                ZStack(alignment: .topLeading) {
                    if summary.isEmpty {
                        Text("Résumé du livre...")
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 8)
                    }
                    TextEditor(text: $summary)
                        .frame(minHeight: 80)
                }
                
                Button {
                    showingOCRScanner = true
                } label: {
                    Label("Scanner le résumé (OCR)", systemImage: "text.viewfinder")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.purple)
            } header: {
                Text("Résumé (optionnel)")
            }
            
            Section("Emprunté à qui ?") {
                if store.persons.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Aucun contact disponible")
                            .foregroundColor(.secondary)
                        Text("Ajoutez d'abord une personne dans l'onglet Contacts.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } else {
                    Picker("Propriétaire", selection: $selectedPersonId) {
                        Text("Choisir le propriétaire").tag(nil as UUID?)
                        ForEach(store.persons) { person in
                            Text(person.name).tag(person.id as UUID?)
                        }
                    }
                }
            }
            
            Section("Date de retour prévue") {
                Toggle("Définir une date de retour", isOn: $useExpectedDate.animation())
                if useExpectedDate {
                    DatePicker("Rendre avant le", selection: $expectedReturnDate, displayedComponents: .date)
                }
            }
        }
        .navigationTitle("Emprunter un livre")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Emprunter") {
                    // Créer le livre comme emprunté
                    store.addBook(
                        title: title,
                        author: author,
                        summary: summary,
                        isbn: nil,
                        yearPublished: nil,
                        numberOfPages: nil,
                        place: nil,
                        category: category,
                        condition: condition,
                        coverImageData: selectedImageData,
                        isOwned: false
                    )
                    
                    // Trouver le livre qu'on vient de créer et créer l'emprunt
                    if let newBook = store.books.last,
                       let personId = selectedPersonId,
                       let person = store.persons.first(where: { $0.id == personId }) {
                        store.createBorrowing(
                            for: newBook,
                            from: person,
                            expectedReturnDate: useExpectedDate ? expectedReturnDate : nil
                        )
                    }
                    
                    dismiss()
                }
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || selectedPersonId == nil)
            }
        }
        .sheet(isPresented: $showingCamera) {
            ImagePicker(imageData: $selectedImageData, sourceType: .camera)
        }
        .sheet(isPresented: $showingPhotoPicker) {
            ImagePicker(imageData: $selectedImageData, sourceType: .photoLibrary)
        }
        .sheet(isPresented: $showingOCRScanner) {
            OCRScannerView(recognizedText: $summary)
        }
    }
}

// MARK: - Return Borrowed Book View (Rendre un livre emprunté)
struct ReturnBorrowedBookView: View {
    @EnvironmentObject var store: AppDataStore
    @Environment(\.dismiss) private var dismiss
    
    let book: Book
    @State private var comment: String = ""
    
    // Stocker l'ID pour l'utiliser après
    private var bookId: UUID { book.id }
    
    var body: some View {
        Form {
            Section("Livre à rendre") {
                HStack {
                    if let imageData = book.coverImageData, let uiImage = UIImage(data: imageData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 40, height: 55)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                    } else {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.purple.opacity(0.2))
                            .frame(width: 40, height: 55)
                            .overlay {
                                Image(systemName: "book.closed")
                                    .font(.caption)
                                    .foregroundColor(.purple)
                            }
                    }
                    VStack(alignment: .leading) {
                        Text(book.title)
                            .font(.headline)
                        Text(book.author)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                if let loan = store.activeLoan(for: book),
                   let person = store.person(for: loan) {
                    HStack {
                        Image(systemName: "person.fill")
                            .foregroundColor(.purple)
                        Text("À rendre à : \(person.name)")
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Attention", systemImage: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                        .font(.headline)
                    Text("Le livre sera supprimé de votre bibliothèque après le retour.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Section("Commentaire (optionnel)") {
                ZStack(alignment: .topLeading) {
                    if comment.isEmpty {
                        Text("Ajouter un commentaire...")
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 8)
                    }
                    TextEditor(text: $comment)
                        .frame(minHeight: 60)
                }
            }
        }
        .navigationTitle("Rendre le livre")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Confirmer le retour") {
                    let finalComment = comment.isEmpty ? nil : comment
                    store.returnBorrowing(forBookId: bookId, comment: finalComment)
                    dismiss()
                }
            }
        }
    }
}

#Preview {
    NavigationView {
        BookListView()
    }
    .navigationViewStyle(.stack)
    .environmentObject(AppDataStore())
}
