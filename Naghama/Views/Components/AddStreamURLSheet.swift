import SwiftUI

struct AddStreamURLSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: AudioPlayerService

    @State private var title: String = ""
    @State private var artist: String = ""
    @State private var urlString: String = ""
    @State private var playImmediately: Bool = true

    var body: some View {
        NavigationStack {
            ZStack {
                NaghamaTheme.background.ignoresSafeArea()

                Form {
                    Section {
                        TextField("اسم الأغنية أو الإذاعة", text: $title)
                        TextField("اسم الفنان (اختياري)", text: $artist)
                        TextField("https://example.com/song.mp3", text: $urlString)
                            .keyboardType(.URL)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .environment(\.layoutDirection, .leftToRight)
                    } header: {
                        Text("بيانات الرابط المباشر")
                    } footer: {
                        Text("يمكنك إضافة أي رابط صوت مباشر بصيغة MP3 أو M4A أو بث إذاعي M3U8.")
                    }

                    Section {
                        Toggle("تشغيل فور الإضافة", isOn: $playImmediately)
                            .tint(NaghamaTheme.accent)
                    }

                    Section {
                        Button {
                            if let track = library.addCustomStream(title: title, artist: artist, urlString: urlString) {
                                if playImmediately {
                                    player.play(track, in: [track] + library.savedTracks)
                                    player.isPlayerPresented = true
                                }
                                dismiss()
                            }
                        } label: {
                            HStack {
                                Spacer()
                                Text("إضافة إلى المكتبة")
                                    .font(.headline)
                                    .foregroundColor(.black)
                                Spacer()
                            }
                            .padding(.vertical, 6)
                        }
                        .listRowBackground(NaghamaTheme.accent)
                        .disabled(urlString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("إضافة رابط صوت")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .presentationDetents([.medium, .large])
    }
}
