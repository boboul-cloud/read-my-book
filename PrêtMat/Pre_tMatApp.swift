//
//  Pre_tMatApp.swift
//  PrêtMat
//
//  Created by Robert Oulhen on 25/11/2025.
//

import SwiftUI

@main
struct Pre_tMatApp: App {
    // `@StateObject` : le store doit vivre aussi longtemps que l'application.
    // Auparavant il était créé directement dans le corps de la scène, qui peut
    // être réévalué — chaque réévaluation repartait alors du fichier sur disque.
    @StateObject private var store = AppDataStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(store)
        }
        .onChange(of: scenePhase) { phase in
            // Mise en arrière-plan ou interruption : on écrit sans attendre
            // le délai d'une demi-seconde, qui pouvait être perdu si
            // l'utilisateur quittait l'app juste après avoir ajouté une fiche.
            if phase != .active {
                store.forceSave()
            }
        }
    }
}
