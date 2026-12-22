package main

import (
	"context"
	"net/http"

	"github.com/aws/aws-lambda-go/events"
	"github.com/aws/aws-lambda-go/lambda"
	httpresponse "github.com/example/secure-github-activity-service/common/http"
	"github.com/example/secure-github-activity-service/common/logging"
	"github.com/example/secure-github-activity-service/internal/database"
)

type repositoryMetric struct {
	Repository string `json:"repository"`
	Commits    int64  `json:"commits"`
}

var logger = logging.New("metrics")

func handle(ctx context.Context, request events.APIGatewayV2HTTPRequest) (events.APIGatewayV2HTTPResponse, error) {
	db, err := database.OpenWithIAMAuth(ctx)
	if err != nil {
		logger.Error("metrics request failed", "event", "metrics_request_failed", "request_id", request.RequestContext.RequestID, "reason", "database_connection_failed")
		return httpresponse.New(http.StatusInternalServerError, `{"error":"metrics unavailable"}`), nil
	}
	defer db.Close()

	rows, err := db.QueryContext(ctx, `SELECT repo_name, COUNT(*) FROM public.commits GROUP BY repo_name ORDER BY repo_name LIMIT 100`)
	if err != nil {
		logger.Error("metrics request failed", "event", "metrics_request_failed", "request_id", request.RequestContext.RequestID, "reason", "database_query_failed")
		return httpresponse.New(http.StatusInternalServerError, `{"error":"metrics unavailable"}`), nil
	}
	defer rows.Close()

	metrics := make([]repositoryMetric, 0)
	for rows.Next() {
		var metric repositoryMetric
		if err := rows.Scan(&metric.Repository, &metric.Commits); err != nil {
			logger.Error("metrics request failed", "event", "metrics_request_failed", "request_id", request.RequestContext.RequestID, "reason", "database_result_scan_failed")
			return httpresponse.New(http.StatusInternalServerError, `{"error":"metrics unavailable"}`), nil
		}
		metrics = append(metrics, metric)
	}
	if err := rows.Err(); err != nil {
		logger.Error("metrics request failed", "event", "metrics_request_failed", "request_id", request.RequestContext.RequestID, "reason", "database_result_read_failed")
		return httpresponse.New(http.StatusInternalServerError, `{"error":"metrics unavailable"}`), nil
	}
	logger.Info("metrics request completed", "event", "metrics_request_succeeded", "request_id", request.RequestContext.RequestID)
	return httpresponse.JSON(http.StatusOK, map[string]any{"repositories": metrics})
}

func main() {
	lambda.Start(handle)
}
