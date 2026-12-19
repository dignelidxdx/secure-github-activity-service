package webhook

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"strings"
)

const signaturePrefix = "sha256="

// VerifySignature checks a GitHub X-Hub-Signature-256 value against the raw body.
func VerifySignature(secret string, body []byte, supplied string) bool {
	if secret == "" || !strings.HasPrefix(supplied, signaturePrefix) {
		return false
	}

	signature, err := hex.DecodeString(strings.TrimPrefix(supplied, signaturePrefix))
	if err != nil || len(signature) != sha256.Size {
		return false
	}

	mac := hmac.New(sha256.New, []byte(secret))
	_, _ = mac.Write(body)
	return hmac.Equal(signature, mac.Sum(nil))
}
