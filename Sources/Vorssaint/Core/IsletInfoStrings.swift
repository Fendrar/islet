// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Words the personal build's compact agenda and battery detail add.
struct IsletInfoStrings {
    /// Time left in an event under way, as "40 min left".
    let leftFormat: String
    /// Time to an event later today, as "in 25 min".
    let inFormat: String
    /// The battery's charge over the last day.
    let lastDay: String
    let hoursAgoFormat: String
    let now: String
    /// Time to a full charge while charging, as "Full in 45 min".
    let fullInFormat: String
    /// Time left on battery, as "3 h 8 min left".
    let remainingFormat: String
    let fullyCharged: String
    /// How long ago the Mac last changed between battery and power.
    let unpluggedFormat: String
    let pluggedFormat: String
    let health: String
    /// Today's capacity against the design's, as "5,290 of 5,760 mAh".
    let capacityFormat: String
    let cycles: String
    /// The cycles the battery is designed for, as "of 1,000".
    let cyclesOfFormat: String
    let temperature: String
    let power: String
    let charging: String
    let discharging: String
    let idle: String
    let adapterFormat: String
    let noHistory: String
    let peripherals: String

    static func localized(_ language: AppLanguage) -> IsletInfoStrings {
        language == .es ? spanish : english
    }

    static let english = IsletInfoStrings(
        leftFormat: "%@ left",
        inFormat: "in %@",
        lastDay: "Last 24 hours",
        hoursAgoFormat: "%d h ago",
        now: "Now",
        fullInFormat: "Full in %@",
        remainingFormat: "%@ left",
        fullyCharged: "Fully charged",
        unpluggedFormat: "Unplugged %@",
        pluggedFormat: "Plugged in %@",
        health: "Health",
        capacityFormat: "%@ of %@ mAh",
        cycles: "Cycles",
        cyclesOfFormat: "of %@",
        temperature: "Temperature",
        power: "Power",
        charging: "Charging",
        discharging: "Discharging",
        idle: "Not charging",
        adapterFormat: "%@ adapter",
        noHistory: "No charge history yet",
        peripherals: "Devices")

    static let spanish = IsletInfoStrings(
        leftFormat: "quedan %@",
        inFormat: "en %@",
        lastDay: "Últimas 24 horas",
        hoursAgoFormat: "hace %d h",
        now: "Ahora",
        fullInFormat: "Lleno en %@",
        remainingFormat: "Quedan %@",
        fullyCharged: "Carga completa",
        unpluggedFormat: "Desconectado %@",
        pluggedFormat: "Conectado %@",
        health: "Salud",
        capacityFormat: "%@ de %@ mAh",
        cycles: "Ciclos",
        cyclesOfFormat: "de %@",
        temperature: "Temperatura",
        power: "Consumo",
        charging: "Cargando",
        discharging: "Descargando",
        idle: "Sin cargar",
        adapterFormat: "Cargador de %@",
        noHistory: "Aún no hay historial de carga",
        peripherals: "Dispositivos")
}
