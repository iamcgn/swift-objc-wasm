// swift-objc-wasm — Copyright 2026 Corey Earwood and the swift-objc-wasm contributors
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
import libxml2

func check(_ condition: Bool, _ what: String) {
    if !condition { fatalError("LibXML2HTML: \(what)") }
}

func xml(_ s: String) -> [xmlChar] { Array(s.utf8) + [0] }

// An unclosed tag and no <html>: the HTML parser recovers, as on iOS.
let page = "<title>Gallery</title><ul><li class=\"tag\">cats<li class=\"tag\">dogs<li>other</ul>"
let bytes = Array(page.utf8)
let options = Int32(HTML_PARSE_RECOVER.rawValue | HTML_PARSE_NOERROR.rawValue
    | HTML_PARSE_NOWARNING.rawValue | HTML_PARSE_NONET.rawValue)
let doc = bytes.withUnsafeBufferPointer { buffer in
    buffer.baseAddress!.withMemoryRebound(to: CChar.self, capacity: buffer.count) {
        htmlReadMemory($0, Int32(buffer.count), "page.html", "UTF-8", options)
    }
}
check(doc != nil, "htmlReadMemory returned nil")

let root = xmlDocGetRootElement(doc)
let rootName = root.map { String(cString: $0.pointee.name) }
check(rootName == "html", "the root is <\(rootName ?? "nil")>, not <html>")

let context = xmlXPathNewContext(doc)
let result = xmlXPathEvalExpression(xml("//li[@class='tag']"), context)
check(result != nil, "XPath returned nil")
let nodes = result!.pointee.nodesetval
check(nodes != nil && nodes!.pointee.nodeNr == 2, "XPath found \(nodes?.pointee.nodeNr ?? -1) nodes, not 2")
var texts: [String] = []
for i in 0..<Int(nodes!.pointee.nodeNr) {
    let content = xmlNodeGetContent(nodes!.pointee.nodeTab[i])
    texts.append(String(cString: content!))
}
check(texts == ["cats", "dogs"], "XPath text was \(texts)")

let buffer = xmlBufferCreate()
check(htmlNodeDump(buffer, doc, nodes!.pointee.nodeTab[0]) > 0, "htmlNodeDump wrote nothing")
let dumped = String(cString: xmlBufferContent(buffer))
check(dumped.hasPrefix("<li class=\"tag\">cats"), "htmlNodeDump gave \(dumped)")

xmlBufferFree(buffer)
xmlXPathFreeObject(result)
xmlXPathFreeContext(context)
xmlFreeDoc(doc)
print("LibXML2HTML: <\(rootName!)>, \(texts.joined(separator: ", ")), \(dumped)")
