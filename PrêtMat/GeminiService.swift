import Foundation
import UIKit

// MARK: - Gemini API Service
class GeminiService {
    static let shared = GeminiService()
    
    private let baseURL = "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent"
    
    // Clé API stockée dans UserDefaults
    var apiKey: String {
        get { UserDefaults.standard.string(forKey: "gemini_api_key") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "gemini_api_key") }
    }
    
    var hasAPIKey: Bool {
        !apiKey.isEmpty
    }
    
    // Structure pour le résultat de l'analyse
    struct BookAnalysisResult {
        var title: String
        var author: String
        var isbn: String?
        var yearPublished: Int?
        var summary: String?
    }
    
    // Analyser une image de couverture avec Gemini Vision
    func analyzeBookCover(image: UIImage, completion: @escaping (Result<BookAnalysisResult, Error>) -> Void) {
        guard hasAPIKey else {
            completion(.failure(GeminiError.noAPIKey))
            return
        }
        
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            completion(.failure(GeminiError.invalidImage))
            return
        }
        
        let base64Image = imageData.base64EncodedString()
        
        let prompt = """
        Analyse cette couverture de livre et extrais les informations suivantes.
        Réponds UNIQUEMENT avec un JSON valide, sans texte avant ou après, dans ce format exact:
        {
            "title": "Titre du livre",
            "author": "Nom de l'auteur",
            "isbn": "ISBN si visible, sinon null",
            "year": année de publication si visible (nombre entier), sinon null,
            "summary": "Brève description du livre si tu le connais, sinon null"
        }
        
        Si tu ne peux pas identifier le livre, réponds avec:
        {"title": "", "author": "", "isbn": null, "year": null, "summary": null}
        """
        
        let requestBody: [String: Any] = [
            "contents": [
                [
                    "parts": [
                        ["text": prompt],
                        [
                            "inline_data": [
                                "mime_type": "image/jpeg",
                                "data": base64Image
                            ]
                        ]
                    ]
                ]
            ],
            "generationConfig": [
                "temperature": 0.1,
                "topK": 32,
                "topP": 1,
                "maxOutputTokens": 1024
            ]
        ]
        
        guard let url = URL(string: "\(baseURL)?key=\(apiKey)") else {
            completion(.failure(GeminiError.invalidURL))
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        } catch {
            completion(.failure(error))
            return
        }
        
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                DispatchQueue.main.async {
                    completion(.failure(error))
                }
                return
            }
            
            guard let data = data else {
                DispatchQueue.main.async {
                    completion(.failure(GeminiError.noData))
                }
                return
            }
            
            // Debug: afficher la réponse brute
            if let responseString = String(data: data, encoding: .utf8) {
                print("Gemini Response: \(responseString)")
            }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    // Vérifier les erreurs de l'API
                    if let error = json["error"] as? [String: Any],
                       let message = error["message"] as? String {
                        DispatchQueue.main.async {
                            completion(.failure(GeminiError.apiError(message)))
                        }
                        return
                    }
                    
                    // Extraire la réponse
                    if let candidates = json["candidates"] as? [[String: Any]],
                       let firstCandidate = candidates.first,
                       let content = firstCandidate["content"] as? [String: Any],
                       let parts = content["parts"] as? [[String: Any]],
                       let firstPart = parts.first,
                       let text = firstPart["text"] as? String {
                        
                        // Parser le JSON de la réponse
                        let result = self.parseBookResponse(text)
                        DispatchQueue.main.async {
                            completion(.success(result))
                        }
                    } else {
                        DispatchQueue.main.async {
                            completion(.failure(GeminiError.parseError))
                        }
                    }
                } else {
                    DispatchQueue.main.async {
                        completion(.failure(GeminiError.parseError))
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            }
        }.resume()
    }
    
    private func parseBookResponse(_ text: String) -> BookAnalysisResult {
        // Nettoyer le texte (enlever les backticks markdown si présents)
        var cleanText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanText.hasPrefix("```json") {
            cleanText = String(cleanText.dropFirst(7))
        }
        if cleanText.hasPrefix("```") {
            cleanText = String(cleanText.dropFirst(3))
        }
        if cleanText.hasSuffix("```") {
            cleanText = String(cleanText.dropLast(3))
        }
        cleanText = cleanText.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard let data = cleanText.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return BookAnalysisResult(title: "", author: "", isbn: nil, yearPublished: nil, summary: nil)
        }
        
        let title = json["title"] as? String ?? ""
        let author = json["author"] as? String ?? ""
        let isbn = json["isbn"] as? String
        let year = json["year"] as? Int
        let summary = json["summary"] as? String
        
        return BookAnalysisResult(
            title: title,
            author: author,
            isbn: isbn,
            yearPublished: year,
            summary: summary
        )
    }
}

// MARK: - Errors
enum GeminiError: LocalizedError {
    case noAPIKey
    case invalidImage
    case invalidURL
    case noData
    case parseError
    case apiError(String)
    case quotaExhausted
    case invalidAPIKey
    case serverError
    
    var errorDescription: String? {
        switch self {
        case .noAPIKey:
            return "Clé API Gemini non configurée. Allez dans les paramètres pour l'ajouter."
        case .invalidImage:
            return "Impossible de traiter l'image."
        case .invalidURL:
            return "URL invalide."
        case .noData:
            return "Aucune réponse du serveur."
        case .parseError:
            return "Impossible de lire la réponse."
        case .quotaExhausted:
            return "Quota API épuisé. Veuillez réessayer plus tard ou vérifier votre limite sur Google AI Studio."
        case .invalidAPIKey:
            return "Clé API invalide. Veuillez vérifier votre clé dans les paramètres."
        case .serverError:
            return "Erreur serveur. Veuillez réessayer plus tard."
        case .apiError(let message):
            return translateAPIError(message)
        }
    }
}

// Fonction pour traduire les erreurs API courantes
private func translateAPIError(_ message: String) -> String {
    let lowercased = message.lowercased()
    
    if lowercased.contains("resource exhausted") || lowercased.contains("429") || lowercased.contains("quota") {
        return "Quota API épuisé. Veuillez réessayer dans quelques minutes ou vérifier votre limite sur Google AI Studio."
    }
    
    if lowercased.contains("api key not valid") || lowercased.contains("invalid api key") || lowercased.contains("api_key_invalid") {
        return "Clé API invalide. Veuillez vérifier votre clé dans les paramètres."
    }
    
    if lowercased.contains("permission denied") || lowercased.contains("403") {
        return "Accès refusé. Vérifiez que l'API Gemini est activée pour votre clé."
    }
    
    if lowercased.contains("not found") || lowercased.contains("404") {
        return "Service non disponible. Veuillez réessayer plus tard."
    }
    
    if lowercased.contains("internal") || lowercased.contains("500") || lowercased.contains("503") {
        return "Erreur serveur Google. Veuillez réessayer plus tard."
    }
    
    if lowercased.contains("timeout") || lowercased.contains("timed out") {
        return "Délai d'attente dépassé. Vérifiez votre connexion internet."
    }
    
    if lowercased.contains("network") || lowercased.contains("connection") {
        return "Erreur de connexion. Vérifiez votre connexion internet."
    }
    
    // Message par défaut si non reconnu
    return "Erreur API : \(message)"
}
