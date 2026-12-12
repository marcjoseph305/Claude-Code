import AuthenticationServices
import SwiftUI

struct SignInView: View {
  @EnvironmentObject private var session: SessionStore
  @State private var phone = ""

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 20) {
        Logo().frame(width: 56, height: 56)
        Text("Skywrite").font(Theme.display(48)).foregroundStyle(Theme.text)
        Text("Leave messages in the sky for your people. Anchored to real places, visible through your camera.")
          .font(.title3).foregroundStyle(Theme.muted)
      }
      .padding(.top, 72)

      Spacer()

      VStack(alignment: .leading, spacing: 14) {
        SignInWithAppleButton(.signIn) { request in
          session.prepare(request)
        } onCompletion: { result in
          Task { await session.complete(result, phone: phone) }
        }
        .signInWithAppleButtonStyle(.white)
        .frame(height: 54)
        .clipShape(RoundedRectangle(cornerRadius: 14))

        #if DEBUG
          Button {
            Task { await session.devSignIn() }
          } label: {
            Text("Dev sign-in (local testing)")
              .font(.subheadline.weight(.semibold))
              .frame(maxWidth: .infinity, minHeight: 44)
              .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.border))
          }
          .foregroundStyle(Theme.muted)
        #endif

        Text("Phone number (optional): find friends from contacts")
          .font(.footnote).foregroundStyle(Theme.muted).padding(.top, 8)
        TextField("+1 (303) 555-0123", text: $phone)
          .keyboardType(.phonePad)
          .textContentType(.telephoneNumber)
          .padding(.horizontal, 16).frame(height: 50)
          .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
          .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border))

        if let error = session.errorMessage {
          Text(error).font(.footnote).foregroundStyle(Theme.amber)
        }
        Text("Your location is never shown on your profile. Messages are visible only to the groups you share them with.")
          .font(.caption).foregroundStyle(Theme.muted)
      }
      .padding(.bottom, 24)
    }
    .padding(.horizontal, 28)
  }
}

struct Logo: View {
  var body: some View {
    Canvas { ctx, size in
      let s = size.width / 56
      var path = Path()
      path.move(to: CGPoint(x: 6 * s, y: 40 * s))
      path.addCurve(
        to: CGPoint(x: 32 * s, y: 26 * s), control1: CGPoint(x: 16 * s, y: 10 * s),
        control2: CGPoint(x: 30 * s, y: 10 * s))
      path.addCurve(
        to: CGPoint(x: 50 * s, y: 14 * s), control1: CGPoint(x: 34 * s, y: 42 * s),
        control2: CGPoint(x: 46 * s, y: 40 * s))
      ctx.stroke(path, with: .color(Theme.accent), style: StrokeStyle(lineWidth: 3.5 * s, lineCap: .round))
      ctx.fill(
        Path(ellipseIn: CGRect(x: 46 * s, y: 10 * s, width: 8 * s, height: 8 * s)),
        with: .color(Theme.amber))
    }
    .accessibilityHidden(true)
  }
}
