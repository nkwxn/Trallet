//
//  TabContainerView.swift
//  Trallet
//
//  Created by Nicholas on 09/11/26.
//

import SwiftUI

struct TabContainerView: View {
    private let backgroundColor = Color("BackgroundColor")
    private let environment: AppEnvironment

    @State private var selectedTab: TabID = .wallets
    @State private var resetGeneration = 0

    private enum TabID: Hashable {
        case wallets
        case analysis
        case profile
    }

    init(environment: AppEnvironment) {
        self.environment = environment
    }

    var body: some View {
        ZStack {
            backgroundColor
                .ignoresSafeArea()

            TabView(selection: $selectedTab) {
                Tab("Wallets", systemImage: "creditcard.fill", value: TabID.wallets) {
                    TripWalletsSwiftUIWrapper(
                        settings: environment.settings,
                        exportService: environment.export
                    )
                        .id(resetGeneration)
                        .ignoresSafeArea(edges: [.top, .bottom])
                        .toolbarBackground(backgroundColor, for: .tabBar)
                        .toolbarBackground(.visible, for: .tabBar)
                }
//                Tab("Analysis", systemImage: "chart.line.uptrend.xyaxis", value: TabID.analysis) {
//                    Text("Feature under development")
//                        .toolbarBackground(backgroundColor, for: .tabBar)
//                        .toolbarBackground(.visible, for: .tabBar)
//                }
                Tab("Profile", systemImage: "person.fill", value: TabID.profile) {
                    ProfileTab(environment: environment) {
                        resetGeneration += 1
                        selectedTab = .wallets
                    }
                    .toolbarBackground(backgroundColor, for: .tabBar)
                    .toolbarBackground(.visible, for: .tabBar)
                }
            }
        }
    }
}

/// Owns the Profile navigation stack and its view model so a reset can rebuild
/// the wallet tab without losing the Profile state.
private struct ProfileTab: View {
    let environment: AppEnvironment
    let onResetCompleted: () -> Void

    @State private var model: ProfileViewModel

    init(environment: AppEnvironment, onResetCompleted: @escaping () -> Void) {
        self.environment = environment
        self.onResetCompleted = onResetCompleted
        _model = State(initialValue: ProfileViewModel(
            settings: environment.settings,
            dataReset: environment.dataReset,
            onResetCompleted: onResetCompleted
        ))
    }

    var body: some View {
        NavigationStack {
            ProfileView(model: model)
        }
    }
}

#Preview {
    TabContainerView(environment: AppEnvironment(
        storeControllerProvider: { nil },
        settingsDefaults: .standard
    ))
}
