module Api
  module V1
    class FacilitiesController < ApplicationController
      def index
        facilities = HealthcareFacility.order(:id)

        render json: facilities.as_json(
          only: [ :id, :name, :code, :active ]
        ), status: :ok
      end
    end
  end
end
