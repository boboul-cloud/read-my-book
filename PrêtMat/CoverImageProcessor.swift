import UIKit

/// Prépare les images de couverture avant qu'elles ne soient stockées.
///
/// Les couvertures sont encodées en base64 à l'intérieur du fichier de sauvegarde
/// JSON. Une photo prise avec l'appareil ou choisie dans la photothèque pèse
/// facilement 2 à 4 Mo, soit près de 5 Mo une fois encodée en base64 : à partir
/// de deux cents livres environ, le fichier devenait assez volumineux pour que
/// son écriture échoue, et les nouvelles fiches n'étaient plus enregistrées.
///
/// Une couverture redimensionnée à 1000 px et compressée pèse environ 100 Ko,
/// soit un fichier de sauvegarde 25 à 40 fois plus léger.
/// `nonisolated` : le projet isole tout sur le thread principal par défaut,
/// or ce traitement doit justement pouvoir tourner en arrière-plan.
nonisolated enum CoverImageProcessor {

    /// Côté le plus long d'une couverture stockée, en pixels.
    /// Largement suffisant pour l'affichage plein écran sur un iPad.
    static let maxDimension: CGFloat = 1000

    static let compressionQuality: CGFloat = 0.65

    /// Au-delà de ce poids, une couverture est considérée comme trop lourde
    /// et sera recompressée (à l'ajout comme lors de la migration).
    static let maxStoredBytes = 400_000

    /// Redimensionne et compresse une image issue de l'appareil photo.
    static func prepare(_ image: UIImage) -> Data? {
        autoreleasepool {
            downscaled(image).jpegData(compressionQuality: compressionQuality)
        }
    }

    /// Redimensionne et compresse des données d'image (photothèque, couverture
    /// téléchargée depuis Google Books…). Les images déjà légères et de petite
    /// taille sont conservées telles quelles.
    static func prepare(_ data: Data) -> Data? {
        autoreleasepool {
            guard let image = UIImage(data: data) else { return nil }

            if data.count <= maxStoredBytes && longestSideInPixels(of: image) <= maxDimension {
                return data
            }

            guard let reduced = prepare(image) else { return data }
            // On ne remplace jamais une image par une version plus lourde.
            return reduced.count < data.count ? reduced : data
        }
    }

    /// Indique si une couverture déjà enregistrée mérite d'être recompressée.
    static func needsCompacting(_ data: Data) -> Bool {
        data.count > maxStoredBytes
    }

    // MARK: - Privé

    private static func longestSideInPixels(of image: UIImage) -> CGFloat {
        max(image.size.width, image.size.height) * image.scale
    }

    private static func downscaled(_ image: UIImage) -> UIImage {
        let longestSide = longestSideInPixels(of: image)
        guard longestSide > maxDimension else { return image }

        let ratio = maxDimension / longestSide
        let targetSize = CGSize(
            width: max(1, (image.size.width * image.scale * ratio).rounded()),
            height: max(1, (image.size.height * image.scale * ratio).rounded())
        )

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true

        return UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}
