import Foundation
import UIKit
import PDFKit

// MARK: - Export/Import Service
class ExportImportService {
    static let shared = ExportImportService()
    
    private init() {}
    
    // MARK: - JSON Export
    
    /// Exporte les données en JSON
    func exportToJSON(store: AppDataStore) -> Data? {
        let appData = AppData(
            books: store.books,
            persons: store.persons,
            places: store.places,
            loans: store.loans,
            archivedBooks: store.archivedBooks,
            version: 1
        )
        
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        
        do {
            let data = try encoder.encode(appData)
            return data
        } catch {
            print("❌ Erreur lors de l'export JSON: \(error)")
            return nil
        }
    }
    
    /// Crée un fichier temporaire pour le partage JSON
    func createJSONFileForSharing(store: AppDataStore) -> URL? {
        guard let jsonData = exportToJSON(store: store) else { return nil }
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd_HH-mm"
        let dateString = dateFormatter.string(from: Date())
        
        let fileName = "ReadMyBook_Export_\(dateString).json"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        
        do {
            try jsonData.write(to: tempURL)
            return tempURL
        } catch {
            print("❌ Erreur lors de la création du fichier JSON: \(error)")
            return nil
        }
    }
    
    // MARK: - JSON Import
    
    /// Importe les données depuis un fichier JSON
    func importFromJSON(url: URL, store: AppDataStore) -> ImportResult {
        do {
            // Commencer l'accès au fichier sécurisé
            guard url.startAccessingSecurityScopedResource() else {
                return .failure("Impossible d'accéder au fichier")
            }
            defer { url.stopAccessingSecurityScopedResource() }
            
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            
            let appData = try decoder.decode(AppData.self, from: data)
            
            return .success(appData)
        } catch let error as DecodingError {
            print("❌ Erreur de décodage JSON: \(error)")
            return .failure("Format de fichier invalide: \(error.localizedDescription)")
        } catch {
            print("❌ Erreur lors de l'import JSON: \(error)")
            return .failure("Erreur: \(error.localizedDescription)")
        }
    }
    
    enum ImportResult {
        case success(AppData)
        case failure(String)
    }
    
    // MARK: - PDF Export
    
    /// Génère un PDF de la bibliothèque avec images de couverture
    func generatePDF(store: AppDataStore, includeLoans: Bool = true, onlyAvailable: Bool = false) -> Data? {
        let pageWidth: CGFloat = 595.0  // A4
        let pageHeight: CGFloat = 842.0
        let margin: CGFloat = 40.0
        let coverImageSize: CGFloat = 60.0  // Taille de la couverture
        
        let pdfMetaData = [
            kCGPDFContextCreator: "Read My Book",
            kCGPDFContextAuthor: "Application Read My Book",
            kCGPDFContextTitle: "Ma Bibliothèque"
        ]
        
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = pdfMetaData as [String: Any]
        
        let renderer = UIGraphicsPDFRenderer(
            bounds: CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight),
            format: format
        )
        
        let books = onlyAvailable 
            ? store.books.filter { !$0.isLent && !$0.isBorrowed }
            : store.books
        
        let data = renderer.pdfData { context in
            var yPosition: CGFloat = margin
            var currentPage = 0
            
            func startNewPage() {
                context.beginPage()
                currentPage += 1
                yPosition = margin
                
                // En-tête sur chaque page
                let headerText = "Ma Bibliothèque - Page \(currentPage)"
                let headerAttributes: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 10, weight: .light),
                    .foregroundColor: UIColor.gray
                ]
                headerText.draw(at: CGPoint(x: pageWidth - margin - 120, y: 20), withAttributes: headerAttributes)
                
