package main

import (
	"context"
	"net/http"

	"github.com/aws/aws-lambda-go/events"
	"github.com/aws/aws-lambda-go/lambda"
	httpresponse "github.com/example/secure-github-activity-service/common/http"
	"github.com/example/secure-github-activity-service/internal/database"
)

type repositoryMetric struct {
	Repository string `json:"repository"`
	Commits    int64  `json:"commits"`
}

func handle(ctx context.Context, _ events.APIGatewayV2HTTPRequest) (events.APIGatewayV2HTTPResponse, error) {
	db, err := database.OpenWithIAMAuth(ctx)
	if err != nil {
		return httpresponse.New(http.StatusInternalServerError, `{"error":"metrics unavailable"}`), nil
	}
	defer db.Close()

	rows, err := db.QueryContext(ctx, `SELECT repo_name, COUNT(*) FROM public.commits GROUP BY repo_name ORDER BY repo_name LIMIT 100`)
	if err != nil {
		return httpresponse.New(http.StatusInternalServerError, `{"error":"metrics unavailable"}`), nil
	}
	defer rows.Close()

	metrics := make([]repositoryMetric, 0)
	for rows.Next() {
		var metric repositoryMetric
		if err := rows.Scan(&metric.Repository, &metric.Commits); err != nil {
			return httpresponse.New(http.StatusInternalServerError, `{"error":"metrics unavailable"}`), nil
		}
		metrics = append(metrics, metric)
	}
	if err := rows.Err(); err != nil {
		return httpresponse.New(http.StatusInternalServerError, `{"error":"metrics unavailable"}`), nil
	}
	return httpresponse.JSON(http.StatusOK, map[string]any{"repositories": metrics})
}

func main() {
	lambda.Start(handle)
}
