# frozen_string_literal: true

# name: westan-profile-stickers
# about: Peelable profile stickers around avatar for eligible VIP members (with CORS image proxy for in-browser background removal)
# version: 1.0.0
# authors: Westan

enabled_site_setting :westan_profile_stickers_enabled

module ::WestanProfileStickers
  PLUGIN_NAME = "westan-profile-stickers"
  CUSTOM_FIELD = "westan_profile_stickers"
  MAX_STICKERS = 4

  class Engine < ::Rails::Engine
    config.root = __dir__
    engine_name "westan_profile_stickers"
    isolate_namespace WestanProfileStickers
  end

  def self.eligible_user?(user)
    return false unless user && SiteSetting.westan_profile_stickers_enabled

    group_name = SiteSetting.westan_profile_stickers_vip_group.to_s.strip
    return false if group_name.blank?

    user.groups.where("LOWER(name) = ?", group_name.downcase).exists?
  end

  def self.read_stickers(user)
    return [] unless eligible_user?(user)

    raw = user.custom_fields[CUSTOM_FIELD]
    return [] if raw.blank?

    parsed = raw.is_a?(String) ? JSON.parse(raw) : raw
    return [] unless parsed.is_a?(Array)

    parsed.first(MAX_STICKERS)
  rescue JSON::ParserError
    []
  end
end

after_initialize do
  register_user_custom_field_type(::WestanProfileStickers::CUSTOM_FIELD, :string)

  add_to_serializer(:current_user, :westan_profile_stickers_eligible) do
    ::WestanProfileStickers.eligible_user?(object)
  end

  add_to_serializer(:user, :westan_profile_stickers) do
    ::WestanProfileStickers.read_stickers(object)
  end

  add_to_serializer(:user, :westan_profile_stickers_eligible) do
    ::WestanProfileStickers.eligible_user?(object)
  end
end
