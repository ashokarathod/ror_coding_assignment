require "net/http"
require "uri"
require "json"
require "cgi"

class WeatherService
  class GeocodingError < StandardError; end
  class ApiError < StandardError; end

  attr_reader :address

  def initialize(address)
    @address = address
  end

  def fetch_forecast
    raise GeocodingError, "Address cannot be blank" if address.blank?

    geocoded = geocode_address
    raise GeocodingError, "Could not resolve the address: '#{address}'" unless geocoded

    lat = geocoded[:lat]
    lon = geocoded[:lon]
    zip_code = geocoded[:zip_code]
    resolved_address = geocoded[:resolved_address]

    cache_key = if zip_code.present?
                  "weather/zip_#{zip_code.gsub(/\s+/, '_').downcase}"
    else
                  "weather/coord_#{lat.round(3)}_#{lon.round(3)}"
    end

    cached_data = Rails.cache.read(cache_key)

    if cached_data
      forecast_data = cached_data
      from_cache = true
    else
      forecast_data = fetch_weather_from_api(lat, lon)
      Rails.cache.write(cache_key, forecast_data, expires_in: 30.minutes)
      from_cache = false
    end

    {
      resolved_address: resolved_address,
      zip_code: zip_code,
      latitude: lat,
      longitude: lon,
      from_cache: from_cache,
      forecast: parse_forecast_data(forecast_data)
    }
  end

  private

  def geocode_address
    url = "https://geocoding-api.open-meteo.com/v1/search?" \
          "name=#{CGI.escape(address)}&" \
          "count=1&" \
          "language=en&" \
          "format=json"

    uri = URI(url)
    response = Net::HTTP.get_response(uri)

    return nil unless response.is_a?(Net::HTTPSuccess)

    parsed = JSON.parse(response.body)
    results = parsed["results"]
    return nil if results.blank?

    result = results.first
    address_parts = [result["name"], result["admin1"], result["country"]].compact.reject(&:blank?)
    resolved_address = address_parts.join(", ")

    postcodes = result["postcodes"] || []
    zip_code = if postcodes.include?(address.strip)
                 address.strip
               else
                 postcodes.first
               end

    {
      lat: result["latitude"],
      lon: result["longitude"],
      zip_code: zip_code,
      resolved_address: resolved_address
    }
  rescue => e
    Rails.logger.error("Geocoding failed for '#{address}': #{e.message}")
    nil
  end

  def fetch_weather_from_api(lat, lon)
    url = "https://api.open-meteo.com/v1/forecast?" \
          "latitude=#{lat}&" \
          "longitude=#{lon}&" \
          "current=temperature_2m,apparent_temperature,precipitation,weather_code,wind_speed_10m,relative_humidity_2m&" \
          "daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max&" \
          "temperature_unit=fahrenheit&" \
          "wind_speed_unit=mph&" \
          "precipitation_unit=inch&" \
          "timezone=auto"

    uri = URI(url)
    response = Net::HTTP.get_response(uri)

    unless response.is_a?(Net::HTTPSuccess)
      raise ApiError, "Weather API returned response code #{response.code}"
    end

    JSON.parse(response.body)
  rescue => e
    Rails.logger.error("Weather API request failed: #{e.message}")
    raise ApiError, "Failed to retrieve weather details from the provider"
  end

  def parse_forecast_data(data)
    current = data["current"]
    daily = data["daily"]

    extended_forecast = daily["time"].map.with_index do |time, idx|
      {
        date: Date.parse(time),
        weather_code: daily["weather_code"][idx],
        temp_max: daily["temperature_2m_max"][idx].round,
        temp_min: daily["temperature_2m_min"][idx].round,
        precipitation_probability: daily["precipitation_probability_max"][idx]
      }
    end

    {
      current: {
        temp: current["temperature_2m"].round,
        apparent_temp: current["apparent_temperature"].round,
        weather_code: current["weather_code"],
        wind_speed: current["wind_speed_10m"],
        humidity: current["relative_humidity_2m"],
        precipitation: current["precipitation"]
      },
      today: extended_forecast.first,
      extended: extended_forecast[1..6]
    }
  end
end
