// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Words of Islet's return to Contacts Only, in Settings, the island and the
/// notification used when the island cannot show it.
struct AirDropAutoOffStrings {
    let title: String
    let caption: String
    let notice: String
    let notificationTitle: String
    let notificationBody: String

    static func localized(_ language: AppLanguage) -> AirDropAutoOffStrings {
        language == .es ? spanish : english
    }

    static let english = AirDropAutoOffStrings(
        title: "Return AirDrop to Contacts Only",
        caption: "When AirDrop is open to everyone, 15 minutes without receiving anything take it back to Contacts Only. Your own devices and your contacts still find this Mac.",
        notice: "AirDrop: Contacts Only",
        notificationTitle: "AirDrop is back to Contacts Only",
        notificationBody: "It was open to everyone for 15 minutes without receiving anything.")

    static let spanish = AirDropAutoOffStrings(
        title: "Volver AirDrop a Solo contactos",
        caption: "Si AirDrop está abierto a todos, tras 15 minutos sin recibir nada vuelve a Solo contactos. Tus dispositivos y tus contactos siguen encontrando este Mac.",
        notice: "AirDrop: solo contactos",
        notificationTitle: "AirDrop vuelve a Solo contactos",
        notificationBody: "Llevaba 15 minutos abierto a todos sin recibir nada.")
}
