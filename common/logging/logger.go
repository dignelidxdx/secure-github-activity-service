package logging

import (
	"log/slog"
	"os"
)

// New returns the shared JSON logger used by every Lambda handler.
func New(service string) *slog.Logger {
	return slog.New(slog.NewJSONHandler(os.Stdout, &slog.HandlerOptions{
		Level: slog.LevelInfo,
	})).With("service", service)
}
