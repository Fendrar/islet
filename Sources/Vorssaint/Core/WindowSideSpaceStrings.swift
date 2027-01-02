// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Words of Islet's window button, in the island and in Settings.
struct WindowSideSpaceStrings {
    let title: String
    let caption: String
    /// The same in a line, for the island’s tile.
    let tile: String
    let leading: String
    let noWindow: String

    static func localized(_ language: AppLanguage) -> WindowSideSpaceStrings {
        language == .es ? spanish : english
    }

    static let english = WindowSideSpaceStrings(
        title: "Fit window",
        caption: "The window in front takes the display up to its right edge and leaves this space free on the left. Again, and it goes back to how it was. It’s also a button in the island’s Utilities.",
        tile: "Leaves the left side free",
        leading: "Free space on the left",
        noWindow: "No window to fit")

    static let spanish = WindowSideSpaceStrings(
        title: "Ajustar ventana",
        caption: "La ventana que tienes delante ocupa la pantalla hasta el borde derecho y deja libre este espacio a la izquierda. Otra vez, y vuelve a como estaba. También es un botón en Utilidades, en la isla.",
        tile: "Deja libre el lado izquierdo",
        leading: "Espacio libre a la izquierda",
        noWindow: "No hay ventana que ajustar")
}
