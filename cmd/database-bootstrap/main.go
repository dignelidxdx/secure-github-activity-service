package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"strings"

	"github.com/aws/aws-lambda-go/lambda"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/secretsmanager"
	"github.com/example/secure-github-activity-service/common/logging"
	"github.com/example/secure-github-activity-service/internal/database"
)

var logger = logging.New("database-bootstrap")

var applicationRoles = map[string][]string{
	"activity_webhook": {"INSERT"},
	"activity_metrics": {"SELECT"},
}

type masterCredentials struct {
	Username string `json:"username"`
	Password string `json:"password"`
}

func handle(ctx context.Context) (map[string]string, error) {
	secretARN := os.Getenv("MASTER_SECRET_ARN")
	if secretARN == "" {
		return nil, errors.New("master secret is not configured")
	}

	awsConfig, err := config.LoadDefaultConfig(ctx)
	if err != nil {
		return nil, fmt.Errorf("load AWS config: %w", err)
	}
	secret, err := secretsmanager.NewFromConfig(awsConfig).GetSecretValue(ctx, &secretsmanager.GetSecretValueInput{SecretId: &secretARN})
	if err != nil || secret.SecretString == nil {
		return nil, errors.New("could not load managed database credentials")
	}

	var credentials masterCredentials
	if err := json.Unmarshal([]byte(*secret.SecretString), &credentials); err != nil || credentials.Username == "" || credentials.Password == "" {
		return nil, errors.New("managed database credentials are invalid")
	}

	db, err := database.OpenWithPassword(ctx, credentials.Username, credentials.Password)
	if err != nil {
		return nil, fmt.Errorf("connect to database: %w", err)
	}
	defer db.Close()

	databaseName := os.Getenv("DATABASE_NAME")
	if _, err := db.ExecContext(ctx, `CREATE TABLE IF NOT EXISTS public.commits (
		delivery_id text PRIMARY KEY,
		repo_name text NOT NULL,
		commit_id text NOT NULL,
		message text NOT NULL,
		author_username text NOT NULL DEFAULT '',
		committed_at timestamptz NOT NULL,
		received_at timestamptz NOT NULL DEFAULT now()
	)`); err != nil {
		return nil, fmt.Errorf("create commits table: %w", err)
	}
	for role, privileges := range applicationRoles {
		quotedRole := quoteIdentifier(role)
		var roleExists bool
		if err := db.QueryRowContext(ctx, `SELECT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = $1)`, role).Scan(&roleExists); err != nil {
			return nil, fmt.Errorf("check application role: %w", err)
		}
		if !roleExists {
			if _, err := db.ExecContext(ctx, `CREATE ROLE `+quotedRole+` WITH LOGIN`); err != nil {
				return nil, fmt.Errorf("create application role: %w", err)
			}
		}
		if _, err := db.ExecContext(ctx, `GRANT rds_iam TO `+quotedRole); err != nil {
			return nil, fmt.Errorf("enable IAM authentication for application role: %w", err)
		}
		if _, err := db.ExecContext(ctx, `GRANT CONNECT ON DATABASE `+quoteIdentifier(databaseName)+` TO `+quotedRole); err != nil {
			return nil, fmt.Errorf("grant database access: %w", err)
		}
		if _, err := db.ExecContext(ctx, `GRANT USAGE ON SCHEMA public TO `+quotedRole); err != nil {
			return nil, fmt.Errorf("grant schema access: %w", err)
		}
		if _, err := db.ExecContext(ctx, `GRANT `+strings.Join(privileges, ", ")+` ON public.commits TO `+quotedRole); err != nil {
			return nil, fmt.Errorf("grant application table access: %w", err)
		}
	}
	logger.Info("database bootstrap completed", "event", "database_bootstrap_succeeded")
	return map[string]string{"status": "separate webhook and metrics database roles are ready"}, nil
}

func quoteIdentifier(value string) string {
	return `"` + strings.ReplaceAll(value, `"`, `""`) + `"`
}

func main() {
	lambda.Start(handle)
}
