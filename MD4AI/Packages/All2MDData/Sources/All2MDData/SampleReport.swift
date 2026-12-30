import Foundation
import All2MDCore

/// Built-in sample for the empty-state "Try sample report" entry.
/// Deliberately contains one short table row so the audit shows 6/7 passed
/// and one safe fix ready, without inventing a user file.
public enum SampleReport {
    public static let sourceName = "Q3 Operating Review (sample).md"

    public static let markdown = """
    # Q3 Operating Review

    Revenue grew 18% quarter over quarter, led by enterprise renewals and a strong close in Asia Pacific.

    ## Revenue by region

    | Region | Q2 | Q3 | Change |
    | --- | ---: | ---: | ---: |
    | North America | 12.4M | 14.6M | +18% |
    | Europe | 8.1M | 9.0M | +11% |
    | Asia Pacific | 5.3M | 6.8M |

    ## Machine-readable summary

    ```json
    { "region": "NA", "growth": 0.18 }
    { "region": "EU", "growth": 0.11 }
    { "region": "APAC", "growth": 0.28 }
    ```

    ![Revenue by region chart](chart.png)

    ## Regional notes

    - Renewals up 22% in North America; two new logos signed.
    - Europe held steady; margin up 1.4 points.
    - Asia Pacific added two enterprise deals.
    """

    public static func execution(sourceName resolvedName: String = SampleReport.sourceName) -> ConversionExecution {
        let doc = parseMarkdown(markdown, sourceName: resolvedName)
        let report = auditDocument(doc.blocks, markdown: markdown)
        var stats = emptyStats()
        stats.bytes = markdown.utf8.count
        stats.blocks = doc.blocks.count
        stats.chars = markdown.count
        stats.lines = countLines(markdown)
        for block in doc.blocks {
            switch block.kind {
            case .heading: stats.headings += 1
            case .table: stats.tables += 1
            case .image: stats.images += 1
            case .list: stats.lists += 1
            default: break
            }
        }
        let outcome = ConvertOutcome(
            ok: true,
            failure: .none,
            message: report.summary,
            detail: "",
            format: .markdown,
            sourceName: resolvedName,
            markdown: markdown,
            report: report,
            blocks: doc.blocks,
            structureInferred: false,
            stats: stats
        )
        return ConversionExecution(
            outcome: outcome,
            markdown: markdown,
            blocks: doc.blocks,
            report: report,
            sourceName: resolvedName,
            formatTag: "md"
        )
    }
}
