import Foundation
import All2MDCore

/// Resolves OOXML package parts from a ZIP archive into the `All2MDCore` reader inputs.
public enum OfficePackageReader {
    public static func docxParts(_ archive: ZipArchive) throws -> DocxParts {
        DocxParts(
            documentXml: try archive.entryText(named: "word/document.xml"),
            relsXml: archive.optionalText(named: "word/_rels/document.xml.rels"),
            numberingXml: archive.optionalText(named: "word/numbering.xml")
        )
    }

    public static func xlsxParts(_ archive: ZipArchive) throws -> XlsxParts {
        var sheets: [XlsxSheetFile] = []
        for name in archive.entryNames {
            guard name.hasPrefix("xl/worksheets/"), name.hasSuffix(".xml"),
                  !name.contains("/_rels/") else { continue }
            let path = String(name.dropFirst("xl/".count))
            let xml = try archive.entryText(named: name)
            if !xml.isEmpty {
                sheets.append(XlsxSheetFile(path: path, xml: xml))
            }
        }
        return XlsxParts(
            workbookXml: try archive.entryText(named: "xl/workbook.xml"),
            relsXml: archive.optionalText(named: "xl/_rels/workbook.xml.rels"),
            sharedStringsXml: archive.optionalText(named: "xl/sharedStrings.xml"),
            stylesXml: archive.optionalText(named: "xl/styles.xml"),
            sheets: sheets
        )
    }

    public static func pptxParts(_ archive: ZipArchive) throws -> PptxParts {
        var slides: [PptxSlideFile] = []
        for name in archive.entryNames {
            guard name.hasPrefix("ppt/slides/"), name.hasSuffix(".xml"),
                  !name.contains("/_rels/") else { continue }
            let baseName = (name as NSString).lastPathComponent
            let path = String(name.dropFirst("ppt/".count))
            let rels = archive.optionalText(named: "ppt/slides/_rels/\(baseName).rels")
            var notesXml: String?
            if let rels, !rels.isEmpty {
                for rel in parsePptxRels(rels) where rel.kind == "notesSlide" {
                    let candidate = "ppt/\(rel.target)"
                    if let text = archive.optionalText(named: candidate) {
                        notesXml = text
                    } else if let match = archive.entryNames.first(where: { $0.hasSuffix("/\(rel.target)") || $0 == rel.target }) {
                        notesXml = archive.optionalText(named: match)
                    }
                }
            }
            slides.append(PptxSlideFile(
                path: path,
                xml: try archive.entryText(named: name),
                relsXml: rels,
                notesXml: notesXml
            ))
        }
        slides.sort { lhs, rhs in
            slideNumber(lhs.path) < slideNumber(rhs.path)
        }

        var layouts: [PptxLayoutFile] = []
        for name in archive.entryNames {
            guard name.hasPrefix("ppt/slideLayouts/"), name.hasSuffix(".xml"),
                  !name.contains("/_rels/") else { continue }
            let path = String(name.dropFirst("ppt/".count))
            let xml = try archive.entryText(named: name)
            if !xml.isEmpty {
                layouts.append(PptxLayoutFile(path: path, xml: xml))
            }
        }
        layouts.sort { lhs, rhs in
            slideNumber(lhs.path) < slideNumber(rhs.path)
        }

        return PptxParts(
            presentationXml: try archive.entryText(named: "ppt/presentation.xml"),
            relsXml: archive.optionalText(named: "ppt/_rels/presentation.xml.rels"),
            slides: slides,
            layouts: layouts.isEmpty ? nil : layouts
        )
    }

    private static func slideNumber(_ path: String) -> Int {
        let digits = path.reversed().prefix { $0.isNumber }.reversed()
        return Int(String(digits)) ?? 0
    }
}
