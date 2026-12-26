//
//  LensManagerView.swift
//  DensityAnalyzer
//

import SwiftUI

struct LensManagerView: View {
    @Bindable var lensStore: LensLibraryStore
    @State private var selectedLensID: UUID?
    
    private var selectedIndex: Int? {
        guard let id = selectedLensID else { return lensStore.lenses.isEmpty ? nil : 0 }
        return lensStore.lenses.firstIndex(where: { $0.id == id })
    }
    
    var body: some View {
        HSplitView {
            VStack(spacing: 0) {
                List(selection: $selectedLensID) {
                    ForEach(lensStore.lenses) { lens in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(lens.name)
                                .font(.body.weight(.medium))
                                .lineLimit(1)
                            Text("\(lens.widestAperture.label) – \(lens.narrowestAperture.label) • \(lens.supportsHalfStops ? "1/2-Stop" : "Full-Stop")")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .tag(lens.id)
                        .padding(.vertical, 2)
                        .contextMenu {
                            Button("Duplicate") {
                                let copy = lensStore.duplicateLens(lens)
                                selectedLensID = copy.id
                            }
                            Button("Delete", role: .destructive) {
                                lensStore.deleteLens(lens.id)
                                selectedLensID = lensStore.lenses.first?.id
                            }
                            .disabled(lensStore.lenses.count <= 1)
                        }
                    }
                }
                .listStyle(.sidebar)
                
                Divider()
                
                HStack(spacing: 8) {
                    Button {
                        let added = lensStore.addLens()
                        selectedLensID = added.id
                    } label: {
                        Image(systemName: "plus")
                    }
                    .help("Add Lens")
                    
                    Button {
                        if let id = selectedLensID {
                            lensStore.deleteLens(id)
                            selectedLensID = lensStore.lenses.first?.id
                        }
                    } label: {
                        Image(systemName: "minus")
                    }
                    .disabled(lensStore.lenses.count <= 1 || selectedLensID == nil)
                    .help("Remove Selected Lens")
                    
                    Spacer()
                    
                    Button("Reset Defaults") {
                        lensStore.resetToDefaults()
                        selectedLensID = lensStore.lenses.first?.id
                    }
                    .font(.caption)
                }
                .padding(8)
                .background(Color(NSColor.controlBackgroundColor))
            }
            .frame(minWidth: 240, idealWidth: 260, maxWidth: 320)
            
            Group {
                if let idx = selectedIndex, lensStore.lenses.indices.contains(idx) {
                    Form {
                        Section("Lens Identification") {
                            TextField("Lens Name", text: $lensStore.lenses[idx].name)
                        }
                        
                        Section("Aperture Range & Detents") {
                            Picker("Widest Aperture", selection: $lensStore.lenses[idx].widestAperture) {
                                ForEach(ApertureStop.allCases) { stop in
                                    Text(stop.label).tag(stop)
                                }
                            }
                            
                            Picker("Narrowest Aperture", selection: $lensStore.lenses[idx].narrowestAperture) {
                                ForEach(ApertureStop.allCases) { stop in
                                    Text(stop.label).tag(stop)
                                }
                            }
                            
                            Toggle("Supports Half-Stop (1/2 EV) Click Detents", isOn: $lensStore.lenses[idx].supportsHalfStops)
                        }
                    }
                    .formStyle(.grouped)
                } else {
                    Text("Select a lens to configure")
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(minWidth: 440, idealWidth: 460)
        }
        .frame(width: 720, height: 360)
        .onAppear {
            if selectedLensID == nil {
                selectedLensID = lensStore.lenses.first?.id
            }
        }
    }
}
