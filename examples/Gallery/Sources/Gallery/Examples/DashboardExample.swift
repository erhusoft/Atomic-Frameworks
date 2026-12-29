// Copyright 2026 erhusoft
// SPDX-License-Identifier: Apache-2.0

import Foundation
#if USE_ATOMIC_UI
import AtomicUI
#else
import SwiftUI
#endif

/// A work dashboard with its own simple content: a sidebar, a grid of summary cards (`LazyVGrid`) and a card with
/// rows of tasks and their progress. Open it with `openWindow(id: "example-dashboard")`.
struct DashboardExample: View {
    @State private var page: String? = "Resumen"
    @State private var query = ""

    private let pages = [("Resumen", "house"), ("Tareas", "list.bullet"), ("Equipo", "person.2"), ("Ajustes", "gearshape")]
    private let summary: [(String, String, String, Color)] = [
        ("Abiertas", "24", "folder", .blue), ("En curso", "9", "clock", .orange),
        ("Terminadas", "132", "checkmark.circle", .green), ("Retrasadas", "3", "exclamationmark.triangle", .red),
    ]
    private let tasks = [
        ("Revisar el diseño de la barra", "En curso", 0.6),
        ("Escribir las pruebas del campo de búsqueda", "Terminada", 1.0),
        ("Preparar la demo de Archivos", "Pendiente", 0.0),
        ("Medir el reparto de columnas", "En curso", 0.3),
    ]

    private var visibleTasks: [(String, String, Double)] {
        query.isEmpty ? tasks : tasks.filter { $0.0.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $page) {
                ForEach(pages, id: \.0) { item in
                    Label(item.0, systemImage: item.1).tag(item.0)
                }
            }
        } detail: {
            VStack(alignment: .leading, spacing: 20) {
                Text(page ?? "").font(.largeTitle)
                LazyVGrid(columns: [GridItem(), GridItem(), GridItem(), GridItem()], spacing: 12) {
                    ForEach(summary, id: \.0) { item in SummaryCard(title: item.0, value: item.1, symbol: item.2, tint: item.3) }
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text("Tareas recientes").font(.system(size: 15, weight: .semibold)).padding(16)
                    ForEach(visibleTasks, id: \.0) { task in
                        Hairline()
                        TaskRow(title: task.0, status: task.1, progress: task.2)
                    }
                }
                .background(.card)
                .cornerRadius(12)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .toolbar {
            ToolbarItem(placement: .navigation) { Text("Panel de trabajo").font(.system(size: 17, weight: .semibold)) }
            ToolbarItem(placement: .primaryAction) { Button { } label: { Image(systemName: "plus") } }
        }
        .searchable(text: $query, prompt: "Buscar tareas…")
    }
}

/// One number with its caption, on a card.
private struct SummaryCard: View {
    let title: String
    let value: String
    let symbol: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .center) {
                RoundedRectangle(cornerRadius: 7).fill(tint)
                Image(systemName: symbol).foregroundColor(.white)
            }
            .frame(width: 28, height: 28)
            Text(value).font(.system(size: 28, weight: .semibold))
            Text(title).foregroundColor(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(.card)
        .cornerRadius(12)
    }
}

/// A task: its title, its state and how far along it is.
private struct TaskRow: View {
    let title: String
    let status: String
    let progress: Double

    var body: some View {
        HStack(spacing: 16) {
            Text(title).frame(maxWidth: .infinity, alignment: .leading)
            Text(status).foregroundColor(.secondary).frame(width: 90, alignment: .leading)
            ProgressView(value: progress).frame(width: 120)
        }
        .padding(16)
    }
}

/// A hairline between rows, inset from the left edge like a macOS list separator.
private struct Hairline: View {
    var body: some View {
        Color.separator
            .frame(height: 1)
            .padding(.leading, 16)
    }
}
