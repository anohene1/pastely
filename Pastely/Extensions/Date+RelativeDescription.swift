//
//  Date+RelativeDescription.swift
//  Pastely
//

import Foundation

extension Date {
  func timeAgoString() -> String {
    let formatter = RelativeDateTimeFormatter()
    formatter.unitsStyle = .full
    return formatter.localizedString(for: self, relativeTo: Date())
  }
}
