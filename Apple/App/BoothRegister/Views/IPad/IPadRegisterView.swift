import SwiftUI
import SwiftData
import PhotosUI

struct IPadRegisterView: View {
    @AppStorage("BoothRegister.Currency") private var currency: Currency = .yen
    @Environment(\.modelContext) private var context
    @Bindable var event: BoothEvent
    @Bindable var day: BoothEventDay
    @Bindable var cart: CartStore
    @State private var mode: RegisterMode = .grid
    @State private var oosItem: InventoryItem?
    @State private var showPayment = false
    @State private var showEdit = false
    @State private var photosPick: PhotosPickerItem?
    @State private var showPhotoPicker = false
    @State private var showClearConfirm = false
    @State private var flight = CartFlightController()

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.width < 720
            HStack(spacing: 0) {
                main
                if !compact {
                    Divider()
                    cartPane
                        .frame(width: 320)
                        .reportGlobalFrame { flight.sidebarListAnchor = $0 }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if compact && cart.count > 0 {
                    Color.clear.frame(height: POSCartBar.collapsedHeight + 32)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if compact && cart.count > 0 {
                    POSCartBar(cart: cart, flight: flight) { showPayment = true }
                        .frame(maxWidth: 400)
                        .padding()
                }
            }
            .overlay {
                CartFlightOverlay(controller: flight)
            }
            .onChange(of: compact) { _, isCompact in
                if isCompact { flight.sidebarListAnchor = .zero }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Register.POS.Title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Register.Register.Mode", selection: $mode) {
                    Image(systemName: "square.grid.2x2").tag(RegisterMode.grid)
                    Image(systemName: "list.bullet").tag(RegisterMode.list)
                    Image(systemName: "photo").tag(RegisterMode.oshinagaki)
                }
                .pickerStyle(.segmented)
                .frame(width: 160)
            }
            if mode == .oshinagaki {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showEdit = true } label: {
                        Label("Register.Common.Edit", systemImage: "pencil")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Register.Oshinagaki.Edit.Image.Change", systemImage: "photo") {
                            showPhotoPicker = true
                        }
                        Button("Register.Oshinagaki.Edit.Clear", systemImage: "trash.slash", role: .destructive) {
                            showClearConfirm = true
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                }
            }
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $photosPick, matching: .images)
        .onChange(of: photosPick) { _, newValue in
            Task { await loadPhoto(newValue) }
        }
        .alert(
            "Register.POS.OOS.Title \(oosItem?.name ?? "")",
            isPresented: Binding(get: { oosItem != nil }, set: { if !$0 { oosItem = nil } })
        ) {
            Button("Register.Common.Cancel", role: .cancel) { oosItem = nil }
            Button("Register.POS.OOS.Continue", role: .destructive) {
                if let item = oosItem { cart.add(item) }
                oosItem = nil
            }
        } message: {
            Text("Register.POS.OOS.Message")
        }
        .confirmationDialog(
            "Register.Oshinagaki.Clear.Confirm.Title",
            isPresented: $showClearConfirm,
            titleVisibility: .visible
        ) {
            Button("Register.Common.Delete", role: .destructive) { clearAllRegions() }
            Button("Register.Common.Cancel", role: .cancel) { }
        } message: {
            Text("Register.Oshinagaki.Clear.Confirm.Message")
        }
        .fullScreenCover(isPresented: $showEdit) {
            OshinagakiEditView(event: event, day: day)
        }
        .sheet(isPresented: $showPayment) {
            PaymentSheet(cart: cart, event: event, day: day) { showPayment = false }
        }
    }

    private var sortedItems: [InventoryItem] {
        event.items.sorted { $0.sortIndex < $1.sortIndex }
    }

    private var main: some View {
        ZStack {
            switch mode {
            case .grid:
                if sortedItems.isEmpty {
                    ContentUnavailableView("Register.POS.Title", systemImage: "cart")
                } else {
                    ScrollView {
                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 160, maximum: 220), spacing: 12)],
                            spacing: 12
                        ) {
                            ForEach(sortedItems, id: \.id) { item in
                                POSGridCard(item: item, day: day, cart: cart) { tap(item) }
                                    .reportGlobalFrame { flight.sourceAnchors[item.persistentModelID] = $0 }
                            }
                        }
                        .padding(20)
                    }
                }
            case .list:
                if sortedItems.isEmpty {
                    ContentUnavailableView("Register.POS.Title", systemImage: "cart")
                } else {
                    List(sortedItems, id: \.id) { item in
                        POSListRow(
                            item: item,
                            day: day,
                            cart: cart,
                            onThumbFrame: { flight.sourceAnchors[item.persistentModelID] = $0 },
                            onAdd: { tap(item) }
                        )
                    }
                    .listStyle(.plain)
                }
            case .oshinagaki:
                if event.oshinagakiImage == nil && event.items.allSatisfy({ !$0.hasRegion }) {
                    OshinagakiEmptyView(showEdit: $showEdit)
                } else {
                    ZoomableOshinagakiCanvas(
                        imageData: event.oshinagakiImage,
                        items: event.items,
                        day: day,
                        cart: cart,
                        onTap: { item, rect in tapOshinagaki(item, rect) }
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var cartPane: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Register.POS.Cart.Title")
                    .font(.headline)
                Spacer()
                Button("Register.POS.Cart.Clear", role: .destructive) { cart.clear() }
                    .buttonStyle(.borderless)
                    .disabled(cart.lines.isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            Divider()

            if cart.lines.isEmpty {
                ContentUnavailableView(
                    "Register.POS.Cart.Title",
                    systemImage: "cart",
                    description: Text("Register.POS.Cart.Empty.Description")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(cart.lines.enumerated()), id: \.element.id) { idx, line in
                            CartLineRow(line: line, cart: cart, flight: flight)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                            if idx < cart.lines.count - 1 {
                                Divider().padding(.leading, 72)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            Button { showPayment = true } label: {
                HStack {
                    Text("Register.POS.Cart.Continue")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(currency.format(cart.subtotal))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .frame(height: 56)
                .glassEffect(.regular.tint(Brand.tint).interactive(), in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(cart.lines.isEmpty)
            .padding(16)
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        defer { photosPick = nil }
        if let data = try? await item.loadTransferable(type: Data.self) {
            await MainActor.run {
                event.oshinagakiImage = data
                try? context.save()
            }
        }
    }

    private func clearAllRegions() {
        for item in event.items { item.regionRect = .zero }
        try? context.save()
    }
}

private extension IPadRegisterView {
    func tap(_ item: InventoryItem) {
        let rect = flight.sourceAnchors[item.persistentModelID] ?? .zero
        let corner: CGFloat = mode == .grid ? 16 : 10
        addToCart(item, from: rect, corner: corner, visual: CartFlightFactory.visual(for: item))
    }

    func tapOshinagaki(_ item: InventoryItem, _ rect: CGRect) {
        addToCart(
            item,
            from: rect,
            corner: 12,
            visual: CartFlightFactory.oshinagakiVisual(for: item, background: event.oshinagakiImage),
            fadeOnly: true
        )
    }

    func addToCart(
        _ item: InventoryItem,
        from rect: CGRect,
        corner: CGFloat,
        visual: FlyVisual,
        fadeOnly: Bool = false
    ) {
        let remaining = max(0, item.available(on: day) - cart.qty(for: item))
        if remaining == 0 { oosItem = item; return }
        cart.add(item)
        guard rect != .zero else { return }
        flight.launch(CartFlight(
            visual: visual,
            start: rect,
            corner: corner,
            fadeOnly: fadeOnly,
            targetItemID: item.persistentModelID
        ))
    }
}
