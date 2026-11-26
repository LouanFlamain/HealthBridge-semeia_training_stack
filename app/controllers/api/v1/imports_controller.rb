module Api
  module V1
    class ImportsController < BaseController
      def index
        imports = FileImport.includes(:healthcare_facility).order(created_at: :desc, id: :desc)

        if params.key?(:status)
          unless FileImport.statuses.key?(params[:status])
            return render json: { error: "Invalid status" }, status: :bad_request
          end

          imports = imports.where(status: params[:status])
        end

        if params.key?(:facility_id)
          facility_id = params[:facility_id]

          unless facility_id.is_a?(String) &&
            facility_id.match?(/\A[1-9][0-9]*\z/)
            return render json: { error: "Invalid facility id" }, status: :bad_request
          end

          imports = imports.where(
            healthcare_facility_id: facility_id
          )
        end

        render json: imports.as_json(
          only: [
            :id,
            :healthcare_facility_id,
            :filename,
            :status,
            :processed_at,
            :created_at
          ],
          include: {
            healthcare_facility: {
              only: [ :id, :name, :code ]
            }
          }
        ), status: :ok
      end
    end
  end
end
