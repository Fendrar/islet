// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation
import PDFKit
import Quartz

/// Islet's PDF shrinking: the document is rewritten through a Quartz filter
/// that resamples its pictures and saves them as JPEG, as Preview's "Reduce
/// File Size" does, leaving text, links and vector drawing as they were.
enum MediaPDFSupport {
    struct Settings: Equatable {
        /// Pixels per inch the pictures keep on the page.
        let resolution: Double
        let jpegQuality: Double
        /// The longest side any picture may keep, in pixels.
        let maxPixels: Double
    }

    /// The workspace's three compression levels, by the quality value its
    /// buttons store (0.88, 0.68 and 0.28).
    static func settings(forQuality quality: Double) -> Settings {
        if quality >= 0.78 { return Settings(resolution: 220, jpegQuality: 0.85, maxPixels: 3600) }
        if quality >= 0.48 { return Settings(resolution: 150, jpegQuality: 0.7, maxPixels: 2400) }
        return Settings(resolution: 96, jpegQuality: 0.5, maxPixels: 1600)
    }

    static func filterProperties(_ settings: Settings) -> [String: Any] {
        [
            "Domains": ["Applications": true],
            "FilterType": 1,
            "Name": "Islet PDF",
            "FilterData": [
                "ColorSettings": [
                    "ImageSettings": [
                        "Compression Quality": settings.jpegQuality,
                        "ImageCompression": "ImageJPEGCompress",
                        "ImageScaleSettings": [
                            "ImageResolution": settings.resolution,
                            "ImageScaleInterpolate": true,
                            "ImageSizeMax": settings.maxPixels,
                            "ImageSizeMin": 0,
                        ],
                    ],
                ],
            ],
        ]
    }

    /// Writes the reduced copy; false when PDFKit could not write it.
    static func writeReduced(_ document: PDFDocument, to url: URL, settings: Settings) -> Bool {
        let filter = QuartzFilter(properties: filterProperties(settings))
        return document.write(to: url, withOptions: [PDFDocumentWriteOption(rawValue: "QuartzFilter"): filter as Any])
    }
}
