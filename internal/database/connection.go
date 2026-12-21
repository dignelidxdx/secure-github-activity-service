package database

import (
	"context"
	"database/sql"
	"errors"
	"fmt"
	"net"
	"net/url"
	"os"
	"time"

	"github.com/aws/aws-sdk-go-v2/config"
	rdsauth "github.com/aws/aws-sdk-go-v2/feature/rds/auth"
	_ "github.com/lib/pq"
)

// OpenWithIAMAuth opens a short-lived connection using a generated RDS IAM token.
func OpenWithIAMAuth(ctx context.Context) (*sql.DB, error) {
	settings, err := connectionSettings()
	if err != nil {
		return nil, err
	}
	awsConfig, err := config.LoadDefaultConfig(ctx)
	if err != nil {
		return nil, fmt.Errorf("load AWS configuration: %w", err)
	}
	endpoint := net.JoinHostPort(settings.host, settings.port)
	token, err := rdsauth.BuildAuthToken(ctx, endpoint, awsConfig.Region, settings.username, awsConfig.Credentials)
	if err != nil {
		return nil, fmt.Errorf("create database authentication token: %w", err)
	}
	return open(ctx, settings, token)
}

// OpenWithPassword opens an administrative connection for the one-time DB bootstrap function.
func OpenWithPassword(ctx context.Context, username, password string) (*sql.DB, error) {
	settings, err := connectionSettings()
	if err != nil {
		return nil, err
	}
	if username == "" || password == "" {
		return nil, errors.New("database credentials are incomplete")
	}
	settings.username = username
	return open(ctx, settings, password)
}

type settings struct {
	host     string
	port     string
	database string
	username string
}

func connectionSettings() (settings, error) {
	result := settings{
		host:     os.Getenv("DATABASE_HOST"),
		port:     os.Getenv("DATABASE_PORT"),
		database: os.Getenv("DATABASE_NAME"),
		username: os.Getenv("DATABASE_USER"),
	}
	if result.host == "" || result.port == "" || result.database == "" || result.username == "" {
		return settings{}, errors.New("database connection settings are incomplete")
	}
	return result, nil
}

func open(ctx context.Context, settings settings, password string) (*sql.DB, error) {
	uri := &url.URL{
		Scheme: "postgres",
		User:   url.UserPassword(settings.username, password),
		Host:   net.JoinHostPort(settings.host, settings.port),
		Path:   "/" + settings.database,
	}
	query := uri.Query()
	query.Set("sslmode", "verify-full")
	query.Set("connect_timeout", "5")
	uri.RawQuery = query.Encode()

	db, err := sql.Open("postgres", uri.String())
	if err != nil {
		return nil, fmt.Errorf("open database pool: %w", err)
	}
	db.SetMaxOpenConns(1)
	db.SetMaxIdleConns(0)
	db.SetConnMaxLifetime(10 * time.Minute)

	pingContext, cancel := context.WithTimeout(ctx, 8*time.Second)
	defer cancel()
	if err := db.PingContext(pingContext); err != nil {
		db.Close()
		return nil, fmt.Errorf("connect to database: %w", err)
	}
	return db, nil
}
