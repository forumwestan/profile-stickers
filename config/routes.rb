# frozen_string_literal: true

WestanProfileStickers::Engine.routes.draw do
  get "/users/:username" => "stickers#show", constraints: { username: RouteFormat.username }
  put "/me" => "stickers#update"
  get "/fetch-image" => "stickers#fetch_image"
  get "/bg-removal-frame" => "bg_removal_frame#show"
end

Discourse::Application.routes.draw do
  mount ::WestanProfileStickers::Engine, at: "/westan-stickers"
end
