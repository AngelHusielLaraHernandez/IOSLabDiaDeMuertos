//
//  AppTheme.swift
//  OfrendaDiaDeMuertosProyecto
//
//  Created by Angel Lara on 16/10/26.
//

import SwiftUI

/// Paleta  del prototipo 
enum AppTheme {
    static let background = Color(red: 0.11, green: 0.05, blue: 0.18)
    static let surface = Color(red: 0.21, green: 0.13, blue: 0.30)
    static let accent = Color(red: 0.96, green: 0.65, blue: 0.25)
    static let secondaryText = Color(red: 0.78, green: 0.75, blue: 0.84)

    static var screenBackground: some View {
        background.overlay(alignment: .top) {
            LinearGradient(colors: [surface.opacity(0.75), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 290)
        }
    }
}

extension View {
    func fondoAplicacion() -> some View {
        background { AppTheme.screenBackground.ignoresSafeArea() }
    }
}
