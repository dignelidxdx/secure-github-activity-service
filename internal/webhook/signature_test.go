package webhook

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"testing"
)

func signature(secret string, body []byte) string {
	mac := hmac.New(sha256.New, []byte(secret))
	_, _ = mac.Write(body)
	return "sha256=" + hex.EncodeToString(mac.Sum(nil))
}

func TestVerifySignature(t *testing.T) {
	secret := "test-secret"
	body := []byte(`{"action":"push"}`)

	tests := []struct {
		name     string
		secret   string
		body     []byte
		supplied string
		want     bool
	}{
		{name: "valid signature", secret: secret, body: body, supplied: signature(secret, body), want: true},
		{name: "modified body", secret: secret, body: []byte(`{"action":"pull"}`), supplied: signature(secret, body)},
		{name: "wrong secret", secret: "wrong", body: body, supplied: signature(secret, body)},
		{name: "missing prefix", secret: secret, body: body, supplied: hex.EncodeToString([]byte("signature"))},
		{name: "malformed hex", secret: secret, body: body, supplied: "sha256=not-hex"},
		{name: "empty secret", body: body, supplied: signature(secret, body)},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := VerifySignature(tt.secret, tt.body, tt.supplied); got != tt.want {
				t.Fatalf("VerifySignature() = %v, want %v", got, tt.want)
			}
		})
	}
}
