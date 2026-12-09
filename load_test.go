package rgb_lib_test

import (
	"testing"

	rgb "github.com/UTEXO-Protocol/rgb-lib-go"
)

// Importing the package runs UniFFI's contract/checksum checks. Real calls
// additionally exercise Go -> Rust arguments and Rust -> Go return values.
// No wallet, network connection, persistent keys or CI secrets are needed.
func TestNativeLibraryLoad(t *testing.T) {
	for _, witness := range []rgb.WitnessVersion{rgb.WitnessVersionSegWitV0, rgb.WitnessVersionTaproot} {
		keys := rgb.GenerateKeys(rgb.BitcoinNetworkRegtest, witness)
		if keys.Mnemonic == "" || keys.AccountXpubVanilla == "" || keys.AccountXpubColored == "" || keys.MasterFingerprint == "" {
			t.Fatal("native library returned incomplete keys")
		}
		restored, err := rgb.RestoreKeys(rgb.BitcoinNetworkRegtest, keys.Mnemonic, witness)
		if err != nil {
			t.Fatalf("restore generated keys: %v", err)
		}
		if restored != keys {
			t.Fatal("restored keys do not match generated keys")
		}
		if _, err := rgb.RestoreKeys(rgb.BitcoinNetworkRegtest, "invalid mnemonic", witness); err == nil {
			t.Fatal("native library accepted an invalid mnemonic")
		}
	}
}
