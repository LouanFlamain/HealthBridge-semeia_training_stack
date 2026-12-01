module Api
  module V1
    class StatisticsController < BaseController
      def show
        render json: Statistics::Overview.new.call,
          status: :ok
      end
    end
  end
end
