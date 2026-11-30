class ImportsController < ApplicationController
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
end
