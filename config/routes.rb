require "sidekiq/web"
require "sidekiq/cron/web"

Rails.application.routes.draw do
  resource :session
  resources :passwords, param: :token
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check
  constraints AdminConstraint.new do
    mount Sidekiq::Web, at: "/sidekiq", as: :sidekiq_web
  end

  namespace :api do
    namespace :v1 do
      # Toutes nos routes existantes
    end
  end

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"

  namespace :api do
    namespace :v1 do
      # facilities
      get "facilities", to: "facilities#index", as: :facilities_index
      get "facilities/:id", to: "facilities#show", as: :facilities_show
      post "facilities", to: "facilities#create", as: :facilities_create
      patch "facilities/:id", to: "facilities#update", as: :facilities_update

      # imports
      get "imports", to: "imports#index", as: :imports_index
      get "imports/:id", to: "imports#show", as: :imports_show
      post "imports", to: "imports#create", as: :imports_create
      post "imports/:id/retry", to: "imports#retry_import", as: :imports_retry
      get "statistics", to: "statistics#show"
    end
  end

  # views
  root "dashboard#index"

  resources :imports, only: [ :index, :show, :new, :create ]
  post "imports/:id/retry",
    to: "imports#retry_import",
    as: :retry_import

  resources :facilities, only: [
    :index,
    :new,
    :create,
    :edit,
    :update
  ]

  get "health/live", to: "health#live"
  get "health/ready", to: "health#ready"
end
