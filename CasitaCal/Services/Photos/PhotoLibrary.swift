import CoreLocation
import Observation
import Photos
import UIKit

/// Reads photos from one album the family chooses (ideally an iCloud Shared Album
/// that everyone can add to from their phones).
@MainActor
@Observable
final class PhotoLibrary {
    struct Album: Identifiable, Hashable {
        var id: String
        var title: String
        var count: Int
        var isShared: Bool
        var isFavorites = false
    }

    private(set) var authorization: PHAuthorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    private(set) var albums: [Album] = []
    private(set) var assetIDs: [String] = []

    var selectedAlbumId: String? {
        didSet {
            UserDefaults.standard.set(selectedAlbumId, forKey: Self.albumKey)
            loadAssets()
        }
    }

    var selectedAlbum: Album? { albums.first { $0.id == selectedAlbumId } }
    var canRead: Bool { authorization == .authorized || authorization == .limited }
    var isLimited: Bool { authorization == .limited }

    private static let albumKey = "photos.albumId"
    private let imageManager = PHCachingImageManager()

    init() {
        selectedAlbumId = UserDefaults.standard.string(forKey: Self.albumKey)
        if canRead { reload() }
    }

    func requestAccess() async {
        authorization = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        if canRead { reload() }
    }

    func reload() {
        authorization = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard canRead else { return }
        var found: [Album] = []
        let imagesOnly = PHFetchOptions()
        imagesOnly.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)

        func collect(_ type: PHAssetCollectionType, _ subtype: PHAssetCollectionSubtype, shared: Bool, favorites: Bool = false) {
            PHAssetCollection.fetchAssetCollections(with: type, subtype: subtype, options: nil)
                .enumerateObjects { collection, _, _ in
                    let count = PHAsset.fetchAssets(in: collection, options: imagesOnly).count
                    guard count > 0 || favorites else { return } // always offer Favorites, even if empty
                    found.append(Album(id: collection.localIdentifier,
                                       title: collection.localizedTitle ?? "Untitled",
                                       count: count, isShared: shared, isFavorites: favorites))
                }
        }
        collect(.smartAlbum, .smartAlbumFavorites, shared: false, favorites: true)
        collect(.album, .albumCloudShared, shared: true)
        collect(.album, .albumRegular, shared: false)
        func rank(_ a: Album) -> Int { a.isFavorites ? 0 : (a.isShared ? 1 : 2) }
        albums = found.sorted { (rank($0), $0.title) < (rank($1), $1.title) }
        loadAssets()
    }

    private func loadAssets() {
        guard canRead, let id = selectedAlbumId,
              let collection = PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [id], options: nil).firstObject
        else { assetIDs = []; return }
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        var ids: [String] = []
        PHAsset.fetchAssets(in: collection, options: options).enumerateObjects { a, _, _ in ids.append(a.localIdentifier) }
        assetIDs = ids
    }

    /// When and where a photo was taken, for the slideshow caption. Either part may be missing
    /// (screenshots, scans, or photos shared without location).
    struct Details: Equatable {
        var taken: Date?
        var place: String?
    }

    private var placeCache: [String: String] = [:]

    func details(for assetId: String) async -> Details {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetId], options: nil).firstObject else { return Details() }
        var details = Details(taken: asset.creationDate)
        if let location = asset.location {
            if let cached = placeCache[assetId] {
                details.place = cached
            } else if let name = try? await CLGeocoder().reverseGeocodeLocation(location).first?.shortPlaceName {
                placeCache[assetId] = name // failures aren't cached, so an offline moment retries next time round
                details.place = name
            }
        }
        return details
    }

    /// Whether a photo is a favorite, or nil when it can't be changed (iCloud Shared Album photos,
    /// or ones outside a Limited Access selection).
    func favoriteState(for assetId: String) -> Bool? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetId], options: nil).firstObject,
              asset.canPerform(.properties) else { return nil }
        return asset.isFavorite
    }

    /// Marks a photo as a favorite or not, in the Photos library itself (shows in Photos on every device).
    func setFavorite(_ favorite: Bool, for assetId: String) async throws {
        try await PHPhotoLibrary.shared().performChanges(Self.favoriteChange(favorite, for: assetId))
    }

    /// Photos runs change blocks on its own background queue. A closure written inside this
    /// main-actor class is main-actor isolated, and Swift 6 crashes when it runs off the main
    /// thread, so the block is made here, outside the main actor.
    nonisolated private static func favoriteChange(_ favorite: Bool, for assetId: String) -> @Sendable () -> Void {
        {
            guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetId], options: nil).firstObject else { return }
            PHAssetChangeRequest(for: asset).isFavorite = favorite
        }
    }

    /// Loads one image, downloading from iCloud if needed (shared albums live in the cloud).
    func image(for assetId: String, size: CGSize, contentMode: PHImageContentMode = .aspectFill) async -> UIImage? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetId], options: nil).firstObject else { return nil }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        options.resizeMode = .fast
        let manager = imageManager
        return await withCheckedContinuation { continuation in
            manager.requestImage(for: asset, targetSize: size, contentMode: contentMode, options: options) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }
}
