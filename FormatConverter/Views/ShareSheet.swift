import SwiftUI
import UIKit

/// Presents the system share sheet, which lets the user save the converted
/// file to Files (iCloud Drive / On My iPhone), AirDrop it, etc. — all local.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
