module Api
  module V1
    class BaseController < ActionController::API
      wrap_parameters false

      rescue_from ActiveRecord::RecordNotFound,
        with: :record_not_found

      rescue_from ActionController::ParameterMissing,
        with: :invalid_parameters

      private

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
