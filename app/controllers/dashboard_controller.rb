class DashboardController < ApplicationController
  def index
    statistics = Statistics::Overview.new.call

    @active_facilities_count = statistics[:facilities][:active]

    @imports_by_status = statistics[:imports].stringify_keys

    @total_imports_count = statistics[:imports][:total]

    @measurements_count = statistics[:measurements][:total]

    @recent_imports = FileImport
      .includes(:healthcare_facility)
      .order(created_at: :desc, id: :desc)
      .limit(10)
  end
end
