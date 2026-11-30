class DashboardController < ApplicationController
  def index
    @active_facilities_count = HealthcareFacility
      .where(active: true)
      .count

    @imports_by_status = FileImport.group(:status).count

    @total_imports_count = @imports_by_status.values.sum
    @measurements_count = Measurement.count

    @recent_imports = FileImport
      .includes(:healthcare_facility)
      .order(created_at: :desc, id: :desc)
      .limit(10)
  end
end
