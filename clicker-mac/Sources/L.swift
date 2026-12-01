import Foundation

/// Mac의 언어 설정을 따르는 문구 (키는 한국어 원문, en/ja.lproj 에 번역)
func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }
func L(_ key: String, _ args: CVarArg...) -> String { String(format: NSLocalizedString(key, comment: ""), arguments: args) }
