import SwiftUI

struct BoardsTabView: View {
    private let client: BoardsAPIClientProtocol
    @State private var viewModel: BoardsViewModel
    @State private var path = NavigationPath()
    @State private var editMode: EditMode = .inactive
    @State private var showArchive = false
    @State private var appActions = KBAppActionCenter.shared

    init(client: BoardsAPIClientProtocol = BoardsTabView.makeClient()) {
        self.client = client
        _viewModel = State(initialValue: BoardsViewModel(client: client))
    }

    var body: some View {
        NavigationStack(path: $path) {
            listContent
                .background(Palette.Background.page.color)
                .navigationTitle("boards.title")
                .toolbar(
                    path.isEmpty && !showArchive ? .automatic : .hidden,
                    for: .tabBar
                )
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        EditButton()
                            .disabled(viewModel.boards.count < 2)
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showArchive = true
                        } label: {
                            Label(
                                "boards.archive.title",
                                systemImage: "archivebox"
                            )
                        }
                    }
                }
                .environment(\.editMode, $editMode)
                .navigationDestination(for: KBBoard.self) { board in
                    BoardDetailView(boardId: board.id, client: client)
                        .toolbar(.hidden, for: .tabBar)
                }
                .navigationDestination(isPresented: $showArchive) {
                    BoardsArchiveView(client: client)
                        .toolbar(.hidden, for: .tabBar)
                        .onDisappear {
                            Task { await viewModel.reload() }
                        }
                }
                .task {
                    await viewModel.loadIfNeeded()
                }
                .onReceive(
                    NotificationCenter.default
                        .publisher(for: .kbAuthSessionDidChange)
                ) { _ in
                    path = NavigationPath()
                    showArchive = false
                    Task { await viewModel.reloadForAccountSwitch() }
                }
                .onChange(
                    of: appActions.pendingBoardId,
                    initial: true
                ) { _, boardId in
                    guard let boardId else { return }
                    Task { await openBoardFromAction(boardId) }
                }
        }
    }

    @MainActor
    private func openBoardFromAction(_ boardId: String) async {
        if viewModel.boards.isEmpty {
            await viewModel.loadIfNeeded()
        }
        if let board = viewModel.boards.first(where: { $0.id == boardId }) {
            path = NavigationPath()
            path.append(board)
        }
        appActions.clearPendingBoard()
    }

    @ViewBuilder private var listContent: some View {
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
                "boards.empty_title",
                systemImage: "square.grid.2x2",
                description: Text("boards.empty_hint")
            )
            .foregroundStyle(Palette.Text.primary.color)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            boardsList
        }
    }

    private var boardsList: some View {
        List {
            ForEach(viewModel.boards) { board in
                boardRow(board)
            }
            .onMove { source, destination in
                Task {
                    await viewModel
                        .moveBoards(from: source, to: destination)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Palette.Background.page.color)
        .refreshable {
            await viewModel.reload()
        }
    }

    @ViewBuilder
    private func boardRow(_ board: KBBoard) -> some View {
        Group {
            if editMode.isEditing {
                BoardListCellView(board: board, showsChevron: false)
            } else {
                // Button (not NavigationLink): List+NavigationLink still reserves a
                // trailing disclosure gutter even with indicator hidden.
                Button {
                    path.append(board)
                } label: {
                    BoardListCellView(board: board, showsChevron: false)
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityIdentifier("board.row.\(board.id)")
        .listRowInsets(
            EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16)
        )
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                Task { await viewModel.archiveBoard(board) }
            } label: {
                Label(
                    "boards.archive.action",
                    systemImage: "archivebox"
                )
            }
        }
        .contextMenu {
            Button(role: .destructive) {
                Task { await viewModel.archiveBoard(board) }
            } label: {
                Label(
                    "boards.archive.action",
                    systemImage: "archivebox"
                )
            }
        }
    }

    static func makeClient() -> BoardsAPIClientProtocol {
        if UITestRuntime.isUITesting {
            return StubBoardsAPIClient()
        }
        if let remote = URLSessionBoardsAPIClient() {
            return remote
        }
        return StubBoardsAPIClient()
    }
}

#Preview {
    BoardsTabView(client: StubBoardsAPIClient())
}
