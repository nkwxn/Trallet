//
//  TabContainerView.swift
//  Trallet
//
//  Created by Nicholas on 09/11/26.
//

import SwiftUI

struct TabContainerView: View {
    private let backgroundColor = Color("BackgroundColor")

    var body: some View {
        ZStack {
            backgroundColor
                .ignoresSafeArea()

            TabView {
                Tab("Wallets", systemImage: "creditcard.fill") {
                    TripWalletsSwiftUIWrapper()
                        .ignoresSafeArea(edges: [.top, .bottom])
                        .toolbarBackground(backgroundColor, for: .tabBar)
                        .toolbarBackground(.visible, for: .tabBar)
                }
                Tab("Analysis", systemImage: "chart.line.uptrend.xyaxis") {
                    Text("Feature under development")
                        .toolbarBackground(backgroundColor, for: .tabBar)
                        .toolbarBackground(.visible, for: .tabBar)
                }
                Tab("Profile", systemImage: "person.fill") {
                    Text("Feature under development")
                        .toolbarBackground(backgroundColor, for: .tabBar)
                        .toolbarBackground(.visible, for: .tabBar)
                }
            }
        }
    }
}

#Preview {
    TabContainerView()
}
