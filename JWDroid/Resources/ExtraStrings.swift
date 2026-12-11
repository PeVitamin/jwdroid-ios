import Foundation

/// Strings that the iOS port adds on top of the generated Android table.
/// Kept apart so tools/gen_localization.ps1 can rewrite StringsTable.swift safely.
enum ExtraStrings {
    static let all: [String: [String: String]] = [
        "menu_support_author": [
            "en": "Support the author",
            "ru": "Поддержать автора",
            "kk": "Авторды қолдау"
        ],
        "support_author_note": [
            "en": "Kaspi: +7 708 245 7206. Tap to copy the number.",
            "ru": "Kaspi: +7 708 245 7206. Нажмите, чтобы скопировать номер.",
            "kk": "Kaspi: +7 708 245 7206. Нөмірді көшіру үшін басыңыз."
        ],
        "support_copied": [
            "en": "Number copied",
            "ru": "Номер скопирован",
            "kk": "Нөмір көшірілді"
        ],
        "menu_site": [
            "en": "Website and bug reports",
            "ru": "Сайт и сообщения об ошибках",
            "kk": "Сайт және қателер туралы хабарлау"
        ],
        "menu_check_updates": [
            "en": "Check for updates",
            "ru": "Проверить обновления",
            "kk": "Жаңартуларды тексеру"
        ],
        "update_available_title": [
            "en": "Update available",
            "ru": "Доступно обновление",
            "kk": "Жаңарту қолжетімді"
        ],
        "update_download": [
            "en": "How to update",
            "ru": "Как обновить",
            "kk": "Қалай жаңарту керек"
        ],
        "update_version_fmt": [
            "en": "Version %@ is available. Installed: %@.",
            "ru": "Доступна версия %@. Установленная версия: %@.",
            "kk": "%@ нұсқасы қолжетімді. Орнатылған нұсқа: %@."
        ],
        "update_current": [
            "en": "You have the latest version.",
            "ru": "У вас последняя версия.",
            "kk": "Сізде соңғы нұсқа орнатылған."
        ],
        "update_check_failed": [
            "en": "Cannot check for updates. Check your internet connection.",
            "ru": "Не удалось проверить обновления. Проверьте интернет.",
            "kk": "Жаңартуларды тексеру мүмкін болмады. Интернетті тексеріңіз."
        ],
        "btn_later": [
            "en": "Later",
            "ru": "Позже",
            "kk": "Кейінірек"
        ]
    ]
}
