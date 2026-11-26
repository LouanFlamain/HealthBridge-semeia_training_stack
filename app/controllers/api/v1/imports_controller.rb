module Api
  module V1
    class ImportsController < BaseController
      before_action :set_file_import, only: [ :show ]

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

        render json: serialize_imports(imports), status: :ok
      end

      def show
        render json: serialize_imports(@file_import), status: :ok
      end

      private
      def set_file_import
        @file_import = FileImport.find(params[:id])
      end

      def serialize_imports(resource)
        resource.as_json(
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
        )
      end
    end
  end
end
