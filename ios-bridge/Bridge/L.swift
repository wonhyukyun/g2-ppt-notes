import Foundation

/// 폰(워치)의 언어 설정을 따르는 문구. 키는 한국어 원문이고, en.lproj · ja.lproj 에 번역이 있다.
/// 번역이 없는 언어는 개발 언어(영어)로 보인다.
func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }
func L(_ key: String, _ args: CVarArg...) -> String { String(format: NSLocalizedString(key, comment: ""), arguments: args) }
