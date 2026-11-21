import SwiftUI

struct ImagePreviewSheet: View {
    let imageURL: URL
    @Environment(\.dismiss)
    private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let image = UIImage.kbImage(contentsOf: imageURL) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black)
                } else {
                    ContentUnavailableView(
                        "preview.unavailable",
                        systemImage: "photo"
                    )
                }
            }
            .navigationTitle("preview.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close") { dismiss() }
                }
            }
        }
    }
}
