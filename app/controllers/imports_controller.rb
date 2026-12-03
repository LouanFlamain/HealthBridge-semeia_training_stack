class ImportsController < ApplicationController
  before_action :require_admin,
  only: [ :new, :create, :retry_import ]

  MAX_FILE_SIZE = 1.megabyte
  def index
    @facilities = HealthcareFacility.order(:name)

    @imports = FileImport
      .includes(:healthcare_facility)
      .order(created_at: :desc, id: :desc)

    if params[:status].present?
      unless FileImport.statuses.key?(params[:status])
        return head :bad_request
      end

      @imports = @imports.where(status: params[:status])
    end

    if params[:facility_id].present?
      facility_id = params[:facility_id]

      unless facility_id.is_a?(String) &&
          facility_id.match?(/\A[1-9][0-9]*\z/)
        return head :bad_request
      end

      @imports = @imports.where(
        healthcare_facility_id: facility_id
      )
    end

    @imports = @imports.limit(100)
  end

  def show
    @file_import = FileImport
      .includes(:healthcare_facility)
      .find(params[:id])

    @measurements = @file_import.measurements
      .order(:source_row)
      .limit(100)
  end
  def new
  end

  def create
    file = params[:file]

    unless file.is_a?(ActionDispatch::Http::UploadedFile)
      return invalid_upload("A file is required")
    end

    if file.size > MAX_FILE_SIZE
      return invalid_upload("File is too large")
    end

    file_import = Imports::Register.new(
      filename: file.original_filename,
      content: file.read
    ).call

    Imports::Enqueue.new(
      file_import: file_import
    ).call

    redirect_to import_path(file_import),
      notice: "File successfully registered",
      status: :see_other

  rescue Imports::Register::InvalidPayload,
        Imports::Register::UnknownFacility,
        Imports::Register::InactiveFacility => error

    invalid_upload(error.message)

  rescue Imports::Enqueue::Unavailable
    redirect_to import_path(file_import),
      alert: "File registered, but the queue is unavailable. " \
            "Automatic reconciliation will retry the enqueue.",
      status: :see_other
  end

  def retry_import
    file_import = FileImport.find(params[:id])

    Imports::Retry.new(
      file_import: file_import
    ).call

    redirect_to import_path(file_import),
      notice: "Import retry requested",
      status: :see_other

  rescue Imports::Retry::InvalidStatus => error
    redirect_to import_path(file_import),
      alert: error.message,
      status: :see_other

  rescue Imports::Enqueue::Unavailable
    redirect_to import_path(file_import),
      alert: "Queue unavailable. Import is awaiting reconciliation.",
      status: :see_other
  end

  private

  def invalid_upload(message)
    flash.now[:alert] = message

    render :new, status: :unprocessable_content
  end
end
