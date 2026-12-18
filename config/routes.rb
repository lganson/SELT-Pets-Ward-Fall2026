Rails.application.routes.draw do
  get "home/index"
  root "home#index"

  get "up" => "rails/health#show", as: :rails_health_check
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest

  # Issue #50: serves post photos stored in Postgres by the active_storage_db gem.
  # https://github.com/blocknotes/active_storage_db#installation
  # https://guides.rubyonrails.org/routing.html#routing-to-rack-applications
  mount ActiveStorageDB::Engine => "/active_storage_db"

  # Authentication
  get "/login", to: "sessions#new", as: :login
  post "/login", to: "sessions#create"
  match "/logout", to: "sessions#destroy", via: [ :delete ], as: :logout

  # Sign up & Accounts
  get "/signup", to: "accounts#new", as: :signup
  get "/account", to: "accounts#show", as: :account
  get "/account/edit", to: "accounts#edit"
  patch "/account", to: "accounts#update"
  put "/account", to: "accounts#update"
  resources :accounts, only: [ :new, :create, :show, :edit, :update ]

  # User aliases
  resources :users, controller: "accounts", only: [ :new, :create, :show, :edit, :update ]
  # Owner and sitter profiles
  # Issue #97: edit a sitter profile, and leave (destroy) either profile.
  # get :leave adds GET /owner_profile/leave -> leave_owner_profile_path (a confirm page).
  # https://guides.rubyonrails.org/v7.2/routing.html#adding-more-restful-routes
  resource :owner_profile, only: [ :new, :create, :destroy ] do
    get :leave
  end
  resource :sitter_profile, only: [ :new, :create, :edit, :update, :destroy ] do
    get :leave
  end

  resource :profile, only: [ :show ]
  # Issue #44: the Pet Tips chatbot. GET /chatbot shows the form, POST /chatbot asks.
  resource :chatbot, only: [ :show, :create ]
  # The Pet Tips chat sidebar's titles; :client_id is the browser's id for the chat.
  resources :chat_threads, only: [ :show, :create, :update, :destroy ], param: :client_id
  # Issue #45: tips shared from chatbot answers. They're listed on the chatbot page, so no index.
  resources :pet_tips, only: [ :new, :create, :show, :destroy ] do
    # The chatbot's share button: opens the New pet tip form with the chat it came from.
    collection { post :draft }
  end
  # Issue #51: search pet images by breed from Pixabay.
  resources :pet_images, only: [ :index ]
  # Sitter overall schedule and calendar (issue #115)
  resource :sitter_schedule, only: [ :show ], path: "sitter/schedule"

  # Public profiles (issue #16): other users see only the details set to public
  resources :public_profiles, only: [ :show ]

  # Issue #33: the Friends page (GET /friends), sending a request (POST), accepting it (PATCH)
  resources :friendships, only: [ :index, :create, :update, :destroy ], path: "friends"

  # Browse open care requests (issue #27)
  get "/browse", to: "browse#index", as: :browse

  # Pets (My Pets list, adding, viewing, editing and removing a pet)
  resources :pets do
    resources :care_tasks, controller: "pet_care_tasks", only: [ :create, :edit, :update, :destroy ]
    # Issue #49: the owner shares the pet (POST), the collaborator accepts (PATCH),
    # and the owner revokes or the collaborator declines (DELETE). Nested because a share belongs to a pet:
    # https://guides.rubyonrails.org/v7.2/routing.html#nested-resources
    resources :collaborations, controller: "pet_collaborations", only: [ :create, :update, :destroy ]
  end
  # Posts (issue 17, draft private care request), (issue 18, manage (edit, delte) posts)
  resources :posts, only: [ :index, :new, :create, :show, :edit, :update, :destroy ] do
    member do
      get :available_care_tasks
    end
    resources :care_tasks, controller: "post_care_tasks", only: [ :create, :destroy ]
    # Issue #30: a sitter sends an offer on a post (nested, because an offer belongs to a post)
    resources :offers, only: [ :create ]
    # Issue #99: keeps Edit Post's unsaved changes while the owner edits one of the post's care tasks
    resource :draft, controller: "post_drafts", only: [ :create ]
    # Issue #34: comments on posts
    resources :comments, only: [ :create, :edit, :update, :destroy ]
    # Issue #41: the owner's (and the booked sitter's) timeline of recorded care, GET /posts/:post_id/timeline
    # A singular resource has no id of its own, because a post has just one booking.
    # https://guides.rubyonrails.org/v7.2/routing.html#singular-resources
    resource :timeline, only: [ :show ]
  end
  # Issue #30: My Offers, and withdrawing an offer (shallow, the offer id is enough)
  # Issue #31: the post's owner declines an offer (update) or accepts it, which creates the post's booking
  resources :offers, only: [ :index, :update, :destroy ] do
    resource :booking, only: [ :create ]
  end
  # Issue #32: My Bookings page for owners and sitters (GET /bookings)
  # Issue #42: the post's owner settles a finished booking, which creates its payment
  # Issue #43: then reviews the sitter, which creates the booking's review
  resources :bookings, only: [ :index ] do
    resource :payment, only: [ :create ]
    resource :review, only: [ :create ]
    # Issue #40: the booked sitter records a care task each time they do it
    resources :task_executions, only: [ :create ]
  end
end
