import SwiftUI

struct BoardsArchiveView: View {
    private let client: BoardsAPIClientProtocol
    @State private var viewModel: BoardsArchiveViewModel

    init(client: BoardsAPIClientProtocol) {
        self.client = client
        _viewModel = State(initialValue: BoardsArchiveViewModel(client: client))
    }

    var body: some View {
        Group {
            if viewModel.isLoading, viewModel.boards.isEmpty {
                ProgressView("boards.loading")
                    .foregroundStyle(Palette.Text.secondary.color)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let loadError = viewModel.loadError,
                viewModel.boards.isEmpty {
                ContentUnavailableView(
                    "boards.could_not_load",
                    systemImage: "exclamationmark.triangle",
                    description: Text(loadError)
                )
                .foregroundStyle(Palette.Text.primary.color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.boards.isEmpty {
                ContentUnavailableView(
                    "boards.archive.empty_title",
                    systemImage: "archivebox",
                    description: Text("boards.archive.empty_hint")
                )
                .foregroundStyle(Palette.Text.primary.color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                archiveList
            }
        }
        .background(Palette.Background.page.color)
        .navigationTitle("boards.archive.title")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.load()
        }
    }

    private var archiveList: some View {
        List {
            ForEach(viewModel.boards) { board in
                BoardListCellView(board: board, showsChevron: false)
                    .listRowInsets(
                        EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16)
                    )
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .swipeActions(
                        edge: .trailing,
                        allowsFullSwipe: true
                    ) {
                        Button {
                            Task { await viewModel.restore(board) }
                        } label: {
                            Label(
                                "boards.restore",
                                systemImage: "arrow.uturn.backward"
                            )
                        }
                        .tint(Palette.UI.accent.color)
                    }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Palette.Background.page.color)
        .refreshable {
            await viewModel.load()
        }
    }
}

#Preview {
    NavigationStack {
        BoardsArchiveView(client: StubBoardsAPIClient())
    }
}
