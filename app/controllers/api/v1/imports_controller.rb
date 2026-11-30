module Api
  module V1
    class ImportsController < BaseController
      before_action :set_file_import, only: [ :show, :retry_import ]

      MAX_FILE_SIZE = 1.megabytes

      rescue_from Imports::Register::InvalidPayload,
        Imports::Register::UnknownFacility,
        with: :invalid_import

      rescue_from Imports::Register::InactiveFacility,
        with: :inactive_facility

      rescue_from Imports::Enqueue::Unavailable,
        with: :queue_unavailable

      rescue_from Imports::Retry::InvalidStatus,
        with: :invalid_retry_status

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

      def create
        file = params.expect(:file)

        unless file.is_a?(ActionDispatch::Http::UploadedFile)
          return render json: { error: "A file is required" }, status: :bad_request
        end

        if file.size > MAX_FILE_SIZE
          return render json: { error: "File is too large" }, status: 413
        end

        file_import = Imports::Register.new(
          filename: file.original_filename,
          content: file.read
        ).call

        Imports::Enqueue.new(file_import: file_import).call

        render json: serialize_imports(file_import), status: :ok
      end

      def retry_import
        file_import = Imports::Retry.new(
          file_import: @file_import
        ).call

        render json: serialize_imports(file_import),
          status: :accepted
      end

      private
      def set_file_import
        @file_import = FileImport.find(params[:id])
      end

      def serialize_imports(ressource)
        ressource.as_json(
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

      def invalid_import(error)
        render json: { error: error.message },
          status: :unprocessable_content
      end

      def inactive_facility(error)
        render json: { error: error.message },
          status: :conflict
      end

      def queue_unavailable(error)
        render json: {
          error: error.message
        }, status: :service_unavailable
      end

      def invalid_retry_status(error)
        render json: {
          error: error.message
        }, status: :conflict
      end
    end
  end
end
