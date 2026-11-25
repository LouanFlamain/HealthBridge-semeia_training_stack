module Api
  module V1
    class FacilitiesController < BaseController
      PUBLIC_ATTRIBUTES = %i[id name code active].freeze

      before_action :set_facility, only: [ :show, :update ]
      # get all
      def index
        facilities = HealthcareFacility.order(:id)

        render json: facilities.as_json(
          only: PUBLIC_ATTRIBUTES
        ), status: :ok
      end

      # get by id
      def show
        render json: @facility.as_json(
          only: PUBLIC_ATTRIBUTES
        ), status: :ok
      end

      # create
      def create
        facility = HealthcareFacility.new(facility_params)

        if facility.save
          head :created
        else
          render json: { errors: facility.errors.full_messages },
          status: :unprocessable_content
        end
      end

      # update
      def update
        if @facility.update(facility_params)
          head :no_content
        else
          render json: { errors: @facility.errors.full_messages },
          status: 422
        end
      end

      private
        def set_facility
          @facility = HealthcareFacility.find(params[:id])
        end

        def facility_params
          params.expect(
            facility: [ :name, :code, :sftp_username, :active ]
          )
        end
    end
  end
end
