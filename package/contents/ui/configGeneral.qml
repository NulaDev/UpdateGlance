import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page

    property alias cfg_hideWhenUpToDate: hideBox.checked
    property alias cfg_includeAur: aurBox.checked
    property alias cfg_notify: notifyBox.checked
    property alias cfg_warnRestart: restartBox.checked
    property int cfg_intervalHours

    Kirigami.FormLayout {
        QQC2.CheckBox {
            id: hideBox
            Kirigami.FormData.label: i18n("Icon:")
            text: i18n("Hide when up to date")
        }
        QQC2.CheckBox {
            id: aurBox
            Kirigami.FormData.label: i18n("Updates:")
            text: i18n("Include AUR updates")
        }
        QQC2.CheckBox {
            id: notifyBox
            text: i18n("Notify about new updates")
        }
        QQC2.CheckBox {
            id: restartBox
            text: i18n("Warn when restart is needed")
        }
        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Check every:")
            readonly property var hours: [1, 3, 6, 24]
            model: [i18n("1 hour"), i18n("3 hours"), i18n("6 hours"), i18n("Once a day")]
            currentIndex: Math.max(0, hours.indexOf(page.cfg_intervalHours))
            onActivated: index => page.cfg_intervalHours = hours[index]
        }
    }
}
