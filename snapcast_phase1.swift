// ============================================================
// SnapCast — Phase 1: Foundation
// File structure (all in one paste, split into files in Xcode):
//
//  SnapCastApp.swift
//  AppState.swift
//  PhotoLibraryManager.swift
//  MediaAsset.swift
//  ContentView.swift
//  EventListView.swift
//  ApprovalQueueView.swift
//  SettingsView.swift
// ============================================================

// MARK: - SnapCastApp.swift
import SwiftUI

@main
struct SnapCastApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
        }
    }
}

// MARK: - AppState.swift
import Foundation
import Combine

@MainActor
class AppState: ObservableObject {
    @Published var events: [PhotoEvent] = []
    @Published var approvalQueue: [ContentPackage] = []
    @Published var libraryPermission: LibraryPermission = .notDetermined
    @Published var isScanning = false
    @Published var scanProgress: Double = 0

    enum LibraryPermission {
        case notDetermined, authorized, limited, denied
    }
}

// MARK: - MediaAsset.swift
import Foundation
import Photos
import CoreLocation

struct MediaAsset: Identifiable {
    let id: String
    let asset: PHAsset
    let captureDate: Date
    let location: CLLocation?
    let isFavorite: Bool

    // Aesthetic score — populated by Phase 2 Vision pass
    var aestheticScore: Double = 0.0
    var isTopShot: Bool = false

    init(asset: PHAsset) {
        self.id = asset.localIdentifier
        self.asset = asset
        self.captureDate = asset.creationDate ?? .distantPast
        self.location = asset.location
        self.isFavorite = asset.isFavorite
    }
}

struct PhotoEvent: Identifiable {
    let id: UUID = UUID()
    var name: String          // e.g. "Mercedes-Benz Museum, Stuttgart"
    var date: Date
    var assets: [MediaAsset]
    var topShots: [MediaAsset] { assets.filter(\.isTopShot) }
    var coverAsset: MediaAsset? { topShots.first ?? assets.first }

    // Phase 3 populates these
    var contentPackage: ContentPackage?
}

struct ContentPackage: Identifiable {
    let id: UUID = UUID()
    var event: PhotoEvent
    var feedPost: FeedPost?
    var reel: ReelDraft?
    var story: StoryDraft?
    var status: PackageStatus = .pending

    enum PackageStatus { case pending, approved, posted, discarded }
}

struct FeedPost {
    var image: UIImage
    var caption: String
    var hashtags: [String]
}

struct ReelDraft {
    var videoURL: URL
    var caption: String
    var thumbnailImage: UIImage?
}

struct StoryDraft {
    var image: UIImage
    var overlayText: String?
}

// MARK: - PhotoLibraryManager.swift
import Photos
import UIKit

@MainActor
class PhotoLibraryManager: ObservableObject {
    static let shared = PhotoLibraryManager()

    // Request photo library access
    func requestPermission() async -> PHAuthorizationStatus {
        await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }

    // Fetch recent assets — last N days
    func fetchRecentAssets(days: Int = 30) async -> [MediaAsset] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        let opts = PHFetchOptions()
        opts.predicate = NSPredicate(
            format: "creationDate > %@ AND mediaType == %d",
            cutoff as NSDate, PHAssetMediaType.image.rawValue
        )
        opts.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        opts.includeAssetSourceTypes = [.typeUserLibrary]

        let result = PHAsset.fetchAssets(with: .image, options: opts)
        var assets: [MediaAsset] = []
        result.enumerateObjects { asset, _, _ in
            assets.append(MediaAsset(asset: asset))
        }
        return assets
    }

    // Load full-size UIImage from a PHAsset
    func loadImage(for asset: PHAsset, targetSize: CGSize = PHImageManagerMaximumSize) async -> UIImage? {
        await withCheckedContinuation { cont in
            let opts = PHImageRequestOptions()
            opts.deliveryMode = .highQualityFormat
            opts.isNetworkAccessAllowed = false // on-device only
            opts.isSynchronous = false

            PHImageManager.default().requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFit,
                options: opts
            ) { img, _ in
                cont.resume(returning: img)
            }
        }
    }
}

// MARK: - EventClusterer.swift  (simple time+GPS grouping — Phase 2 adds DBSCAN)
import CoreLocation

