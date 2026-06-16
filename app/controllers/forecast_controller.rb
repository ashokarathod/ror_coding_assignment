class ForecastController < ApplicationController
  def index
    @recent_searches = load_recent_searches

    if params[:address].present?
      @address = params[:address].strip
      begin
        service = WeatherService.new(@address)
        @weather_result = service.fetch_forecast
        save_recent_search(@weather_result[:resolved_address], @weather_result[:zip_code])
        @recent_searches = load_recent_searches
      rescue WeatherService::GeocodingError => e
        flash.now[:alert] = e.message
      rescue WeatherService::ApiError => e
        flash.now[:alert] = e.message
      rescue => e
        logger.error "Unexpected error in ForecastController: #{e.message}\n#{e.backtrace.join("\n")}"
        flash.now[:alert] = "Something went wrong while retrieving the weather forecast. Please try again."
      end
    end
  end

  private

  def load_recent_searches
    cookie_value = cookies[:recent_searches]
    return [] if cookie_value.blank?

    begin
      JSON.parse(cookie_value)
    rescue => e
      logger.warn "Failed to parse recent searches cookie: #{e.message}"
      []
    end
  end

  def save_recent_search(resolved_address, zip_code)
    return if resolved_address.blank?
    searches = load_recent_searches
    searches.reject! { |item| item["address"] == resolved_address }

    searches.unshift({
      "address" => resolved_address,
      "zip_code" => zip_code,
      "timestamp" => Time.current.to_i
    })
    searches = searches.take(5)

    cookies[:recent_searches] = {
      value: JSON.generate(searches),
      expires: 1.year.from_now,
      httponly: true,
      same_site: :lax
    }
  end
end
