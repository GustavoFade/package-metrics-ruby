# frozen_string_literal: true

FROM ruby:3.3-slim

RUN apt-get update -qq \
  && apt-get install -y --no-install-recommends build-essential git \
  && rm -rf /var/lib/apt/lists/*

ENV BUNDLE_PATH=/usr/local/bundle \
    BUNDLE_JOBS=4 \
    BUNDLE_RETRY=3 \
    LANG=C.UTF-8

WORKDIR /app

COPY Gemfile Gemfile.lock package-metrics.gemspec ./
COPY lib/package_metrics/version.rb lib/package_metrics/version.rb

RUN bundle install

COPY . .

CMD ["bundle", "exec", "rspec"]
