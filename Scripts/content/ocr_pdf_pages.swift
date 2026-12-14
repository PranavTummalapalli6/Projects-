// Second, independent reading of a scanned PDF: renders pages and runs Apple's Vision text
// recognition, writing one text file per page. Used to cross-check the archive.org OCR.
//   swift ocr_pdf_pages.swift <scan.pdf> <outdir> <firstPage> <lastPage>   (1-based)
import PDFKit
import Vision
import AppKit

let a = CommandLine.arguments
let doc = PDFDocument(url: URL(fileURLWithPath: a[1]))!
let out = URL(fileURLWithPath: a[2]); try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let first = Int(a[3])!, last = min(Int(a[4])!, doc.pageCount)
for i in first...last {
    guard let page = doc.page(at: i - 1) else { continue }
    let box = page.bounds(for: .mediaBox)
    let scale: CGFloat = 2.5
    let w = Int(box.width * scale), h = Int(box.height * scale)
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    ctx.scaleBy(x: scale, y: scale); page.draw(with: .mediaBox, to: ctx)
    guard let img = ctx.makeImage() else { continue }
    let req = VNRecognizeTextRequest()
    req.recognitionLevel = .accurate; req.usesLanguageCorrection = false
    try? VNImageRequestHandler(cgImage: img).perform([req])
    // One line per observation: x, y (top, from the page top), height (all 0...1 of the page), then the text.
    // The height tells body text from the smaller footnote type.
    let rows = (req.results ?? []).compactMap { o -> String? in
        guard let t = o.topCandidates(1).first?.string else { return nil }
        let b = o.boundingBox
        return String(format: "%.4f\t%.4f\t%.4f\t", b.minX, 1 - b.maxY, b.height) + t
    }
    try? rows.joined(separator: "\n").write(to: out.appendingPathComponent(String(format: "p%03d.tsv", i)), atomically: true, encoding: .utf8)
}
print("done \(first)-\(last)")
