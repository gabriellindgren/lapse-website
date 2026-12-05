// Compose a screenshot inside an official Apple product bezel.
// Usage: swift tools/frame-screenshot.swift screenshot.png bezel.png width height output-base
import Foundation
import CoreGraphics
import ImageIO

func load(_ path: String) -> CGImage {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        fatalError("Unable to read input image")
    }
    return image
}

let args = CommandLine.arguments
precondition(args.count == 6, "Expected screenshot, bezel, width, height and output base")
let screenshot = load(args[1]), bezel = load(args[2])
let width = bezel.width, height = bezel.height
let outputWidth = Int(args[3])!, outputHeight = Int(args[4])!
precondition(outputWidth % 2 == 0 && outputHeight % 2 == 0, "AVIF dimensions must be even")
let colourSpace = CGColorSpaceCreateDeviceRGB()
let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
var pixels = [UInt8](repeating: 0, count: width * height * 4)
let analysis = CGContext(data: &pixels, width: width, height: height,
    bitsPerComponent: 8, bytesPerRow: width * 4, space: colourSpace, bitmapInfo: bitmapInfo)!
analysis.draw(bezel, in: CGRect(x: 0, y: 0, width: width, height: height))

// Find only the enclosed transparent display opening, excluding outside pixels.
var seen = [Bool](repeating: false, count: width * height)
let seed = height / 2 * width + width / 2
precondition(pixels[seed * 4 + 3] < 128, "Bezel must have a transparent display centre")
var queue = [seed]
seen[seed] = true
var cursor = 0
var left = [Int](repeating: width, count: height)
var right = [Int](repeating: -1, count: height)
while cursor < queue.count {
    let index = queue[cursor]; cursor += 1
    let x = index % width, y = index / width
    left[y] = min(left[y], x); right[y] = max(right[y], x)
    for (nx, ny) in [(x-1,y),(x+1,y),(x,y-1),(x,y+1)] {
        guard nx >= 0, nx < width, ny >= 0, ny < height else { continue }
        let next = ny * width + nx
        if !seen[next], pixels[next * 4 + 3] < 128 {
            seen[next] = true; queue.append(next)
        }
    }
}
let rows = (0..<height).filter { right[$0] >= 0 }
let minX = rows.map { left[$0] }.min()!, minY = rows.first!
let maxX = rows.map { right[$0] }.max()!, maxY = rows.last!
precondition(minX > 0 && minY > 0 && maxX < width-1 && maxY < height-1,
    "Display opening must be enclosed by the bezel")
let screenWidth = maxX-minX+1, screenHeight = maxY-minY+1
let ratioError = abs(Double(screenWidth) / Double(screenHeight) - Double(screenshot.width) / Double(screenshot.height))
precondition(ratioError < 0.01, "Screenshot aspect ratio does not match the display")

let composition = CGContext(data: nil, width: width, height: height,
    bitsPerComponent: 8, bytesPerRow: width * 4, space: colourSpace, bitmapInfo: bitmapInfo)!
let opening = CGMutablePath()
// Overlap by two pixels beneath the opaque bezel to avoid antialiased seams.
for row in max(0,minY-2)...min(height-1,maxY+2) {
    let neighbours = max(minY,row-2)...min(maxY,row+2)
    let l = max(0, neighbours.map { left[$0] }.min()! - 2)
    let r = min(width-1, neighbours.map { right[$0] }.max()! + 2)
    opening.addRect(CGRect(x: l, y: row, width: r-l+1, height: 1))
}
composition.saveGState()
composition.addPath(opening); composition.clip()
composition.interpolationQuality = .high
composition.draw(screenshot, in: CGRect(x: minX, y: minY, width: screenWidth, height: screenHeight))
composition.restoreGState()
composition.draw(bezel, in: CGRect(x: 0, y: 0, width: width, height: height))

let output = CGContext(data: nil, width: outputWidth, height: outputHeight,
    bitsPerComponent: 8, bytesPerRow: outputWidth * 4, space: colourSpace, bitmapInfo: bitmapInfo)!
output.interpolationQuality = .high
output.draw(composition.makeImage()!, in: CGRect(x: 0, y: 0, width: outputWidth, height: outputHeight))
let image = output.makeImage()!
for (extensionName, type) in [("png", "public.png"), ("avif", "public.avif")] {
    let url = URL(fileURLWithPath: args[5] + "." + extensionName)
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, type as CFString, 1, nil) else {
        fatalError("Unable to create image output")
    }
    CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
    precondition(CGImageDestinationFinalize(destination), "Image encoding failed")
}
print("Composed \(outputWidth)×\(outputHeight); display \(screenWidth)×\(screenHeight); PNG + AVIF")
