module Api
  module V1
    class BaseController < ActionController::API
      before_action :authenticate_api_token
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
