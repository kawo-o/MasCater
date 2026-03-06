import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct ContentView: View {
    @EnvironmentObject var vm: AppViewModel
    @State private var showSettingsSheet = false

    private let fixedWidth: CGFloat = 250
    private let darkGray = Color(nsColor: .darkGray)

    var body: some View {
        VStack(spacing: 8) {

            // タイトル（ウィンドウタイトルにも入る）
            Text("MasCater")
                .font(.headline)
                .padding(.top, 6)

            // W/H + 単位
            HStack(spacing: 6) {
                Text("W").frame(width: 14, alignment: .trailing)
                inputBox($vm.widthText, ph: "960").frame(width: 56)

                Text("H").frame(width: 14, alignment: .trailing)
                inputBox($vm.heightText, ph: "460").frame(width: 56)

                Picker("", selection: $vm.unit) {
                    Text("mm").tag(SizeUnit.mm)
                    Text("px").tag(SizeUnit.px)
                }
                .pickerStyle(.segmented)
                .frame(width: 78)
            }
            .padding(.horizontal, 10)

            // 最低解像度
            HStack(spacing: 8) {
                Toggle("最低解像度", isOn: $vm.minPPIEnabled)
                    .toggleStyle(.checkbox)
                inputBox($vm.minPPIText, ph: "250")
                    .frame(width: 52)
                    .disabled(!vm.minPPIEnabled)
                    .opacity(vm.minPPIEnabled ? 1 : 0.5)
                Text("dpi").foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 10)

            // 探る階層（ドロップダウン）
            HStack(spacing: 8) {
                Text("サブフォルダ").frame(width: 72, alignment: .leading)
                Picker("", selection: $vm.folderDepth) {
                    ForEach(FolderDepthOption.allCases) { opt in
                        Text(opt.rawValue).tag(opt)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)

            // 分割・保存
            HStack(spacing: 10) {
                Toggle("フォルダ分け", isOn: $vm.splitByFolder)
                    .toggleStyle(.checkbox)
                Spacer()
                Toggle("保存する", isOn: $vm.saveAI)
                    .toggleStyle(.checkbox)
            }
            .padding(.horizontal, 10)

            // ドロップ枠 + ログ + ギア/コピー
            VStack(spacing: 6) {
                Text("画像/フォルダをここにドロップ")
                    .font(.subheadline)
                    .foregroundColor(darkGray)

                ScrollView {
                    Text(vm.logger.text.isEmpty ? "待機中…" : vm.logger.text)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(darkGray.opacity(0.9))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(4)
                }
                .frame(height: 130)

                HStack {
                    Spacer()
                    Button { openSettings() } label: { Image(systemName: "gearshape") }
                        .sheet(isPresented: $showSettingsSheet) {
                            SettingsView()
                                .fixedSize(horizontal: true, vertical: false)
                        }

                    Button("コピー") {
                        let pb = NSPasteboard.general
                        pb.clearContents()
                        pb.setString(vm.logger.text, forType: .string)
                    }
                    .font(.caption)
                    .disabled(vm.logger.text.isEmpty)
                }
            }
            .padding(10)
            .background(Color(nsColor: .textBackgroundColor))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(vm.isDropTargeted ? Color.accentColor : darkGray.opacity(0.85),
                            style: StrokeStyle(lineWidth: 1.6, dash: [5, 4]))
            )
            .onDrop(of: [UTType.fileURL], isTargeted: $vm.isDropTargeted) { providers in
                handleDrop(providers: providers)
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)

        }
        .frame(width: fixedWidth)               // 幅固定、縦は成り行き
        .background(WindowWidthFixer(width: fixedWidth))
        .background(WindowTitleSetter(title: "MasCater \(Bundle.main.versionString)"))
        .alert("実行できません", isPresented: $vm.showCanvasBlockAlert) {
            Button("閉じる", role: .cancel) {}
        } message: {
            Text(vm.canvasBlockMessage)
        }
        .sheet(item: $vm.confirmSummary) { s in
            ConfirmSheetView(summary: s) {
                vm.runConfirmed(s)
            } onCancel: {
                vm.cancelConfirmed()
            }
        }
    }

    private func inputBox(_ text: Binding<String>, ph: String) -> some View {
        NoRingTextField(text: text, placeholder: ph)
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .textBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.quaternary, lineWidth: 1))
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var urls: [URL] = []
        let group = DispatchGroup()

        for p in providers {
            group.enter()
            _ = p.loadObject(ofClass: URL.self) { url, _ in
                defer { group.leave() }
                guard let url else { return }
                DispatchQueue.main.async { urls.append(url) }
            }
        }

        group.notify(queue: .main) {
            vm.handleDropped(urls: urls)
        }
        return true
    }

    @MainActor
    private func openSettings() {
        let ok = NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
        if !ok { showSettingsSheet = true }
    }
}
