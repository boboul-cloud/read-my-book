import SwiftUI

struct MainTabView: View {
    @EnvironmentObject var store: AppDataStore
    @State private var showingSettings = false

    var body: some View {
        TabView {
            NavigationView {
                BookListView()
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button {
                                showingSettings = true
                            } label: {
                                Image(systemName: "gearshape")
                            }
                        }
                    }
            }
            .navigationViewStyle(.stack)
            .tabItem {
                Label("Livres", systemImage: "books.vertical")
            }

            NavigationView {
                PersonListView()
            }
            .navigationViewStyle(.stack)
            .tabItem {
                Label("Contacts", systemImage: "person.2")
            }

            NavigationView {
                PlaceListView()
            }
            .navigationViewStyle(.stack)
            .tabItem {
                Label("Lieux", systemImage: "building.2")
            }
            
            NavigationView {
                HistoryListView()
            }
            .navigationViewStyle(.stack)
            .tabItem {
                Label("Historique", systemImage: "clock.arrow.circlepath")
            }
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
        .overlay(alignment: .bottom) {
            if store.isOptimizingLibrary {
                optimizationBanner
            }
        }
        .alert("Enregistrement impossible", isPresented: showingSaveFailure) {
            Button("J'ai compris", role: .cancel) { }
        } message: {
            Text(store.saveFailureMessage ?? "")
        }
    }

    /// Une sauvegarde qui échoue doit se voir : jusqu'ici l'erreur n'était
    /// écrite que dans la console, et les fiches ajoutées semblaient
    /// enregistrées jusqu'au redémarrage suivant.
    private var showingSaveFailure: Binding<Bool> {
        Binding(
            get: { store.saveFailureMessage != nil },
            set: { isPresented in
                if !isPresented { store.dismissSaveFailure() }
            }
        )
    }

    private var optimizationBanner: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text("Optimisation de la bibliothèque…")
                .font(.footnote)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: Capsule())
        .shadow(radius: 4, y: 2)
        .padding(.bottom, 60)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

#Preview {
    MainTabView()
        .environmentObject(AppDataStore())
}
