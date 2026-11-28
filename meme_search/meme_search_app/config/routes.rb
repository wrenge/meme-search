Rails.application.routes.draw do
  # Multi-user-only features. The rest of the app uses the same routes in both modes.
  scope module: :multi_user do
    get "/sign-in", to: "sessions#show", as: :sign_in
    post "/sign-in", to: "sessions#create"
    get "/auth/oidc/callback", to: "sessions#callback"
    delete "/sign-out", to: "sessions#destroy", as: :sign_out
    resources :users, as: :library_users, only: [ :index, :show, :create, :update, :destroy ]
    resources :albums, only: [ :index, :show, :create, :destroy ] do
      collection do
        post :add_items
      end
      member do
        get :picker
        delete :remove_items
        post :share
        delete "shares/:library_user_id", to: "albums#unshare", as: :unshare
      end
    end
  end

  # Old multi-user entry point
  get "/library", to: redirect("/")

  # Token-authenticated, machine-facing API (e.g. the Telegram intake bot)
  namespace :api do
    resources :memes, only: [ :create ]
  end

  resources :image_to_texts
  resources :image_embeddings
  resources :image_tags
  resources :image_uploads, only: [ :new, :create ]

  # Background work: description generation and search vectors
  get "jobs", to: "jobs#index", as: :jobs
  post "jobs/missing_vectors", to: "jobs#missing_vectors", as: :missing_vectors_jobs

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

  # Search lives on the main view now.
  get "image_cores/search", to: redirect("/")

  resources :image_cores do
    collection do
      post "description_receiver"
      post "status_receiver"
      post "bulk_generate_descriptions"
      post "bulk_refresh_vectors"
      post "bulk_destroy"
      get "bulk_operation_status"
      post "bulk_operation_cancel"
    end
    member do
      get "media"
      post "generate_description"
      post "refresh_vectors"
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
