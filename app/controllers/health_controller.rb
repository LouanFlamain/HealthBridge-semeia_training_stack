class HealthController < ActionController::API
  before_action :disable_cache

  def live
    render json: { status: "alive" }, status: :ok
  end

  def ready
    checks = {
      postgresql: check_dependency(:postgresql) do
        ActiveRecord::Base.connection_pool.with_connection do |connection|
          connection.select_value("SELECT 1") == 1
        end
      end,

      redis: check_dependency(:redis) do
        Sidekiq.redis do |connection|
          connection.call("PING") == "PONG"
        end
      end
    }

    ready = checks.values.all? { |status| status == "up" }

    render json: {
      status: ready ? "ready" : "not_ready",
      checks: checks
    }, status: ready ? :ok : :service_unavailable
  end

  private

  def check_dependency(name)
    yield ? "up" : "down"
  rescue StandardError => error
    Rails.logger.warn(
      "Healthcheck failed: dependency=#{name} error=#{error.class}"
    )

    "down"
  end

  def disable_cache
    response.headers["Cache-Control"] = "no-store"
  end
end
