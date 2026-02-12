import SwiftUI

struct TOCPopoverView: View {
    let headings: [HeadingInfo]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Table of Contents")
                .font(.headline)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(headings) { heading in
                        Button {
                            NotificationCenter.default.post(
                                name: .scrollToHeading,
                                object: heading.id
                            )
                        } label: {
                            Text(heading.text)
                                .font(fontForLevel(heading.level))
                                .foregroundStyle(heading.level <= 2 ? .primary : .secondary)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.leading, CGFloat((heading.level - 1) * 16))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .background {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color.accentColor.opacity(0.001)) // Hit target
                        }
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }

    private func fontForLevel(_ level: Int) -> Font {
        switch level {
        case 1: .body.bold()
        case 2: .body.weight(.medium)
        case 3: .callout
        default: .caption
        }
    }
}