                yPosition = margin + 20
            }
            
            func checkPageBreak(neededHeight: CGFloat) {
                if yPosition + neededHeight > pageHeight - margin {
                    startNewPage()
                }
            }
            
            // Première page
            startNewPage()
            
            // Titre principal
            let titleAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 28, weight: .bold),
                .foregroundColor: UIColor.black
            ]
            let title = "📚 Ma Bibliothèque"
            title.draw(at: CGPoint(x: margin, y: yPosition), withAttributes: titleAttributes)
            yPosition += 45
            
            // Date d'export
            let dateFormatter = DateFormatter()
            dateFormatter.dateStyle = .long
            dateFormatter.locale = Locale(identifier: "fr_FR")
            let dateText = "Exporté le \(dateFormatter.string(from: Date()))"
            let dateAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12, weight: .regular),
                .foregroundColor: UIColor.gray
            ]
            dateText.draw(at: CGPoint(x: margin, y: yPosition), withAttributes: dateAttributes)
            yPosition += 30
            
            // Statistiques
            let availableCount = books.filter { !$0.isLent && !$0.isBorrowed }.count
            let lentCount = books.filter { $0.isLent }.count
            let borrowedCount = books.filter { $0.isBorrowed }.count
            
            var statsText = "\(books.count) livre(s)"
            if !onlyAvailable {
                statsText += " • \(availableCount) disponible(s) • \(lentCount) prêté(s) • \(borrowedCount) emprunté(s)"
            }
            statsText.draw(at: CGPoint(x: margin, y: yPosition), withAttributes: dateAttributes)
            yPosition += 40
            
            // Ligne de séparation
            let separatorPath = UIBezierPath()
            separatorPath.move(to: CGPoint(x: margin, y: yPosition))
            separatorPath.addLine(to: CGPoint(x: pageWidth - margin, y: yPosition))
            UIColor.lightGray.setStroke()
            separatorPath.lineWidth = 0.5
            separatorPath.stroke()
            yPosition += 20
            
            // Liste des livres par catégorie
            let booksByCategory = Dictionary(grouping: books.sorted { $0.title < $1.title }) { $0.category }
            let sortedCategories = booksByCategory.keys.sorted { $0.rawValue < $1.rawValue }
            
            for category in sortedCategories {
                guard let categoryBooks = booksByCategory[category] else { continue }
                
                checkPageBreak(neededHeight: 60)
                
                // Titre de catégorie
                let categoryAttributes: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 16, weight: .bold),
                    .foregroundColor: UIColor.darkGray
                ]
                let categoryTitle = "\(category.rawValue) (\(categoryBooks.count))"
                categoryTitle.draw(at: CGPoint(x: margin, y: yPosition), withAttributes: categoryAttributes)
                yPosition += 30
                
                // Livres de cette catégorie
                for book in categoryBooks {
                    // Hauteur nécessaire pour ce livre (avec ou sans image)
                    let bookHeight: CGFloat = book.coverImageData != nil ? max(coverImageSize + 15, 85) : 85
                    checkPageBreak(neededHeight: bookHeight)
                    
                    let bookStartY = yPosition
                    var textXOffset: CGFloat = margin + 15
                    
                    // Image de couverture si disponible
                    if let imageData = book.coverImageData,
                       let coverImage = UIImage(data: imageData) {
                        let imageRect = CGRect(x: margin + 10, y: yPosition, width: coverImageSize * 0.7, height: coverImageSize)
                        
                        // Dessiner un cadre léger autour de l'image
                        let borderRect = imageRect.insetBy(dx: -1, dy: -1)
                        UIColor.lightGray.setStroke()
                        let borderPath = UIBezierPath(roundedRect: borderRect, cornerRadius: 3)
                        borderPath.lineWidth = 0.5
                        borderPath.stroke()
                        
                        // Dessiner l'image
                        coverImage.draw(in: imageRect)
                        
                        textXOffset = margin + 10 + coverImageSize * 0.7 + 15
                    }
                    
                    // Titre du livre
                    let bookTitleAttributes: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 13, weight: .semibold),
                        .foregroundColor: UIColor.black
                    ]
                    let maxTitleWidth = pageWidth - textXOffset - margin - 70
                    let titleRect = CGRect(x: textXOffset, y: yPosition, width: maxTitleWidth, height: 20)
                    book.title.draw(in: titleRect, withAttributes: bookTitleAttributes)
                    yPosition += 18
                    
                    // Auteur
                    let authorAttributes: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 11, weight: .regular),
                        .foregroundColor: UIColor.darkGray
                    ]
                    "par \(book.author)".draw(at: CGPoint(x: textXOffset, y: yPosition), withAttributes: authorAttributes)
                    
                    // Statut à droite
                    let statusText: String
                    let statusColor: UIColor
                    if book.isLent {
                        statusText = "Prêté"
                        statusColor = .orange
                    } else if book.isBorrowed {
                        statusText = "Emprunté"
                        statusColor = .purple
                    } else {
                        statusText = "Disponible"
                        statusColor = .systemGreen
                    }
                    let statusAttributes: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 10, weight: .medium),
                        .foregroundColor: statusColor
                    ]
                    let statusSize = statusText.size(withAttributes: statusAttributes)
                    statusText.draw(at: CGPoint(x: pageWidth - margin - statusSize.width, y: yPosition), withAttributes: statusAttributes)
                    yPosition += 16
                    
                    // État et année
                    var detailsText = "État : \(book.condition.rawValue)"
                    if let year = book.yearPublished {
                        detailsText += " • Année : \(year)"
                    }
                    if let pages = book.numberOfPages {
                        detailsText += " • \(pages) pages"
                    }
                    let detailsAttributes: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 9, weight: .regular),
                        .foregroundColor: UIColor.gray
                    ]
                    detailsText.draw(at: CGPoint(x: textXOffset, y: yPosition), withAttributes: detailsAttributes)
                    yPosition += 14
                    
                    // ISBN si disponible
                    if let isbn = book.isbn, !isbn.isEmpty {
                        "ISBN : \(isbn)".draw(at: CGPoint(x: textXOffset, y: yPosition), withAttributes: detailsAttributes)
                        yPosition += 14
                    }
                    
                    // Personne si prêt/emprunt actif
                    if includeLoans && (book.isLent || book.isBorrowed) {
                        if let personId = book.currentPersonId,
                           let person = store.persons.first(where: { $0.id == personId }) {
                            let loanText = book.isLent ? "Prêté à : \(person.name)" : "Emprunté à : \(person.name)"
                            let loanAttributes: [NSAttributedString.Key: Any] = [
                                .font: UIFont.italicSystemFont(ofSize: 9),
                                .foregroundColor: book.isLent ? UIColor.orange : UIColor.purple
                            ]
                            loanText.draw(at: CGPoint(x: textXOffset, y: yPosition), withAttributes: loanAttributes)
                            yPosition += 14
                        }
                    }
                    
                    // S'assurer qu'on a bien utilisé toute la hauteur de l'image si présente
                    if book.coverImageData != nil {
                        let minY = bookStartY + coverImageSize + 10
                        if yPosition < minY {
                            yPosition = minY
                        }
                    }
                    
                    yPosition += 8
                }
                
                yPosition += 10
            }
            
            // Pied de page sur la dernière page
            let footerText = "Généré par l'application Read My Book"
            let footerAttributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 9, weight: .light),
                .foregroundColor: UIColor.lightGray
            ]
            footerText.draw(at: CGPoint(x: margin, y: pageHeight - 30), withAttributes: footerAttributes)
        }
        
        return data
    }
    
    /// Crée un fichier PDF temporaire pour le partage
    func createPDFFileForSharing(store: AppDataStore, onlyAvailable: Bool = false) -> URL? {
        guard let pdfData = generatePDF(store: store, onlyAvailable: onlyAvailable) else { return nil }
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let dateString = dateFormatter.string(from: Date())
        
        let suffix = onlyAvailable ? "_Disponibles" : ""
        let fileName = "MaBibliotheque\(suffix)_\(dateString).pdf"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        
        do {
            try pdfData.write(to: tempURL)
            return tempURL
        } catch {
            print("❌ Erreur lors de la création du fichier PDF: \(error)")
            return nil
        }
    }
}
