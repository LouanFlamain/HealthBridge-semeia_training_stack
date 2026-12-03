class FacilitiesController < ApplicationController
  before_action :require_admin,
  only: [ :new, :create, :edit, :update ]
  before_action :set_facility, only: [ :edit, :update ]

  def index
    @facilities = HealthcareFacility.order(:name)
  end

  def new
    @facility = HealthcareFacility.new
  end

  def create
    @facility = HealthcareFacility.new(facility_params)

    if @facility.save
      redirect_to facilities_path,
        notice: "Facility successfully created",
        status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @facility.update(facility_params)
      redirect_to facilities_path,
        notice: "Facility successfully updated",
        status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  def set_facility
    @facility = HealthcareFacility.find(params[:id])
  end

  def facility_params
    params.expect(
      healthcare_facility: [
        :name,
        :code,
        :sftp_username,
        :active
      ]
    )
  end
end
