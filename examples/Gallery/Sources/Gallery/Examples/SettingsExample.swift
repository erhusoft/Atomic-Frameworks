// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// The pages of the settings window, with the icon each one shows in the sidebar.
enum SettingsPage: CaseIterable, Hashable {
    case general, appearance, notifications, security, network, accounts, storage, accessibility

    var title: String {
        switch self {
        case .general: "General"
        case .appearance: "Apariencia"
        case .notifications: "Notificaciones"
        case .security: "Seguridad y privacidad"
        case .network: "Red"
        case .accounts: "Cuentas"
        case .storage: "Almacenamiento"
        case .accessibility: "Accesibilidad"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "circle.lefthalf.filled"
        case .notifications: "bell"
        case .security: "lock"
        case .network: "wifi"
        case .accounts: "person.2"
        case .storage: "internaldrive"
        case .accessibility: "accessibility"
        }
    }
}

/// A settings window in the macOS style: a sidebar of pages, and the selected page as a form of grouped sections, with
/// back and forward buttons and a search field in the toolbar. It uses `NavigationSplitView`, `Form`, `Section`,
/// `LabeledContent` and `.searchable`; open it with `openWindow(id: "example-settings")`.
struct SettingsExample: View {
    @State private var page: SettingsPage? = .general
    @State private var query = ""

    var body: some View {
        // The toolbar is written on the split view itself, so it is one strip across the whole window and the sidebar
        // starts under it (the toolbar of a column covers only that column).
        NavigationSplitView {
            List(selection: $page) {
                ForEach(SettingsPage.allCases, id: \.self) { item in
                    Label(item.title, systemImage: item.symbol).frame(minHeight: 40).tag(item)
                }
            }
            .navigationSplitViewColumnWidth(220)
        } detail: {
            ScrollView {
                SettingsPageView(page: page ?? .general)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                ControlGroup {
                    Button { } label: { Image(systemName: "chevron.left") }
                    Button { } label: { Image(systemName: "chevron.right") }
                }
            }
            ToolbarItem(placement: .navigation) { Image(systemName: "gearshape").frame(width: 18, height: 18) }
            ToolbarItem(placement: .primaryAction) {
                ControlGroup {
                    Button { } label: { Image(systemName: "sidebar.left") }
                    Button { } label: { Image(systemName: "square.grid.2x2") }
                }
            }
        }
        .searchable(text: $query, prompt: "Buscar en ajustes…")
    }
}

private struct SettingsPageView: View {
    let page: SettingsPage

    var body: some View {
        if page == .general {
            GeneralSettings()
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text(page.title).font(.largeTitle)
                Text("Esta página todavía no tiene contenido en el ejemplo.").foregroundColor(.secondary)
            }
            .padding(24)
        }
    }
}

private struct GeneralSettings: View {
    @State private var opensAtLogin = false
    @State private var checksForUpdates = true
    @State private var frequency = "Semanalmente"
    @State private var showsMainWindow = false
    @State private var theme = "Claro"
    @State private var accent = "Gris"
    @State private var textSize = "Por omisión"
    @State private var language = "Español"
    @State private var region = "España (ES)"
    @State private var volume = 0.7

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("General").font(.system(size: 34, weight: .semibold)).padding(.horizontal, 20)
            Text("Configura el comportamiento general de la aplicación y otras preferencias básicas.")
                .font(.system(size: 15))
                .foregroundColor(.secondary)
                .padding(.horizontal, 20)
                .padding(.bottom, 4)
            Form {
                Section("Inicio y comportamiento") {
                    Toggle("Abrir la aplicación al iniciar sesión", isOn: $opensAtLogin).toggleStyle(.switch)
                    Toggle("Comprobar actualizaciones automáticamente", isOn: $checksForUpdates).toggleStyle(.switch)
                    LabeledContent("Frecuencia de comprobación de actualizaciones") {
                        Picker("", selection: $frequency) {
                            Text("Diariamente").tag("Diariamente")
                            Text("Semanalmente").tag("Semanalmente")
                            Text("Mensualmente").tag("Mensualmente")
                        }
                    }
                    Toggle("Mostrar ventana principal al iniciar", isOn: $showsMainWindow).toggleStyle(.switch)
                }
                Section("Apariencia") {
                    LabeledContent("Tema") {
                        Picker("", selection: $theme) {
                            Text("Claro").tag("Claro")
                            Text("Oscuro").tag("Oscuro")
                            Text("Automático").tag("Automático")
                        }
                        .pickerStyle(.segmented)
                    }
                    LabeledContent("Color de acento") {
                        Picker("", selection: $accent) {
                            Text("Gris").tag("Gris")
                            Text("Azul").tag("Azul")
                            Text("Verde").tag("Verde")
                        }
                    }
                    LabeledContent("Tamaño del texto en la interfaz") {
                        Picker("", selection: $textSize) {
                            Text("Pequeño").tag("Pequeño")
                            Text("Por omisión").tag("Por omisión")
                            Text("Grande").tag("Grande")
                        }
                    }
                }
                Section("Idioma y región") {
                    LabeledContent("Idioma de la aplicación") {
                        Picker("", selection: $language) {
                            Text("Español").tag("Español")
                            Text("English").tag("English")
                        }
                    }
                    LabeledContent("Formato de región") {
                        Picker("", selection: $region) {
                            Text("España (ES)").tag("España (ES)")
                            Text("México (MX)").tag("México (MX)")
                        }
                    }
                }
                Section("Sonido") {
                    LabeledContent("Volumen de efectos de la aplicación") {
                        Slider(value: $volume, in: 0...1) {
                            Text("Volumen")
                        } minimumValueLabel: {
                            Image(systemName: "speaker")
                        } maximumValueLabel: {
                            Image(systemName: "speaker.wave.3")
                        }
                        .frame(width: 300)
                    }
                }
                Section("Misceláneo") {
                    LabeledContent("Restablecer ajustes") { Button("Restablecer…") { } }
                }
            }
            .formStyle(.grouped)
        }
        .padding(.horizontal, 4)
        .padding(.top, 8)
    }
}

