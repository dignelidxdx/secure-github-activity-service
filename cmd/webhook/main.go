package main

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"mime"
	"net/http"
	"os"
	"strings"
	"time"

	"github.com/aws/aws-lambda-go/events"
	"github.com/aws/aws-lambda-go/lambda"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/secretsmanager"
	httpresponse "github.com/example/secure-github-activity-service/common/http"
	"github.com/example/secure-github-activity-service/common/logging"
	"github.com/example/secure-github-activity-service/internal/database"
	"github.com/example/secure-github-activity-service/internal/webhook"
)

const maxPayloadBytes = 1 << 20

var logger = logging.New("webhook")

type pushEvent struct {
	Repository struct {
		FullName string `json:"full_name"`
	} `json:"repository"`
	HeadCommit struct {
		ID        string    `json:"id"`
		Message   string    `json:"message"`
		Timestamp time.Time `json:"timestamp"`
		Author    struct {
			Username string `json:"username"`
		} `json:"author"`
	} `json:"head_commit"`
}

func handle(ctx context.Context, request events.APIGatewayV2HTTPRequest) (events.APIGatewayV2HTTPResponse, error) {
	if len(request.Body) > maxPayloadBytes {
		return response(http.StatusRequestEntityTooLarge, "payload too large"), nil
	}
	mediaType, _, mediaTypeErr := mime.ParseMediaType(header(request.Headers, "content-type"))
	if mediaTypeErr != nil || !strings.EqualFold(mediaType, "application/json") {
		return response(http.StatusUnsupportedMediaType, "content type must be application/json"), nil
	}
	body := []byte(request.Body)
	if request.IsBase64Encoded {
		decoded, err := base64.StdEncoding.DecodeString(request.Body)
		if err != nil || len(decoded) > maxPayloadBytes {
			return response(http.StatusBadRequest, "invalid payload"), nil
		}
		body = decoded
	}

	if header(request.Headers, "x-github-event") != "push" {
		return response(http.StatusBadRequest, "unsupported event"), nil
	}
	if !strings.HasPrefix(header(request.Headers, "user-agent"), "GitHub-Hookshot/") {
		logger.Warn("webhook user agent rejected", "event", "webhook_user_agent_rejected", "request_id", request.RequestContext.RequestID)
		return response(http.StatusUnauthorized, "unrecognized webhook sender"), nil
	}
	deliveryID := header(request.Headers, "x-github-delivery")
	if deliveryID == "" || len(deliveryID) > 255 {
		return response(http.StatusBadRequest, "missing or invalid delivery id"), nil
	}

	secret, err := readWebhookSecret(ctx)
	if err != nil {
		logger.Error("webhook processing failed", "event", "webhook_processing_failed", "request_id", request.RequestContext.RequestID, "reason", "secret_read_failed")
		return response(http.StatusInternalServerError, "request could not be processed"), nil
	}
	if !webhook.VerifySignature(secret, body, header(request.Headers, "x-hub-signature-256")) {
		logger.Warn("webhook signature rejected", "event", "webhook_signature_rejected", "request_id", request.RequestContext.RequestID)
		return response(http.StatusUnauthorized, "invalid webhook signature"), nil
	}

	var event pushEvent
	if err := json.Unmarshal(body, &event); err != nil || event.Repository.FullName == "" || event.HeadCommit.ID == "" || event.HeadCommit.Timestamp.IsZero() {
		return response(http.StatusBadRequest, "invalid push payload"), nil
	}
	if len(event.Repository.FullName) > 255 || len(event.HeadCommit.ID) > 128 || len(event.HeadCommit.Message) > 65536 || len(event.HeadCommit.Author.Username) > 255 {
		return response(http.StatusBadRequest, "push payload field too large"), nil
	}

	db, err := database.OpenWithIAMAuth(ctx)
	if err != nil {
		logger.Error("webhook processing failed", "event", "webhook_processing_failed", "request_id", request.RequestContext.RequestID, "reason", "database_connection_failed")
		return response(http.StatusInternalServerError, "request could not be processed"), nil
	}
	defer db.Close()

	_, err = db.ExecContext(ctx, `
		INSERT INTO public.commits (delivery_id, repo_name, commit_id, message, author_username, committed_at)
		VALUES ($1, $2, $3, $4, $5, $6)
		ON CONFLICT (delivery_id) DO NOTHING`,
		deliveryID,
		event.Repository.FullName,
		event.HeadCommit.ID,
		event.HeadCommit.Message,
		event.HeadCommit.Author.Username,
		event.HeadCommit.Timestamp,
	)
	if err != nil {
		logger.Error("webhook processing failed", "event", "webhook_processing_failed", "request_id", request.RequestContext.RequestID, "reason", "database_insert_failed")
		return response(http.StatusInternalServerError, "request could not be processed"), nil
	}
	logger.Info("webhook accepted", "event", "webhook_accepted", "request_id", request.RequestContext.RequestID)
	return response(http.StatusAccepted, `{"status":"accepted"}`), nil
}

func readWebhookSecret(ctx context.Context) (string, error) {
	secretARN := os.Getenv("WEBHOOK_SECRET_ARN")
	if secretARN == "" {
		return "", errors.New("webhook secret is not configured")
	}
	awsConfig, err := config.LoadDefaultConfig(ctx)
	if err != nil {
		return "", err
	}
	result, err := secretsmanager.NewFromConfig(awsConfig).GetSecretValue(ctx, &secretsmanager.GetSecretValueInput{SecretId: &secretARN})
	if err != nil {
		return "", err
	}
	if result.SecretString == nil || *result.SecretString == "" {
		return "", errors.New("webhook secret is empty")
	}
	return *result.SecretString, nil
}

func header(headers map[string]string, name string) string {
	for key, value := range headers {
		if strings.EqualFold(key, name) {
			return strings.TrimSpace(value)
		}
	}
	return ""
}

func response(status int, body string) events.APIGatewayV2HTTPResponse {
	if status == http.StatusAccepted {
		return httpresponse.New(status, body)
	}
	result, _ := httpresponse.JSON(status, map[string]string{"error": body})
	return result
}

func main() {
	lambda.Start(handle)
}
