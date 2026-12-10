#!/bin/bash

# The Dockerfile's docs:generate step needs this Postgres. Keep it on Docker's default
# bridge network: the pipeline's buildx builder reaches it there by IP, and the pipeline
# sets up no other network.
docker run --rm --name=$PROJECT_NAME-postgres -e POSTGRES_PASSWORD=password -d postgres
sleep 5

PG_IP=$(docker inspect --format='{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $PROJECT_NAME-postgres)

docker buildx build $DOCKER_ARGS \
    --secret id=sidekiq_creds,env=SIDEKIQ_CREDS \
    --build-arg TEST_DB_PASSWORD=password \
    --build-arg TEST_DB_USER=postgres \
    --build-arg TEST_DB_HOST=$PG_IP \
    --build-arg RUBY_VERSION=$(cat .ruby-version) \
    .
rc=$?

docker stop $PROJECT_NAME-postgres

if [ $rc -ne 0 ]; then
  echo -e "Docker build failed"
  exit $rc
fi

