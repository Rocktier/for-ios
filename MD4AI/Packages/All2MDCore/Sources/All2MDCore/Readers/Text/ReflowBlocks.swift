import Foundation

public func reflowedToBlocks(_ reflowed: [ReflowedBlock], sourceKind: String) -> [DocBlock] {
    var out: [DocBlock] = []
    var pendingItems: [DocListItem] = []
    var pendingPage = 0
    var pendingIndex = 0
    var itemIndex = 0

    for item in reflowed {
        if item.kind == .listItem {
            if pendingItems.isEmpty {
                pendingPage = item.page
                pendingIndex = itemIndex
            }
            pendingItems.append(makeListItem(inlines: plainToInlines(item.text), task: .notTask))
            itemIndex += 1
            continue
        }

        if !pendingItems.isEmpty {
            out.append(makeList(
                ordered: false,
                items: pendingItems,
                origin: BlockOrigin(from: sourceKind, page: pendingPage, index: pendingIndex)
            ))
            pendingItems = []
        }

        if item.kind == .heading {
            out.append(makeHeading(
                level: item.level,
                inlines: plainToInlines(item.text),
                origin: BlockOrigin(from: sourceKind, page: item.page, index: itemIndex)
            ))
            itemIndex += 1
            continue
        }

        if item.kind == .table {
            let rows = item.rows ?? []
            if !rows.isEmpty {
                let header = rows[0]
                let body = Array(rows.dropFirst())
                out.append(makeTable(
                    header: header,
                    rows: body,
                    aligns: [],
                    origin: BlockOrigin(from: sourceKind, page: item.page, index: itemIndex)
                ))
                itemIndex += 1
            }
            continue
        }

        if item.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            continue
        }
        out.append(makeParagraph(
            inlines: plainToInlines(item.text),
            origin: BlockOrigin(from: sourceKind, page: item.page, index: itemIndex)
        ))
        itemIndex += 1
    }

    if !pendingItems.isEmpty {
        out.append(makeList(
            ordered: false,
            items: pendingItems,
            origin: BlockOrigin(from: sourceKind, page: pendingPage, index: pendingIndex)
        ))
    }

    return out
}
