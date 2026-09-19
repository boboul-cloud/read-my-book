//
//  ContentView.swift
//  PrêtMat
//
//  Created by Robert Oulhen on 25/11/2025.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        MainTabView()
    }
}

#Preview {
    MainTabView()
        .environmentObject(AppDataStore())
}
