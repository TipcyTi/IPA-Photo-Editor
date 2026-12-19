import Foundation
import Photos

enum PhotoSaveError: LocalizedError {
    case accessDenied
    case encodingFailed
    case libraryFailed

    var errorDescription: String? {
        switch self {
        case .accessDenied:
            return "未获得相册写入权限。可在系统设置中允许 MEND 添加照片。"
        case .encodingFailed:
            return "无法生成要保存的图像"
        case .libraryFailed:
            return "无法写入相册，请重试"
        }
    }
}

enum PhotoSaver {
    static func save(_ raster: RasterImage) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw PhotoSaveError.accessDenied
        }
        guard let png = ImageCodec.pngData(from: raster) else {
            throw PhotoSaveError.encodingFailed
        }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                let options = PHAssetResourceCreationOptions()
                options.uniformTypeIdentifier = "public.png"
                request.addResource(with: .photo, data: png, options: options)
            }
        } catch {
            throw PhotoSaveError.libraryFailed
        }
    }
}

