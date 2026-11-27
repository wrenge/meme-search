Rails.application.routes.draw do
  scope module: :multi_user do
    get "/sign-in", to: "sessions#show", as: :sign_in
    post "/sign-in", to: "sessions#create"
    get "/auth/oidc/callback", to: "sessions#callback"
    delete "/sign-out", to: "sessions#destroy", as: :sign_out
    get "/library", to: "libraries#show", as: :library
    post "/library/upload", to: "libraries#upload", as: :library_upload
    get "/library/media/:id", to: "libraries#media", as: :library_media
    resources :library_users, controller: :users, only: [:index, :create, :update]
    resources :albums, only: [:show, :create, :destroy] do
      member do
        post :add_item
        delete "items/:image_core_id", to: "albums#remove_item", as: :remove_item
        post :share
        delete "shares/:library_user_id", to: "albums#unshare", as: :unshare
      end
    end
  end

  # Token-authenticated, machine-facing API (e.g. the Telegram intake bot)
  namespace :api do
    resources :memes, only: [ :create ]
  end

  resources :image_to_texts
  resources :image_embeddings
  resources :image_tags
  resources :image_uploads, only: [ :new, :create ]

  # Redirect /settings to /settings/tag_names (default settings page)
  get "/settings", to: redirect("/settings/tag_names")

  namespace :settings do
    resources :tag_names
    resources :image_paths do
      member do
        post :rescan
      end
    end
    resources :image_to_texts do
      collection do
        post :update_current
        post :save_openai_settings
        post :test_openai_settings
        delete :clear_openai_key
        delete :clear_descriptions
      end
    end
  end

  resources :image_cores do
    collection do
      get "search"
      post "search_items"
      post "description_receiver"
      post "status_receiver"
      post "bulk_generate_descriptions"
      get "bulk_operation_status"
      post "bulk_operation_cancel"
    end
    member do
      post "generate_description"
      post "generate_stopper"
    end
  end

  # Pages
  get "about", to: "pages#about"

  # Root
  root "image_cores#index"

  # Healthcheck
  get "up" => "rails/health#show", as: :rails_health_check
end
