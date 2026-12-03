FROM golang:1.24 AS builder
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -o orders .

FROM alpine:3.22
RUN apk upgrade --no-cache
WORKDIR /app
COPY --from=builder /app/orders .
USER nobody
EXPOSE 8080
ENTRYPOINT ["./orders"]
