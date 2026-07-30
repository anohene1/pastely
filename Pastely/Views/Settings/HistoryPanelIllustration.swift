//
//  HistoryPanelIllustration.swift
//  Pastely
//

import SwiftUI

struct HistoryPanelIllustration: View {
  let style: HistoryWindowStyle
  let position: HistoryWindowPosition

  private var panelAlignment: Alignment {
    switch position {
    case .top: .top
    case .bottom: .bottom
    case .left: .leading
    case .right: .trailing
    }
  }

  var body: some View {
    GeometryReader { geometry in
      let size = geometry.size
      let isVertical = position.isVertical
      let panelWidth =
        isVertical
        ? size.width * 0.34
        : size.width * 0.78
      let panelHeight =
        isVertical
        ? size.height * 0.83
        : size.height * 0.42

      ZStack(alignment: panelAlignment) {
        MacDesktopIllustration()

        panel(isVertical: isVertical)
          .frame(width: panelWidth, height: panelHeight)
          .padding(5)
      }
      .clipShape(
        RoundedRectangle(cornerRadius: 9, style: .continuous)
      )
      .overlay {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
          .stroke(.white.opacity(0.16), lineWidth: 0.75)
      }
    }
  }

  @ViewBuilder
  private func panel(isVertical: Bool) -> some View {
    let content = panelContent(isVertical: isVertical)

    if style == .floating {
      content
        .padding(3)
        .background(
          LinearGradient(
            colors: [
              .black.opacity(0.82),
              Color(
                red: 0.11,
                green: 0.16,
                blue: 0.21
              )
              .opacity(0.84),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
          ),
          in: RoundedRectangle(
            cornerRadius: 5,
            style: .continuous
          )
        )
        .overlay {
          RoundedRectangle(
            cornerRadius: 5,
            style: .continuous
          )
          .stroke(.white.opacity(0.22), lineWidth: 0.6)
        }
        .shadow(color: .black.opacity(0.38), radius: 4, y: 2)
    } else {
      content
        .padding(2)
        .background {
          RoundedRectangle(
            cornerRadius: 7,
            style: .continuous
          )
          .fill(.black.opacity(0.26))
          .blur(radius: 5)
          .padding(-5)
        }
    }
  }

  @ViewBuilder
  private func panelContent(isVertical: Bool) -> some View {
    if isVertical {
      VStack(spacing: 2) {
        panelToolbar

        ForEach(0..<2, id: \.self) { index in
          historyCard(index: index, isVertical: true)
        }
      }
    } else {
      VStack(spacing: 2) {
        panelToolbar

        HStack(spacing: 2) {
          ForEach(0..<3, id: \.self) { index in
            historyCard(index: index, isVertical: false)
          }
        }
      }
    }
  }

  private var panelToolbar: some View {
    HStack(spacing: 1.5) {
      RoundedRectangle(cornerRadius: 2, style: .continuous)
        .fill(.white.opacity(0.2))
        .overlay(alignment: .leading) {
          Image(systemName: "magnifyingglass")
            .font(.system(size: 2.6, weight: .bold))
            .foregroundStyle(.white.opacity(0.7))
            .padding(.leading, 2)
        }

      Image(systemName: "gearshape.fill")
        .font(.system(size: 3))
        .foregroundStyle(.white.opacity(0.72))
        .frame(width: 6)

      Image(systemName: "xmark")
        .font(.system(size: 3, weight: .bold))
        .foregroundStyle(.white.opacity(0.72))
        .frame(width: 5)
    }
    .frame(height: 7)
  }

  private func historyCard(
    index: Int,
    isVertical: Bool
  ) -> some View {
    let colors: [Color] = [.orange, .blue, .pink]

    return ZStack(alignment: isVertical ? .top : .leading) {
      RoundedRectangle(cornerRadius: 3, style: .continuous)
        .fill(.black.opacity(style == .floating ? 0.9 : 0.78))

      if isVertical {
        VStack(spacing: 0) {
          HStack {
            Circle()
              .fill(.white.opacity(0.9))
              .frame(width: 4, height: 4)
              .overlay {
                Circle()
                  .fill(colors[index].opacity(0.75))
                  .padding(1)
              }

            RoundedRectangle(cornerRadius: 1)
              .fill(.white.opacity(0.82))
              .frame(width: 12, height: 2)

            Spacer()
          }
          .padding(.horizontal, 2)
          .frame(height: 7)
          .background(colors[index].opacity(0.88))

          VStack(alignment: .leading, spacing: 2) {
            RoundedRectangle(cornerRadius: 1)
              .fill(.white.opacity(0.72))
              .frame(width: 22, height: 2)
            RoundedRectangle(cornerRadius: 1)
              .fill(.white.opacity(0.34))
              .frame(width: 16, height: 1.5)
          }
          .padding(3)
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      } else {
        HStack(spacing: 0) {
          Rectangle()
            .fill(colors[index].opacity(0.9))
            .frame(width: 3)

          VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 2) {
              Circle()
                .fill(colors[index])
                .frame(width: 3, height: 3)
              RoundedRectangle(cornerRadius: 1)
                .fill(.white.opacity(0.8))
                .frame(width: 10, height: 2)
            }

            RoundedRectangle(cornerRadius: 1)
              .fill(.white.opacity(0.34))
              .frame(width: 13, height: 1.5)
          }
          .padding(3)
        }
      }
    }
  }
}

private struct MacDesktopIllustration: View {
  var body: some View {
    ZStack {
      LinearGradient(
        colors: [
          Color(red: 0.12, green: 0.34, blue: 0.58),
          Color(red: 0.19, green: 0.62, blue: 0.72),
          Color(red: 0.08, green: 0.18, blue: 0.34),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      )

      Ellipse()
        .fill(.blue.opacity(0.4))
        .frame(width: 130, height: 55)
        .rotationEffect(.degrees(-25))
        .offset(x: 32, y: 18)
        .blur(radius: 5)

      VStack(spacing: 0) {
        HStack(spacing: 2) {
          Circle()
            .fill(.white.opacity(0.8))
            .frame(width: 2.5, height: 2.5)
          RoundedRectangle(cornerRadius: 1)
            .fill(.white.opacity(0.7))
            .frame(width: 13, height: 1.5)
          Spacer()
          ForEach(0..<4, id: \.self) { _ in
            Circle()
              .fill(.white.opacity(0.78))
              .frame(width: 2, height: 2)
          }
        }
        .padding(.horizontal, 4)
        .frame(height: 8)
        .background(.black.opacity(0.34))

        HStack {
          VStack(spacing: 2) {
            RoundedRectangle(cornerRadius: 2)
              .fill(.white.opacity(0.82))
              .frame(width: 9, height: 8)
            RoundedRectangle(cornerRadius: 1)
              .fill(.white.opacity(0.55))
              .frame(width: 11, height: 1.5)
          }
          Spacer()
        }
        .padding(7)

        Spacer()

        HStack(spacing: 3) {
          ForEach(
            [Color.blue, .orange, .green, .purple],
            id: \.self
          ) { color in
            RoundedRectangle(cornerRadius: 2)
              .fill(color.gradient)
              .frame(width: 8, height: 8)
          }
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 3)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.bottom, 3)
      }
    }
  }
}
