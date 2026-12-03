module Api
  module V1
    class BaseController < ActionController::API
      rate_limit to: 120,
        within: 1.minute,
        name: "ip",
        scope: "api_v1",
        by: -> { request.remote_ip },
        with: :rate_limit_exceeded

      before_action :authenticate_api_token

      rate_limit to: 60,
        within: 1.minute,
        name: "token",
        scope: "api_v1",
        by: -> { @current_api_token.id },
        with: :rate_limit_exceeded

      before_action :authorize_api_token

      wrap_parameters false

      rescue_from ActiveRecord::RecordNotFound,
        with: :record_not_found

      rescue_from ActionController::ParameterMissing,
        with: :invalid_parameters

      private

      def authenticate_api_token
        authorization = request.headers["Authorization"].to_s

        match = authorization.match(
          /\A(?i:Bearer) (hb_[0-9a-f]{64})\z/
        )

        @current_api_token = ApiToken.authenticate(match&.[](1))

        return if @current_api_token

        response.headers["WWW-Authenticate"] =
          'Bearer realm="HealthBridge"'

        render json: {
          error: "Unauthorized"
        }, status: :unauthorized
      end

      def authorize_api_token
        required_scope =
          if request.get? || request.head?
            "read"
          else
            "write"
          end

        return if @current_api_token.allows?(required_scope)

        response.headers["WWW-Authenticate"] =
          "Bearer realm=\"HealthBridge\", " \
          "error=\"insufficient_scope\", " \
          "scope=\"#{required_scope}\""

        render json: {
          error: "Forbidden",
          required_scope: required_scope
        }, status: :forbidden
      end

      def rate_limit_exceeded
        response.headers["Retry-After"] = "60"

        render json: {
          error: "Too many requests"
        }, status: :too_many_requests
      end

      def record_not_found
        render json: { error: "Ressource not found" },
        status: :not_found
      end

      def invalid_parameters
        render json: { error: "Invalid request parameters" },
        status: :bad_request
      end
    end
  end
end
