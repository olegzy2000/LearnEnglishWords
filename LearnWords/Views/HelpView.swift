import SwiftUI

struct HelpView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Как добавить виджет на экран блокировки") {
                    HelpStep(number: 1, text: "Добавьте слова на вкладке «Слова» или импортируйте файл на вкладке «Импорт».")
                    HelpStep(number: 2, text: "Зажмите палец на экране блокировки и нажмите «Настроить» → «Экран блокировки». (Либо: Настройки → Обои → Настроить.)")
                    HelpStep(number: 3, text: "Нажмите на рамку под часами — откроется список виджетов.")
                    HelpStep(number: 4, text: "Найдите в списке приложение «Слова» и выберите его.")
                    HelpStep(number: 5, text: "Выберите прямоугольный виджет: под часами появятся тематика, слово и перевод. Строчный вариант (над часами, рядом с датой) показывает «слово — перевод».")
                    HelpStep(number: 6, text: "Нажмите «Готово». Слова будут меняться автоматически по таймеру из настроек.")
                }

                Section("Как импортировать слова из Excel") {
                    Text("Файл .xlsx или .csv/.tsv. Первая строка — заголовки столбцов: Тематика, Английское слово, Перевод, Пример, Перевод примера. Обязательны только «Английское слово» и «Перевод». Если в книге несколько листов, берётся лист с названием «Words», иначе первый лист.")
                        .font(.footnote)
                    Text("На вкладке «Импорт» можно отправить себе готовый шаблон CSV, открыть его в Excel или Google Таблицах, заполнить и сохранить как .xlsx или .csv.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Если слова не меняются") {
                    Text("• iOS сама решает, когда обновлять виджет: интервалы меньше 15 минут могут срабатывать с задержкой.")
                    Text("• Откройте приложение → «Настройки» → «Обновить виджет сейчас».")
                    Text("• Проверьте, что нужные тематики включены в настройках и что в разделе «Тематики в виджете» нет пустого списка.")
                    Text("• Предупреждение про App Group в настройках означает, что приложение и виджет не видят общие данные — пересоберите приложение с правильными entitlements.")
                }

                Section("Установка без Mac") {
                    Text("Сборка идёт в GitHub Actions, установка — через Sideloadly на Windows. Полная пошаговая инструкция — в файле README.md репозитория.")
                        .font(.footnote)
                    Text("Если App Group недоступен (бесплатный Apple ID), заполните «Облачную синхронизацию» на вкладке «Настройки» — виджет будет брать слова из вашего репозитория GitHub.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Срок работы приложения на iPhone") {
                    Text("С бесплатным Apple ID приложение, установленное через Xcode, работает на устройстве 7 дней, затем его нужно переустановить (⌘R в Xcode). С платным Apple Developer Program — 1 год.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Помощь")
        }
    }
}

private struct HelpStep: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.caption.bold())
                .frame(width: 22, height: 22)
                .background(Color.accentColor.opacity(0.2))
                .clipShape(Circle())
            Text(text)
        }
        .padding(.vertical, 2)
    }
}
