import SwiftUI
import ContactsUI
import MessageUI

/// System contact picker. Needs no Contacts permission: iOS shares only the contact the person picks,
/// and Bodh never uploads it.
struct ContactPicker: UIViewControllerRepresentable {
    let onPick: (String?) -> Void

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let vc = CNContactPickerViewController()
        vc.delegate = context.coordinator
        vc.displayedPropertyKeys = [CNContactPhoneNumbersKey]
        vc.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
        return vc
    }
    func updateUIViewController(_ vc: CNContactPickerViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, CNContactPickerDelegate {
        let onPick: (String?) -> Void
        init(onPick: @escaping (String?) -> Void) { self.onPick = onPick }
        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            onPick(contact.phoneNumbers.first?.value.stringValue)
        }
        func contactPickerDidCancel(_ picker: CNContactPickerViewController) { onPick(nil) }
    }
}

/// Opens Messages with the invite filled in; the person sends it themselves.
struct MessageComposer: UIViewControllerRepresentable {
    static var canSend: Bool { MFMessageComposeViewController.canSendText() }
    let recipient: String
    let body: String
    let onDone: () -> Void

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let vc = MFMessageComposeViewController()
        vc.recipients = [recipient]
        vc.body = body
        vc.messageComposeDelegate = context.coordinator
        return vc
    }
    func updateUIViewController(_ vc: MFMessageComposeViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onDone: onDone) }

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let onDone: () -> Void
        init(onDone: @escaping () -> Void) { self.onDone = onDone }
        func messageComposeViewController(_ c: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) { onDone() }
    }
}