struct EventClusterer {
    // Group assets into events using time gaps and GPS proximity
    // Gap > 4 hours OR distance > 5km = new event
    static func cluster(assets: [MediaAsset]) -> [PhotoEvent] {
        guard !assets.isEmpty else { return [] }

        let sorted = assets.sorted { $0.captureDate < $1.captureDate }
        var events: [PhotoEvent] = []
        var current: [MediaAsset] = [sorted[0]]

        for i in 1..<sorted.count {
            let prev = sorted[i - 1]
            let curr = sorted[i]

            let timeDiff = curr.captureDate.timeIntervalSince(prev.captureDate)
            let distDiff: Double = {
                guard let l1 = prev.location, let l2 = curr.location else { return 0 }
                return l1.distance(from: l2)
            }()

            let newEvent = timeDiff > 4 * 3600 || distDiff > 5000

            if newEvent {
                events.append(buildEvent(from: current))
                current = [curr]
            } else {
                current.append(curr)
            }
        }
        if !current.isEmpty {
            events.append(buildEvent(from: current))
        }

        return events.sorted { $0.date > $1.date }
    }

    private static func buildEvent(from assets: [MediaAsset]) -> PhotoEvent {
        let midDate = assets[assets.count / 2].captureDate
        let name = inferEventName(from: assets, date: midDate)
        return PhotoEvent(name: name, date: midDate, assets: assets)
    }

    // Infer a human-readable event name from metadata
    // Phase 2 will replace this with reverse-geocoding + scene classification
    private static func inferEventName(from assets: [MediaAsset], date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateStyle = .medium
        fmt.timeStyle = .none

        if let loc = assets.compactMap(\.location).first {
            // Placeholder — Phase 2 uses CLGeocoder
            let lat = String(format: "%.2f", loc.coordinate.latitude)
            let lon = String(format: "%.2f", loc.coordinate.longitude)
            return "Event at \(lat), \(lon) · \(fmt.string(from: date))"
        }
        return "Photo session · \(fmt.string(from: date))"
    }
}

// MARK: - ContentView.swift
import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var libManager = PhotoLibraryManager.shared
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            EventListView()
                .tabItem {
                    Label("Events", systemImage: "photo.stack")
                }
                .tag(0)

            ApprovalQueueView()
                .tabItem {
                    Label("Queue", systemImage: "checkmark.circle")
                }
                .badge(appState.approvalQueue.filter { $0.status == .pending }.count)
                .tag(1)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
                .tag(2)
        }
        .task {
            await requestAndScan()
        }
    }

    private func requestAndScan() async {
        let status = await libManager.requestPermission()
        switch status {
        case .authorized:
            appState.libraryPermission = .authorized
            await scanLibrary()
        case .limited:
            appState.libraryPermission = .limited
            await scanLibrary()
        default:
            appState.libraryPermission = .denied
        }
    }

    private func scanLibrary() async {
        appState.isScanning = true
        let raw = await libManager.fetchRecentAssets(days: 60)
        let events = EventClusterer.cluster(assets: raw)
        appState.events = events
        appState.isScanning = false
    }
}

// MARK: - EventListView.swift
import SwiftUI
import Photos

struct EventListView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        NavigationStack {
            Group {
                if appState.isScanning {
                    ProgressView("Scanning library…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if appState.events.isEmpty {
                    ContentUnavailableView(
                        "No events found",
                        systemImage: "photo.on.rectangle.angled",
                        description: Text("Take some photos or allow library access.")
                    )
                } else {
                    List(appState.events) { event in
                        NavigationLink(destination: EventDetailView(event: event)) {
                            EventRowView(event: event)
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("SnapCast")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if appState.isScanning {
                        ProgressView()
                    }
                }
            }
        }
    }
}

struct EventRowView: View {
    let event: PhotoEvent
    @State private var cover: UIImage?

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let img = cover {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                } else {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.2))
                        .overlay(Image(systemName: "photo").foregroundStyle(.secondary))
                }
            }
            .frame(width: 72, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 4) {
                Text(event.name)
                    .font(.headline)
                    .lineLimit(2)
                Text("\(event.assets.count) photos · \(event.date.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if event.contentPackage != nil {
                    Label("Ready to post", systemImage: "checkmark.circle.fill")
                        .font(.caption2)
                        .foregroundStyle(.green)
                }
            }
        }
        .padding(.vertical, 4)
        .task {
            guard let asset = event.coverAsset?.asset else { return }
            cover = await PhotoLibraryManager.shared.loadImage(
                for: asset,
                targetSize: CGSize(width: 144, height: 144)
            )
        }
    }
}

