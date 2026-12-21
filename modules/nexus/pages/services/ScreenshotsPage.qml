import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Models
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.components.filedialog
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property string defaultFileName: "Screenshot_yyyy-MM-dd_HH-mm-ss"

    readonly property list<MenuItem> saveItems: [
        MenuItem {
            text: Tr.trCtx("Ask where", "screenshot save button")
            icon: "drive_file_move"
        },
        MenuItem {
            text: Tr.trCtx("Into the folder", "screenshot save button")
            icon: "folder"
        }
    ]
    readonly property list<string> saveValues: ["ask", "folder"]

    // The name being typed, for the example under it
    property string fileNameDraft: GlobalConfig.services.screenshots.fileName

    title: Tr.tr("Screenshots")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            Layout.bottomMargin: Tokens.spacing.medium
            text: Tr.tr("What Save does after a screenshot is taken or annotated. In the file name, yyyy, yy, MM, dd, HH, mm and ss become the date and time.")
            color: Colours.palette.outline
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        SelectRow {
            first: true
            label: Tr.tr("Save button")
            subtext: GlobalConfig.services.screenshots.save === "folder" ? Tr.tr("Saves into the folder under its name, without asking") : Tr.tr("Asks where, starting in the folder with the name filled in")
            menuItems: root.saveItems
            active: root.saveItems[Math.max(0, root.saveValues.indexOf(GlobalConfig.services.screenshots.save))]
            onSelected: item => GlobalConfig.services.screenshots.save = root.saveValues[root.saveItems.indexOf(item)]
        }

        ToggleRow {
            text: Tr.tr("Copy on save")
            subtext: Tr.tr("Save puts the image on the clipboard too")
            checked: GlobalConfig.services.screenshots.copyOnSave
            onToggled: GlobalConfig.services.screenshots.copyOnSave = checked
        }

        RowButton {
            icon: "folder_open"
            text: Tr.tr("Folder")
            subtext: Paths.shortenHome(LibConfig.screenshotsDir)
            onClicked: folderDialog.open()

            FileDialog {
                id: folderDialog

                title: Tr.tr("Select the screenshots folder")
                // From the one above, so the current folder is there to pick
                initialDir: LibConfig.screenshotsDir.split("/").slice(0, -1)
                filters: FileSystemModel.Dirs
                onAccepted: path => LibConfig.screenshotsDir = path
            }
        }

        TextFieldRow {
            last: true
            label: Tr.tr("File name")
            subtext: Screenshots.format(root.fileNameDraft || root.defaultFileName, Time.date)
            value: GlobalConfig.services.screenshots.fileName
            fieldWidth: Tokens.sizes.nexus.textFieldWidth * 1.4
            onValueEdited: value => root.fileNameDraft = value
            onEditingFinished: value => {
                GlobalConfig.services.screenshots.fileName = value.trim() || root.defaultFileName;
                root.fileNameDraft = GlobalConfig.services.screenshots.fileName;
            }
        }
    }
}
