// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// Words of Islet's PDF tool in the Media workspace and the island.
struct MediaPDFStrings {
    let tool: String
    /// The line under the tool picker.
    let guide: String
    let start: String
    /// The empty workspace's invitation, now that PDFs are welcome too.
    let dropTitle: String
    let locked: String
    let notSmaller: String
    /// The island's and Settings' hint for Optimize media.
    let optimizeDropHint: String

    static func localized(_ language: AppLanguage) -> MediaPDFStrings {
        language == .es ? spanish : english
    }

    static let english = MediaPDFStrings(
        tool: "PDF",
        guide: "Makes a PDF smaller by lightening its pictures. Text stays sharp and selectable.",
        start: "Shrink PDF",
        dropTitle: "Drop a video, an image or a PDF",
        locked: "This PDF is password-protected. Remove its password and try again.",
        notSmaller: "This PDF can’t get any smaller: its pictures are already light, or it has none. No copy was saved.",
        optimizeDropHint: "Drag images, one video or one PDF onto the island, then drop on Optimize media to choose how to save a copy.")

    static let spanish = MediaPDFStrings(
        tool: "PDF",
        guide: "Reduce el peso de un PDF aligerando sus imágenes. El texto sigue nítido y se puede seleccionar.",
        start: "Reducir PDF",
        dropTitle: "Suelta un vídeo, una imagen o un PDF",
        locked: "Este PDF tiene contraseña. Quítasela y vuelve a intentarlo.",
        notSmaller: "Este PDF ya no se puede reducir más: sus imágenes ya son ligeras o no tiene. No se guardó ninguna copia.",
        optimizeDropHint: "Arrastra imágenes, un vídeo o un PDF a la isla y suéltalos en Optimizar contenido para elegir cómo guardar una copia.")
}
