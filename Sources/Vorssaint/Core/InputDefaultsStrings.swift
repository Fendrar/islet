// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Words of Islet's normal mode, in the island and in Settings.
struct InputDefaultsStrings {
    let title: String
    let caption: String
    /// The same in a line, for the island’s tile.
    let tile: String
    let turnedOn: String
    let turnedOff: String

    static func localized(_ language: AppLanguage) -> InputDefaultsStrings {
        language == .es ? spanish : english
    }

    static let english = InputDefaultsStrings(
        title: "Normal mode",
        caption: "For a while, the keyboard and the mouse work as on any Mac: no changed keys, inverted or smooth scrolling, clicks with modifiers or side buttons. Nothing here is lost: it all comes back when you turn this off or open Vorssaint again.",
        tile: "Keyboard and mouse as on any Mac",
        turnedOn: "Normal mode",
        turnedOff: "Your settings are back")

    static let spanish = InputDefaultsStrings(
        title: "Modo normal",
        caption: "Por un rato, el teclado y el mouse funcionan como en cualquier Mac: sin teclas cambiadas, desplazamiento invertido o suave, clics con modificador ni botones laterales. No se pierde nada: todo vuelve al apagarlo o al abrir Vorssaint otra vez.",
        tile: "Teclado y mouse como en cualquier Mac",
        turnedOn: "Modo normal",
        turnedOff: "Tus ajustes, de vuelta")
}
