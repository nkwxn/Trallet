//
//  StorageRecoveryView.swift
//  Trallet
//
//  Recoverable storage failure UI. Copy is user-facing only and never reveals
//  implementation details or private data.
//

import SwiftUI

struct StorageRecoveryView: View {
    let state: StorageState
    let onRetry: () -> Void

    private let backgroundColor = Color("BackgroundColor")
    private let accentColor = Color("AccentColor")

    var body: some View {
        ZStack {
            backgroundColor.ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(accentColor)
                    .accessibilityHidden(true)

                Text(state.title)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .multilineTextAlignment(.center)

                Text(state.message)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button(action: onRetry) {
                    Text("Try Again")
                        .font(.body.weight(.semibold))
                        .frame(minWidth: 160, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(accentColor)
                .accessibilityLabel("Try opening your data again")
            }
            .padding(24)
            .frame(maxWidth: 420)
        }
    }
}

#Preview {
    StorageRecoveryView(state: .unavailable(.migrationFailed), onRetry: {})
}
