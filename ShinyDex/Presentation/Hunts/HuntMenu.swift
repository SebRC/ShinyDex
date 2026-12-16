import UIKit

@objc protocol HuntKeyboardActions {
    func addEncounterCommand()
    func removeEncounterCommand()
}

enum HuntMenu {
    static let identifier = UIMenu.Identifier("SRC.ShinyDex.hunt")

    static func make() -> UIMenu {
        return UIMenu(title: "Hunt", identifier: identifier, children: [
            UIKeyCommand(title: "Add Encounter", action: #selector(HuntKeyboardActions.addEncounterCommand), input: "=", modifierFlags: .command),
            UIKeyCommand(title: "Remove Encounter", action: #selector(HuntKeyboardActions.removeEncounterCommand), input: "-", modifierFlags: .command)
        ])
    }

    static func makeQuickAddCommand() -> UIKeyCommand {
        let command = UIKeyCommand(input: " ", modifierFlags: [], action: #selector(HuntKeyboardActions.addEncounterCommand))
        command.wantsPriorityOverSystemBehavior = true
        return command
    }
}
