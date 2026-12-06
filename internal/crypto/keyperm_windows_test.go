//go:build windows

package crypto

import (
	"path/filepath"
	"strings"
	"testing"

	"golang.org/x/sys/windows"
)

func TestSaveKeyFile_WindowsACL(t *testing.T) {
	dir := t.TempDir()
	keyPath := filepath.Join(dir, "secret.key")
	key, err := GenerateKey(AES256KeySize)
	if err != nil {
		t.Fatal(err)
	}
	if err := SaveKeyFile(keyPath, key); err != nil {
		t.Fatalf("SaveKeyFile: %v", err)
	}
	assertOwnerOnlyKeyACL(t, keyPath)
}

func TestSaveKeyPEM_WindowsACL(t *testing.T) {
	dir := t.TempDir()
	path := filepath.Join(dir, "priv.pem")
	if err := SaveKeyPEM(path, []byte("-----BEGIN PRIVATE KEY-----\nAA==\n-----END PRIVATE KEY-----\n"), 0o600); err != nil {
		t.Fatalf("SaveKeyPEM: %v", err)
	}
	assertOwnerOnlyKeyACL(t, path)
}

// assertOwnerOnlyKeyACL checks the file DACL is protected and grants FA only
// to the current process user. Windows may render well-known SIDs as SDDL
// aliases (e.g. local Administrator → LA), so we compare against the
// canonical SDDL Windows emits for our SID rather than the raw SID string.
func assertOwnerOnlyKeyACL(t *testing.T, path string) {
	t.Helper()

	token := windows.GetCurrentProcessToken()
	tu, err := token.GetTokenUser()
	if err != nil {
		t.Fatalf("token user: %v", err)
	}

	wantSD, err := windows.SecurityDescriptorFromString("D:P(A;;FA;;;" + tu.User.Sid.String() + ")")
	if err != nil {
		t.Fatalf("canonical SDDL: %v", err)
	}
	trustee := sddlTrustee(wantSD.String())
	if trustee == "" {
		t.Fatalf("could not parse trustee from canonical SDDL %q", wantSD.String())
	}

	sd, err := windows.GetNamedSecurityInfo(path, windows.SE_FILE_OBJECT, windows.DACL_SECURITY_INFORMATION)
	if err != nil {
		t.Fatalf("GetNamedSecurityInfo: %v", err)
	}
	sddl := sd.String()
	if !strings.Contains(sddl, "(A;;FA;;;"+trustee+")") {
		t.Fatalf("DACL missing FA for current user (%s): %s", trustee, sddl)
	}
	// WD = Everyone, BU = Builtin\Users — must not appear after lock-down.
	for _, bad := range []string{";WD)", ";BU)"} {
		if strings.Contains(sddl, bad) {
			t.Fatalf("DACL grants broad group access (%s): %s", bad, sddl)
		}
	}
	if !strings.HasPrefix(sddl, "D:P") {
		t.Fatalf("unexpected SDDL (want protected DACL): %s", sddl)
	}
}

// sddlTrustee returns the trustee token from the first allow-FA ACE in an SDDL
// string, e.g. "LA" from "D:P(A;;FA;;;LA)".
func sddlTrustee(sddl string) string {
	const marker = "(A;;FA;;;"
	i := strings.Index(sddl, marker)
	if i < 0 {
		return ""
	}
	rest := sddl[i+len(marker):]
	j := strings.IndexByte(rest, ')')
	if j < 0 {
		return ""
	}
	return rest[:j]
}
