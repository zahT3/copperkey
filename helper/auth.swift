// copperkey-auth: asks once for Touch ID (or the login password), then prints
// the values of the named keychain items, NUL-separated.
//
// Protected keys trust only this binary. Any other reader, /usr/bin/security
// included, gets a system prompt instead of the value.
//
// usage: copperkey-auth REASON ACCOUNT KEYCHAIN|- SERVICE...
import Foundation
import LocalAuthentication
import Security

func fail(_ msg: String, _ code: Int32 = 1) -> Never {
    FileHandle.standardError.write(("copperkey-auth: " + msg + "\n").data(using: .utf8)!)
    exit(code)
}

let args = Array(CommandLine.arguments.dropFirst())
guard args.count >= 4 else { fail("usage: copperkey-auth REASON ACCOUNT KEYCHAIN|- SERVICE...", 2) }
let (reason, account, keychainPath) = (args[0], args[1], args[2])
let services = Array(args[3...])

let context = LAContext()
var policyError: NSError?
guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &policyError) else {
    fail("authentication unavailable: \(policyError?.localizedDescription ?? "unknown")")
}
let done = DispatchSemaphore(value: 0)
var approved = false
context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in
    approved = ok
    done.signal()
}
done.wait()
guard approved else { fail("not approved") }

var searchList: [SecKeychain]? = nil
if keychainPath != "-" {
    var keychain: SecKeychain?
    guard SecKeychainOpen(keychainPath, &keychain) == errSecSuccess, let kc = keychain else {
        fail("cannot open keychain \(keychainPath)")
    }
    searchList = [kc]
}

var out = Data()
for (i, service) in services.enumerated() {
    var query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: service,
        kSecAttrAccount as String: account,
        kSecReturnData as String: true,
        kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    if let list = searchList { query[kSecMatchSearchList as String] = list }
    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &result)
    guard status == errSecSuccess, let data = result as? Data else {
        fail("cannot read \(service): \(SecCopyErrorMessageString(status, nil) as String? ?? String(status))")
    }
    if i > 0 { out.append(0) }
    out.append(data)
}
FileHandle.standardOutput.write(out)
