// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Personal build: the keyboard changes that replace Karabiner-Elements, at
/// the top of Shortcuts. One row per key, as Karabiner's simple
/// modifications: the key on the left works as the one on the right.
struct KeyRemapSettingsSection: View {
    private typealias Rule = KeyRemapSupport.Rule

    @ObservedObject private var l10n = L10n.shared
    @AppStorage(KeyRemapSupport.rulesKey) private var storedRules = ""
    @AppStorage(KeyRemapSupport.optionFineStepsKey) private var fineSteps = true
    @ObservedObject private var normalMode = InputDefaultsMode.shared
    @State private var karabinerRunning = false
    private var text: KeyRemapStrings { .localized(l10n.language) }

    private var rules: [Rule] { KeyRemapSupport.decode(storedRules) }

    var body: some View {
        let normal = InputDefaultsStrings.localized(l10n.language)
        Section {
            Toggle(isOn: Binding(get: { normalMode.isOn }, set: normalMode.set)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(normal.title)
                    Text(normal.caption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        Section {
            if rules.isEmpty {
                Text(text.empty)
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(rules.enumerated()), id: \.offset) { index, rule in
                ruleRow(index, rule)
            }
            Button {
                addRule()
            } label: {
                Label(text.add, systemImage: "plus")
            }
            .buttonStyle(.borderless)
            .disabled(unusedKeys(besides: nil).isEmpty)

            Toggle(isOn: $fineSteps) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(text.fineSteps)
                    Text(text.fineStepsCaption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if karabinerRunning {
                Label(text.karabinerRunning, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        } header: {
            Text(text.title)
        } footer: {
            Text(text.caption)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .onChange(of: storedRules) { _, _ in KeyRemapService.shared.syncWithPreferences() }
        .onChange(of: fineSteps) { _, _ in KeyRemapService.shared.syncWithPreferences() }
        .onAppear {
            karabinerRunning = KeyRemapService.karabinerIsRunning
            // Modifier Keys may have changed since; the tables are read again.
            KeyRemapService.shared.syncWithPreferences()
        }
    }

    private func ruleRow(_ index: Int, _ rule: Rule) -> some View {
        HStack(spacing: 8) {
            // The first menu takes the same width on every row, so the rows read as columns.
            keyMenu(selection: binding(index, \.from), keys: unusedKeys(besides: index))
                .frame(width: 210, alignment: .leading)
            Text(text.changesTo)
                .foregroundStyle(.secondary)
                .fixedSize()
            keyMenu(selection: binding(index, \.to), keys: KeyRemapSupport.keys)
            Spacer(minLength: 0)
            Button {
                removeRule(index)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help(text.remove)
            .accessibilityLabel(text.remove)
        }
    }

    private func keyMenu(selection: Binding<UInt64>, keys: [UInt64]) -> some View {
        Picker("", selection: selection) {
            ForEach(keys, id: \.self) { key in
                Text(text.name(key)).tag(key)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .fixedSize()
    }

    /// Each key has one rule: a row's menu lists the keys no other row changes.
    private func unusedKeys(besides index: Int?) -> [UInt64] {
        let taken = Set(rules.enumerated().filter { $0.offset != index }.map(\.element.from))
        return KeyRemapSupport.keys.filter { !taken.contains($0) }
    }

    private func binding(_ index: Int, _ part: WritableKeyPath<Rule, UInt64>) -> Binding<UInt64> {
        Binding(
            get: { rules.indices.contains(index) ? rules[index][keyPath: part] : 0 },
            set: { value in
                var updated = rules
                guard updated.indices.contains(index) else { return }
                updated[index][keyPath: part] = value
                storedRules = KeyRemapSupport.encode(updated)
            })
    }

    private func addRule() {
        guard let from = unusedKeys(besides: nil).first else { return }
        storedRules = KeyRemapSupport.encode(rules + [Rule(from: from, to: from)])
    }

    private func removeRule(_ index: Int) {
        var updated = rules
        guard updated.indices.contains(index) else { return }
        updated.remove(at: index)
        storedRules = KeyRemapSupport.encode(updated)
    }
}
