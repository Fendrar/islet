// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Labels for the personal island's mixer, which says which volume is which.
struct NotchMixerListStrings {
    let macTitle: String
    let macCaption: String
    let appsTitle: String
    let appsCaption: String
    let ownVolume: String
    let ownVolumeHelp: String
    let muteAll: String
    let unmuteAll: String
    let muteAllHelp: String
    let resetAll: String
    let resetAllHelp: String
    let sortByUse: String
    let sortByUseCaption: String

    static func localized(_ language: AppLanguage) -> NotchMixerListStrings {
        language == .es ? spanish : english
    }

    static let english = NotchMixerListStrings(
        macTitle: "Mac",
        macCaption: "The volume keys move the output",
        appsTitle: "Apps",
        appsCaption: "Each one on top of the Mac’s volume",
        ownVolume: "its own volume",
        ownVolumeHelp: "The same volume this app’s own slider shows",
        muteAll: "Mute all",
        unmuteAll: "Unmute all",
        muteAllHelp: "Silences every app in the list; each keeps its level for later",
        resetAll: "Reset",
        resetAllHelp: "Every app back to 100% and sounding",
        sortByUse: "Sort apps by use",
        sortByUseCaption: "The app in front first, then the ones sounding, then the ones you use most. Pinned apps stay on top.")

    static let spanish = NotchMixerListStrings(
        macTitle: "Mac",
        macCaption: "Las teclas de volumen mueven la salida",
        appsTitle: "Apps",
        appsCaption: "Cada una sobre el volumen del Mac",
        ownVolume: "su propio volumen",
        ownVolumeHelp: "El mismo volumen que muestra el control de la app",
        muteAll: "Silenciar todo",
        unmuteAll: "Activar todo",
        muteAllHelp: "Silencia todas las apps de la lista; cada una guarda su nivel para después",
        resetAll: "Restablecer",
        resetAllHelp: "Todas las apps al 100 % y con sonido",
        sortByUse: "Ordenar las apps por uso",
        sortByUseCaption: "Primero la app que tienes delante, luego las que suenan y después las que más usas. Las fijadas siguen arriba.")
}