// MARK: - EventDetailView.swift  (stub — Phase 3 fills this out)
struct EventDetailView: View {
    let event: PhotoEvent

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 4) {
                ForEach(event.assets) { asset in
                    AssetThumbnailView(asset: asset)
                }
            }
            .padding(4)
        }
        .navigationTitle(event.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Create Content") {
                    // Phase 3: trigger ContentEngine
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }
}

struct AssetThumbnailView: View {
    let asset: MediaAsset
    @State private var img: UIImage?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if let img {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                } else {
                    Rectangle().fill(Color.secondary.opacity(0.15))
                }
            }
            .frame(width: 100, height: 100)
            .clipShape(RoundedRectangle(cornerRadius: 6))

            if asset.isTopShot {
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
                    .padding(4)
            }
        }
        .task {
            img = await PhotoLibraryManager.shared.loadImage(
                for: asset.asset,
                targetSize: CGSize(width: 200, height: 200)
            )
        }
    }
}

// MARK: - ApprovalQueueView.swift
import SwiftUI

struct ApprovalQueueView: View {
    @EnvironmentObject var appState: AppState

    var pending: [ContentPackage] {
        appState.approvalQueue.filter { $0.status == .pending }
    }

    var body: some View {
        NavigationStack {
            Group {
                if pending.isEmpty {
                    ContentUnavailableView(
                        "Queue is empty",
                        systemImage: "tray",
                        description: Text("Content ready for your approval will appear here.")
                    )
                } else {
                    List(pending) { pkg in
                        ContentPackageRowView(package: pkg)
                    }
                }
            }
            .navigationTitle("Approval Queue")
        }
    }
}

struct ContentPackageRowView: View {
    let package: ContentPackage

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(package.event.name)
                .font(.headline)
            HStack(spacing: 12) {
                FormatBadge(label: "Feed", ready: package.feedPost != nil)
                FormatBadge(label: "Reel", ready: package.reel != nil)
                FormatBadge(label: "Story", ready: package.story != nil)
            }
        }
        .padding(.vertical, 4)
    }
}

struct FormatBadge: View {
    let label: String
    let ready: Bool

    var body: some View {
        Label(label, systemImage: ready ? "checkmark.circle.fill" : "circle.dashed")
            .font(.caption2)
            .foregroundStyle(ready ? .green : .secondary)
    }
}

// MARK: - SettingsView.swift
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @AppStorage("scanDays") private var scanDays = 30
    @AppStorage("autoGenerateContent") private var autoGenerate = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Library") {
                    Stepper("Scan last \(scanDays) days", value: $scanDays, in: 7...365, step: 7)
                    LabeledContent("Permission") {
                        Text(permissionLabel)
                            .foregroundStyle(permissionColor)
                    }
                }
                Section("Content generation") {
                    Toggle("Auto-generate on scan", isOn: $autoGenerate)
                    NavigationLink("Caption style") {
                        Text("Caption preferences — Phase 3")
                    }
                    NavigationLink("Hashtag sets") {
                        Text("Hashtag management — Phase 3")
                    }
                }
                Section("Privacy") {
                    LabeledContent("Network access") {
                        Text("Only after your approval")
                            .foregroundStyle(.green)
                    }
                    LabeledContent("AI processing") {
                        Text("On-device only")
                            .foregroundStyle(.green)
                    }
                }
                Section("About") {
                    LabeledContent("Version", value: "0.1.0 — Phase 1")
                    Link("GitHub", destination: URL(string: "https://github.com/YOUR_USERNAME/SnapCast")!)
                }
            }
            .navigationTitle("Settings")
        }
    }

    var permissionLabel: String {
        switch appState.libraryPermission {
        case .authorized: "Full access"
        case .limited: "Limited access"
        case .denied: "Denied — tap to open Settings"
        case .notDetermined: "Not requested yet"
        }
    }

    var permissionColor: Color {
        switch appState.libraryPermission {
        case .authorized: .green
        case .limited: .orange
        default: .red
        }
    }
}
