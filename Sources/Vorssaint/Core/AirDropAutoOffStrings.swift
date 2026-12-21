// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Words of Islet's AirDrop switch-off, in Settings and its notification.
struct AirDropAutoOffStrings {
    let title: String
    let caption: String
    let notificationTitle: String
    let notificationBody: String

    static func localized(_ language: AppLanguage) -> AirDropAutoOffStrings {
        language == .es ? spanish : english
    }

    static let english = AirDropAutoOffStrings(
        title: "Turn AirDrop off when unused",
        caption: "After 15 minutes without receiving anything, AirDrop stops receiving. Turn it back on from Control Center when you need it.",
        notificationTitle: "AirDrop turned off",
        notificationBody: "It went 15 minutes without receiving anything.")

    static let spanish = AirDropAutoOffStrings(
        title: "Apagar AirDrop sin uso",
        caption: "Tras 15 minutos sin recibir nada, AirDrop deja de recibir. Vuelve a activarlo desde el Centro de control cuando lo necesites.",
        notificationTitle: "AirDrop apagado",
        notificationBody: "Llevaba 15 minutos sin recibir nada.")
}
