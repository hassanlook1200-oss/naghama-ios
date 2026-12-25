import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var library: LibraryStore

    var body: some View {
        NavigationStack {
            ZStack {
                NaghamaTheme.background.ignoresSafeArea()

                Form {
                    Section {
                        HStack {
                            Label("عدد المقاطع المحفوظة", systemImage: "music.note")
                            Spacer()
                            Text("\(library.savedTracks.count)")
                                .foregroundColor(NaghamaTheme.textSecondary)
                        }
                        HStack {
                            Label("الملفات المحلية", systemImage: "internaldrive")
                            Spacer()
                            Text("\(library.localTracks.count)")
                                .foregroundColor(NaghamaTheme.textSecondary)
                        }
                        HStack {
                            Label("المساحة المستخدمة", systemImage: "externaldrive")
                            Spacer()
                            Text(TimeFormatter.formatFileSize(library.storageBytes))
                                .foregroundColor(NaghamaTheme.textSecondary)
                        }
                        Button {
                            Task {
                                await library.scanSharedFolder()
                                library.refreshStorageSize()
                            }
                        } label: {
                            Label("فحص مجلد نغمة عن ملفات جديدة", systemImage: "arrow.triangle.2.circlepath")
                                .foregroundColor(NaghamaTheme.accent)
                        }
                    } header: {
                        Text("المكتبة والتخزين")
                    }

                    Section {
                        SecureField("أدخل مفتاح Audius API (اختياري)", text: $library.audiusAPIKey)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .environment(\.layoutDirection, .leftToRight)
                    } header: {
                        Text("إعدادات Audius")
                    } footer: {
                        Text("إذا توقف البث أو طلب الخادم مفتاح API، يمكنك إنشاء مفتاح مجاني من docs.audius.org ووضعه هنا.")
                    }

                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("نقل الأغاني من كمبيوتر Windows")
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(.white)
                            Text("1. وصّل الآيفون بالكمبيوتر وافتح تطبيق Apple Devices أو iTunes.\n2. اختر قسم الملفات (File Sharing) ثم تطبيق \"نغمة\".\n3. اسحب ملفات MP3 أو M4A وأفلتها، ثم اضغط \"فحص مجلد نغمة\" بالأعلى.")
                                .font(.caption)
                                .foregroundColor(NaghamaTheme.textSecondary)
                                .lineSpacing(4)
                        }
                        .padding(.vertical, 4)
                    } header: {
                        Text("نصيحة للويندوز")
                    }

                    Section {
                        HStack {
                            Label("التطبيق", systemImage: "waveform")
                            Spacer()
                            Text("نغمة — Naghama")
                                .foregroundColor(NaghamaTheme.textSecondary)
                        }
                        HStack {
                            Label("الإصدار", systemImage: "info.circle")
                            Spacer()
                            Text("1.0.0")
                                .foregroundColor(NaghamaTheme.textSecondary)
                        }
                        Text("تطبيق مشغّل موسيقى مستقل يشغّل ملفاتك الشخصية والموسيقى الحرة والمفتوحة من Audius بدون اشتراك أو إعلانات.")
                            .font(.caption)
                            .foregroundColor(NaghamaTheme.textSecondary)
                    } header: {
                        Text("عن التطبيق")
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("الإعدادات")
            .navigationBarTitleDisplayMode(.large)
            .onAppear {
                library.refreshStorageSize()
            }
        }
    }
}
