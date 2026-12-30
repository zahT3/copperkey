class Copperkey < Formula
  desc "API keys in the macOS Keychain, handed to one command at a time"
  homepage "https://github.com/zahT3/copperkey"
  url "https://github.com/zahT3/copperkey/archive/64b50dbec3a3886c4889bb66c73efca5fbbefd72.tar.gz"
  version "0.2.0"
  sha256 "054731f3cc3ca7535c6ba49d5613eedfaff7325cff46d09522b243d4ac131782"
  license "MIT"

  depends_on :macos

  def install
    system "make", "build/copperkey-auth"
    libexec.install "build/copperkey-auth"
    # The keychain remembers the helper by path. The default path contains the version and
    # disappears on upgrade, so point protected keys at the path that stays.
    inreplace "copperkey", 'os.path.join(HERE, "..", "libexec", "copperkey-auth")',
                           "\"#{opt_libexec}/copperkey-auth\""
    bin.install "copperkey"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/copperkey --version")
    assert_match "usage: copperkey-auth", shell_output("#{opt_libexec}/copperkey-auth 2>&1", 2)
  end
end
