# frozen_string_literal: true

module WestanProfileStickers
  class StickersController < ::ApplicationController
    requires_plugin WestanProfileStickers::PLUGIN_NAME
    requires_login only: %i[update fetch_image]
    before_action :ensure_eligible_vip, only: %i[update fetch_image]

    ALLOWED_CONTENT_TYPES = %w[
      image/png
      image/jpeg
      image/webp
      image/gif
    ].freeze

    def show
      user = fetch_user_from_params
      render json: {
        stickers: WestanProfileStickers.read_stickers(user),
        eligible: WestanProfileStickers.eligible_user?(user),
      }
    end

    def update
      RateLimiter.new(current_user, "westan-stickers-save", 30, 1.minute).performed!

      raw = params[:stickers]
      raise Discourse::InvalidParameters.new(:stickers) unless raw.is_a?(Array)

      by_slot = {}
      raw.each do |entry|
        next unless entry.is_a?(ActionController::Parameters) || entry.is_a?(Hash)

        slot = Integer(entry[:slot], exception: false)
        url = entry[:url].to_s.strip
        next unless slot && (0...WestanProfileStickers::MAX_STICKERS).cover?(slot)
        raise Discourse::InvalidParameters.new(:url) unless valid_sticker_url?(url)

        finish = entry[:finish].to_s
        finish = "gloss" unless %w[gloss matte holo].include?(finish)
        by_slot[slot] = {
          "slot" => slot,
          "url" => url,
          "label" => entry[:label].to_s.strip[0, 80],
          "bg_removed" => ActiveModel::Type::Boolean.new.cast(entry[:bg_removed]) || false,
          "finish" => finish,
        }
      end

      stickers = by_slot.keys.sort.map { |k| by_slot[k] }
      current_user.custom_fields[WestanProfileStickers::CUSTOM_FIELD] = JSON.generate(stickers)
      current_user.save_custom_fields(true)

      render json: { stickers: stickers }
    end

    # Free SSRF-safe same-origin image proxy so in-browser background removal
    # works even for remote image URLs that do not send CORS headers.
    def fetch_image
      RateLimiter.new(current_user, "westan-stickers-fetch", 40, 1.minute).performed!

      raw_url = params[:url].to_s.strip
      raise Discourse::InvalidParameters.new(:url) unless valid_external_http_url?(raw_url)

      tempfile = FileHelper.download(
        raw_url,
        max_file_size: 8.megabytes,
        tmp_file_name: "westan-sticker-src",
        follow_redirect: true,
        skip_rate_limit: true
      )
      raise Discourse::NotFound if tempfile.nil?

      begin
        data = tempfile.binmode.read
        mime = Marcel::MimeType.for(StringIO.new(data))
        unless ALLOWED_CONTENT_TYPES.include?(mime)
          return render_json_error("Unsupported image format", status: 415)
        end

        response.headers["Cache-Control"] = "private, max-age=300"
        send_data(data, type: mime, disposition: "inline")
      ensure
        tempfile.close! if tempfile.respond_to?(:close!)
      end
    end

    private

    def ensure_eligible_vip
      raise Discourse::InvalidAccess unless WestanProfileStickers.eligible_user?(current_user)
    end

    def valid_sticker_url?(url)
      return false if url.blank? || url.bytesize > 2048
      return true if url.start_with?("/uploads/")

      uri = URI.parse(url)
      uri.is_a?(URI::HTTP) && uri.host.present? && uri.userinfo.nil?
    rescue URI::InvalidURIError
      false
    end

    def valid_external_http_url?(url)
      return false if url.blank? || url.bytesize > 2048

      uri = URI.parse(url)
      return false unless uri.is_a?(URI::HTTP) && uri.host.present? && uri.userinfo.nil?

      !FinalDestination::SSRFDetector.lookup_and_filter_ips(uri.host).empty?
    rescue URI::InvalidURIError, FinalDestination::SSRFDetector::DisallowedIpError, SocketError
      false
    end
  end
end
